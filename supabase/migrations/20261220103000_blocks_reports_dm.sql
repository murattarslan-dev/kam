-- Engelleme, şikâyet ve özel sohbet (Murat 20 Ara): arkadaşlık ve obalarla
-- sohbet tek genel kanaldan çıkar; özel sohbet, ileride oba sohbeti gelir.
-- Engelleme ve şikâyet bunların ön koşulu.
--
-- player_blocks : engelleyen yalnız kendi listesini görür; engellenen
--                 bilmez. Engellenen sana arkadaş isteği, özel mesaj ve
--                 meydan okuma gönderemez; genel sohbette mesajları sana
--                 gösterilmez (istemcide süzülür). Engellemek arkadaşlığı
--                 ve bekleyen istekleri bitirir.
-- player_reports: şikâyet kaydı (yalnız eklenir, okumak service role ile;
--                 inceleme/susturma sonra). Oyuncu başına günde 20.
-- private_messages: arkadaşla birebir sohbet; yalnız arkadaşlar yazar,
--                 iki taraf okur. Okundu bilgisi dm_mark_read ile.
--   Oba sohbeti obalar gelince kendi tablosuyla (oba üyeleri okur) eklenir.

-- ------------------------------------------------------------- engelleme

create table public.player_blocks (
  blocker uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  blocked uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked),
  check (blocker <> blocked)
);
create index player_blocks_blocked_idx on public.player_blocks (blocked);

alter table public.player_blocks enable row level security;
create policy "blocks_read_own" on public.player_blocks for select to authenticated
  using (blocker = auth.uid());

-- İki oyuncudan biri ötekini engellemiş mi.
create or replace function public.is_blocked_pair(p_x uuid, p_y uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.player_blocks
    where (blocker = p_x and blocked = p_y) or (blocker = p_y and blocked = p_x))
$$;
revoke execute on function public.is_blocked_pair(uuid, uuid) from public, anon, authenticated;

create or replace function public.block_player(p_target uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if me is null or p_target = me then return; end if;
  insert into public.player_blocks (blocker, blocked) values (me, p_target)
  on conflict do nothing;
  update public.friendships
  set status = 'bitti', ended_by = me, updated_at = now()
  where least(requester, addressee) = least(me, p_target)
    and greatest(requester, addressee) = greatest(me, p_target)
    and status in ('bekliyor', 'arkadas');
  -- Aradaki açık meydan okuma/davetler kapanır.
  update public.battles set status = 'iptal', phase = null, ended_at = now()
  where phase = 'davet'
    and ((player_a = me and player_b = p_target) or (player_a = p_target and player_b = me));
end $$;

create or replace function public.unblock_player(p_target uuid)
returns void language sql security definer set search_path = '' as $$
  delete from public.player_blocks where blocker = auth.uid() and blocked = p_target
$$;

-- Arkadaş isteğinde engel denetimi: FR007 karşı taraf seni engellemiş,
-- FR008 sen onu engellemişsin (önce engeli kaldır).
create or replace function public.friend_request_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'bekliyor' then
    if exists (select 1 from public.player_blocks
               where blocker = new.requester and blocked = new.addressee) then
      raise exception 'engellediğin oyuncu' using errcode = 'FR008';
    end if;
    if exists (select 1 from public.player_blocks
               where blocker = new.addressee and blocked = new.requester) then
      raise exception 'istek gönderilemiyor' using errcode = 'FR007';
    end if;
  end if;
  return new;
end $$;
revoke execute on function public.friend_request_guard() from public, anon, authenticated;

create trigger friendships_block_guard
  before insert or update on public.friendships
  for each row execute function public.friend_request_guard();

-- Meydan okumada engel denetimi (PV005).
create or replace function public.pvp_block_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.player_b is not null and new.phase = 'davet'
     and public.is_blocked_pair(new.player_a, new.player_b) then
    raise exception 'meydan okunamıyor' using errcode = 'PV005';
  end if;
  return new;
end $$;
revoke execute on function public.pvp_block_guard() from public, anon, authenticated;

create trigger battles_block_guard
  before insert on public.battles
  for each row execute function public.pvp_block_guard();

-- --------------------------------------------------------------- şikâyet

create table public.player_reports (
  id bigint generated always as identity primary key,
  reporter uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  reported uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (reason in ('kufur', 'taciz', 'hile', 'uygunsuz_ad', 'diger')),
  context text not null default 'profil' check (context in ('profil', 'genel', 'ozel')),
  message_id bigint,
  message_body text,
  note text check (char_length(note) <= 300),
  created_at timestamptz not null default now(),
  check (reporter <> reported)
);
create index player_reports_reported_idx on public.player_reports (reported, created_at desc);

create or replace function public.prepare_report()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.reporter is distinct from auth.uid() then
    raise exception 'şikâyet: yalnız kendi adına' using errcode = '42501';
  end if;
  if (select count(*) from public.player_reports
      where reporter = new.reporter and created_at > now() - interval '1 day') >= 20 then
    raise exception 'şikâyet: günlük sınır' using errcode = 'P0429';
  end if;
  new.created_at := now();
  -- Mesaj şikâyetinde metin sunucudan kopyalanır (mesaj silinse de kalsın).
  new.message_body := null;
  if new.message_id is not null and new.context = 'genel' then
    select body into new.message_body from public.chat_messages
    where id = new.message_id and player_id = new.reported;
  elsif new.message_id is not null and new.context = 'ozel' then
    select body into new.message_body from public.private_messages
    where id = new.message_id and sender = new.reported and recipient = new.reporter;
  end if;
  return new;
end $$;
revoke execute on function public.prepare_report() from public, anon, authenticated;

create trigger player_reports_prepare
  before insert on public.player_reports
  for each row execute function public.prepare_report();

alter table public.player_reports enable row level security;
create policy "reports_insert_own" on public.player_reports for insert to authenticated
  with check (reporter = auth.uid());

-- ----------------------------------------------------------- özel sohbet

create table public.private_messages (
  id bigint generated always as identity primary key,
  sender uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  recipient uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 300),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (sender <> recipient)
);
create index private_messages_pair_idx on public.private_messages
  (least(sender, recipient), greatest(sender, recipient), id desc);
create index private_messages_unread_idx on public.private_messages (recipient)
  where read_at is null;

create or replace function public.prepare_private_message()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.sender is distinct from auth.uid() then
    raise exception 'özel: yalnız kendi adına' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.friendships
    where status = 'arkadas'
      and least(requester, addressee) = least(new.sender, new.recipient)
      and greatest(requester, addressee) = greatest(new.sender, new.recipient)
  ) or public.is_blocked_pair(new.sender, new.recipient) then
    raise exception 'özel: yalnız arkadaşa' using errcode = 'FR006';
  end if;
  if exists (
    select 1 from public.private_messages
    where sender = new.sender and created_at > now() - interval '1 second'
  ) then
    raise exception 'özel: çok hızlı' using errcode = 'P0429';
  end if;
  new.body := btrim(new.body);
  new.created_at := now();
  new.read_at := null;
  return new;
end $$;
revoke execute on function public.prepare_private_message() from public, anon, authenticated;

create trigger private_messages_prepare
  before insert on public.private_messages
  for each row execute function public.prepare_private_message();

alter table public.private_messages enable row level security;
create policy "dm_read_own" on public.private_messages for select to authenticated
  using (auth.uid() in (sender, recipient));
create policy "dm_insert_own" on public.private_messages for insert to authenticated
  with check (sender = auth.uid());

-- Bir arkadaştan gelen mesajları okundu sayar.
create or replace function public.dm_mark_read(p_other uuid)
returns void language sql security definer set search_path = '' as $$
  update public.private_messages set read_at = now()
  where recipient = auth.uid() and sender = p_other and read_at is null
$$;

alter publication supabase_realtime add table public.private_messages;

revoke execute on function public.block_player(uuid) from public, anon;
revoke execute on function public.unblock_player(uuid) from public, anon;
revoke execute on function public.dm_mark_read(uuid) from public, anon;
grant execute on function public.block_player(uuid) to authenticated;
grant execute on function public.unblock_player(uuid) to authenticated;
grant execute on function public.dm_mark_read(uuid) to authenticated;
