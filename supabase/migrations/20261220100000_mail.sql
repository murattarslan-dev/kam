-- Posta kutusu (Murat 20 Ara): satın alımlar, PvP raporları, ileride oba
-- mesajları ve oyun duyuruları oyuncunun posta kutusunda toplanır.
--
-- Postayı yalnız sunucu yazar (tetikleyiciler ve ileride RPC'ler); istemci
-- yalnız kendi postasını okur, okundu der ve siler. Metin istemcide iki
-- dilde (TR/EN) kurulur: satırda yalnız tür ve yapısal veri (data) durur.
--
--   kind        data
--   satin_alim  {purchase_id, product_id, store}
--   pvp         {battle_id, battle_kind ('pvp'|'dostluk'), opponent_id,
--                opponent_name, outcome ('win'|'loss'|'draw'|'desync'),
--                san (Şan değişimi, yalnız meydan okumada), moves}
--   oba         {oba_id, body, ...}  (obalar gelince; sender_id = yazan)
--   sistem      {title, body, ...}   (duyuru, telafi vb.)

create table public.mail (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('satin_alim', 'pvp', 'oba', 'sistem')),
  sender_id uuid references public.profiles(id) on delete set null,
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index mail_player_idx on public.mail (player_id, id desc);
create index mail_unread_idx on public.mail (player_id) where read_at is null;

alter table public.mail enable row level security;
create policy "mail_read_own" on public.mail for select to authenticated
  using (player_id = (select auth.uid()));
create policy "mail_delete_own" on public.mail for delete to authenticated
  using (player_id = (select auth.uid()));
-- Güncelleme yalnız okundu işareti için; diğer sütunlar tetikleyiciyle korunur.
create policy "mail_update_own" on public.mail for update to authenticated
  using (player_id = (select auth.uid())) with check (player_id = (select auth.uid()));

create or replace function public.guard_mail_update()
returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user in ('authenticated', 'anon') then
    new.player_id := old.player_id;
    new.kind := old.kind;
    new.sender_id := old.sender_id;
    new.data := old.data;
    new.created_at := old.created_at;
    -- Okundu geri alınmaz, zamanı sunucu yazar.
    new.read_at := case
      when old.read_at is not null then old.read_at
      when new.read_at is not null then now()
    end;
  end if;
  return new;
end $$;
revoke execute on function public.guard_mail_update() from public, anon, authenticated;

create trigger mail_guard_update
  before update on public.mail
  for each row execute function public.guard_mail_update();

-- ------------------------------------------------------------ satın alım

create or replace function public.mail_on_purchase()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.mail (player_id, kind, data)
  values (new.player_id, 'satin_alim', jsonb_build_object(
    'purchase_id', new.id, 'product_id', new.product_id, 'store', new.store));
  return null;
end $$;
revoke execute on function public.mail_on_purchase() from public, anon, authenticated;

create trigger purchases_mail
  after insert on public.purchases
  for each row execute function public.mail_on_purchase();

-- -------------------------------------------------------------- PvP raporu

-- Meydan okuma ya da dostluk savaşı bitince (status 'bitti') iki oyuncuya
-- da rapor düşer. Posta yazılamazsa savaşın bitişi bozulmasın diye hata
-- yutulur.
create or replace function public.mail_on_battle_end()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  name_a text;
  name_b text;
  desync boolean := coalesce((new.result->>'desync')::boolean, false);
  moves integer;
begin
  if new.player_b is null then return null; end if;
  begin
    select display_name into name_a from public.profiles where id = new.player_a;
    select display_name into name_b from public.profiles where id = new.player_b;
    select count(*) into moves from public.battle_moves where battle_id = new.id;
    insert into public.mail (player_id, kind, sender_id, data)
    values
      (new.player_a, 'pvp', new.player_b, jsonb_build_object(
        'battle_id', new.id, 'battle_kind', new.kind,
        'opponent_id', new.player_b, 'opponent_name', coalesce(name_b, '?'),
        'outcome', case
          when desync then 'desync'
          when new.winner is null then 'draw'
          when new.winner = new.player_a then 'win' else 'loss' end,
        'san', (new.result->'san'->>'a')::integer,
        'moves', moves)),
      (new.player_b, 'pvp', new.player_a, jsonb_build_object(
        'battle_id', new.id, 'battle_kind', new.kind,
        'opponent_id', new.player_a, 'opponent_name', coalesce(name_a, '?'),
        'outcome', case
          when desync then 'desync'
          when new.winner is null then 'draw'
          when new.winner = new.player_b then 'win' else 'loss' end,
        'san', (new.result->'san'->>'b')::integer,
        'moves', moves));
  exception when others then
    raise warning 'posta: PvP raporu yazılamadı: %', sqlerrm;
  end;
  return null;
end $$;
revoke execute on function public.mail_on_battle_end() from public, anon, authenticated;

create trigger battles_mail_end
  after update of status on public.battles
  for each row
  when (new.status = 'bitti' and old.status is distinct from 'bitti'
        and new.kind in ('pvp', 'dostluk'))
  execute function public.mail_on_battle_end();

-- Yeni posta anında gelsin (okunmamış sayısı).
alter publication supabase_realtime add table public.mail;
