-- İzleyici sohbeti (Murat 28 Ara): süren savaşın kendi sohbeti. İzleyenler
-- ve savaşan oyuncular yazar; herkes okur. Genel sohbetle aynı denetimden
-- geçer: susturulan yazamaz, küfür yıldızlanır (chat_guard), yalnız Önsöz'ü
-- bitiren yazar, 2 saniyede bir mesaj.
--
-- İzlenebilen savaşlar: meydan okuma, dostluk, turnuva ve bota karşı
-- oynanan sıralama/turnuva maçları. Hikaye ve hazırlık savaşları izlenmez;
-- istemcideki karşılığı lib/app/pvp/watch_battle.dart.

create or replace function public.battle_watchable(p_kind text, p_setup jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select p_kind in ('pvp', 'dostluk', 'turnuva')
    or (p_kind = 'hazirlik'
        and coalesce(p_setup->'meta' ?| array['arena', 'tour', 'final'], false))
$$;
revoke execute on function public.battle_watchable(text, jsonb)
  from public, anon, authenticated;

create table public.battle_chat (
  id bigint generated always as identity primary key,
  battle_id uuid not null references public.battles(id) on delete cascade,
  player_id uuid not null default auth.uid()
    references public.profiles(id) on delete cascade,
  sender_name text,
  body text not null check (char_length(btrim(body)) between 1 and 120),
  created_at timestamptz not null default now()
);
create index battle_chat_battle_idx on public.battle_chat (battle_id, id desc);
create index battle_chat_player_idx on public.battle_chat (player_id, created_at desc);

-- Ad ve zaman sunucudan; yalnız süren, izlenebilen savaşa (BC001).
create or replace function public.prepare_battle_chat()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.player_id is distinct from auth.uid() then
    raise exception 'sohbet: yalnız kendi adına yazılır' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.battles b
    where b.id = new.battle_id and b.status = 'suruyor' and b.phase = 'savas'
      and public.battle_watchable(b.kind, b.setup)
  ) then
    raise exception 'sohbet: savaş bitti' using errcode = 'BC001';
  end if;
  if exists (
    select 1 from public.battle_chat
    where player_id = new.player_id and created_at > now() - interval '2 seconds'
  ) then
    raise exception 'sohbet: çok hızlı' using errcode = 'P0429';
  end if;
  new.body := btrim(new.body);
  new.created_at := now();
  select display_name into new.sender_name from public.profiles where id = new.player_id;
  return new;
end $$;
revoke execute on function public.prepare_battle_chat() from public, anon, authenticated;

create trigger battle_chat_guard before insert on public.battle_chat
  for each row execute function public.chat_guard();
create trigger battle_chat_prepare before insert on public.battle_chat
  for each row execute function public.prepare_battle_chat();

alter table public.battle_chat enable row level security;
create policy "battle_chat_read" on public.battle_chat for select to authenticated
  using (true);
create policy "battle_chat_insert_own" on public.battle_chat for insert to authenticated
  with check (
    player_id = (select auth.uid())
    and (select p.prologue_done from public.profiles p where p.id = (select auth.uid()))
  );

alter publication supabase_realtime add table public.battle_chat;

-- Şikâyet: izleyici sohbetindeki mesaj kendi sütunuyla gösterilir
-- (context 'profil' kalır), metni sunucudan kopyalanır.
alter table public.player_reports add column battle_chat_id bigint;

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
  new.handled_at := null;
  new.message_body := null;
  if new.battle_chat_id is not null then
    select body into new.message_body from public.battle_chat
    where id = new.battle_chat_id and player_id = new.reported;
  elsif new.message_id is not null and new.context = 'genel' then
    select body into new.message_body from public.chat_messages
    where id = new.message_id and player_id = new.reported;
  elsif new.message_id is not null and new.context = 'ozel' then
    select body into new.message_body from public.private_messages
    where id = new.message_id and sender = new.reported and recipient = new.reporter;
  elsif new.message_id is not null and new.context = 'boy' then
    select m.body into new.message_body from public.oba_messages m
    where m.id = new.message_id and m.player_id = new.reported
      and m.oba_id = (select oba_id from public.oba_members
                      where player_id = new.reporter);
  end if;
  return new;
end $$;
