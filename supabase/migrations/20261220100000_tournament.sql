-- Etkinlikler ve turnuva (Murat 20 Ara: "Yeni Yıl Turnuvası").
--
-- Biçim: puan ligi. Oyuncu turnuvaya bir takımla girer; her bilet bir savaş.
-- Rakip, puanı oyuncuya en yakın katılımcının DİJİTAL KOPYASIDIR (kopyanın
-- takımı katılımcının turnuva takımı). Savaşı telefon hesaplar (motor
-- istemcide), sunucu bileti, eşleşmeyi ve puanı tutar. Turnuva ganimetsizdir:
-- herkes tam canla girer, Şan değişmez; ödüller bitişte sıralamaya göre.
--
-- Kaçak kuralı: bitirilmemiş savaş, yeni savaş başlatılınca yenilgi sayılır.

create table public.events (
  id text primary key,
  kind text not null check (kind in ('turnuva')),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  -- Kurallar: tickets (günlük bilet), win, loss, streak_from, streak_bonus.
  config jsonb not null default '{}'::jsonb,
  check (ends_at > starts_at)
);
alter table public.events enable row level security;
create policy "events_read" on public.events for select to authenticated using (true);

create table public.tournament_entries (
  event_id text not null references public.events(id) on delete cascade,
  player_id uuid not null references public.profiles(id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  wins integer not null default 0,
  losses integer not null default 0,
  streak integer not null default 0,
  best_streak integer not null default 0,
  -- Turnuva takımı (wire biçiminde SideSetup); kopya bununla savaşır.
  team jsonb not null,
  -- Bilet sayacı: Türkiye günü ve o gün kullanılan bilet.
  ticket_day date not null default (now() at time zone 'Europe/Istanbul')::date,
  tickets_used smallint not null default 0,
  last_opponent uuid,
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (event_id, player_id)
);
create index tournament_entries_points_idx
  on public.tournament_entries (event_id, points desc, updated_at);
alter table public.tournament_entries enable row level security;
-- Sıralama herkese açık; yazma yalnız işlevlerle.
create policy "tournament_entries_read" on public.tournament_entries
  for select to authenticated using (true);
alter publication supabase_realtime add table public.tournament_entries;

create table public.tournament_matches (
  id uuid primary key default gen_random_uuid(),
  event_id text not null references public.events(id) on delete cascade,
  player_id uuid not null references public.profiles(id) on delete cascade,
  -- null: rakip bulunamadı, istemci turnuva bekçisi botuyla savaşır.
  opponent_id uuid references public.profiles(id) on delete set null,
  seed bigint not null,
  status text not null default 'suruyor' check (status in ('suruyor', 'bitti')),
  won boolean,
  delta integer,
  created_at timestamptz not null default now(),
  ended_at timestamptz
);
create index tournament_matches_open_idx
  on public.tournament_matches (event_id, player_id) where status = 'suruyor';
alter table public.tournament_matches enable row level security;
create policy "tournament_matches_own" on public.tournament_matches
  for select to authenticated using (player_id = auth.uid());

-- ------------------------------------------------------------ yardımcılar

create or replace function public.tournament_cfg(p_event public.events, p_key text, p_default integer)
returns integer language sql immutable set search_path = '' as $$
  select coalesce((p_event.config->>p_key)::integer, p_default)
$$;
revoke execute on function public.tournament_cfg(public.events, text, integer) from public, anon;

-- Açık savaşı kapatır (won=false ise puan düşer). Puan değişimini döner.
create or replace function public.tournament_settle(p_match uuid, p_won boolean)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  m public.tournament_matches;
  e public.events;
  en public.tournament_entries;
  d integer;
  s integer;
begin
  select * into m from public.tournament_matches where id = p_match for update;
  if m.id is null or m.status <> 'suruyor' then return null; end if;
  select * into e from public.events where id = m.event_id;
  select * into en from public.tournament_entries
    where event_id = m.event_id and player_id = m.player_id for update;
  if p_won then
    s := en.streak + 1;
    d := public.tournament_cfg(e, 'win', 30);
    if s >= public.tournament_cfg(e, 'streak_from', 3) then
      d := d + public.tournament_cfg(e, 'streak_bonus', 10);
    end if;
    update public.tournament_entries
    set points = points + d, wins = wins + 1, streak = s,
        best_streak = greatest(best_streak, s), updated_at = now()
    where event_id = m.event_id and player_id = m.player_id;
  else
    d := -least(en.points, public.tournament_cfg(e, 'loss', 10));
    update public.tournament_entries
    set points = points + d, losses = losses + 1, streak = 0, updated_at = now()
    where event_id = m.event_id and player_id = m.player_id;
  end if;
  update public.tournament_matches
  set status = 'bitti', won = p_won, delta = d, ended_at = now()
  where id = p_match;
  return d;
end $$;
revoke execute on function public.tournament_settle(uuid, boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------- işlevler

-- Turnuvaya katılır ya da takımını değiştirir (bitene dek).
create or replace function public.tournament_enter(p_event text, p_team jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  e public.events;
begin
  if me is null then raise exception 'giriş yok'; end if;
  select * into e from public.events where id = p_event;
  if e.id is null then raise exception 'etkinlik yok' using errcode = 'TR001'; end if;
  if now() >= e.ends_at then raise exception 'bitti' using errcode = 'TR002'; end if;
  insert into public.tournament_entries (event_id, player_id, team)
  values (p_event, me, p_team)
  on conflict (event_id, player_id)
  do update set team = excluded.team, updated_at = now();
end $$;
revoke execute on function public.tournament_enter(text, jsonb) from public, anon;
grant execute on function public.tournament_enter(text, jsonb) to authenticated;

-- Bilet harcar, rakip seçer, savaşı açar.
create or replace function public.tournament_start(p_event text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  e public.events;
  en public.tournament_entries;
  today date := (now() at time zone 'Europe/Istanbul')::date;
  used integer;
  open_id uuid;
  opp uuid;
  opp_team jsonb;
  opp_points integer;
  new_id uuid;
  sd bigint := floor(random() * 2147483647)::bigint;
begin
  if me is null then raise exception 'giriş yok'; end if;
  select * into e from public.events where id = p_event;
  if e.id is null then raise exception 'etkinlik yok' using errcode = 'TR001'; end if;
  if now() < e.starts_at then raise exception 'başlamadı' using errcode = 'TR003'; end if;
  if now() >= e.ends_at then raise exception 'bitti' using errcode = 'TR002'; end if;
  select * into en from public.tournament_entries
    where event_id = p_event and player_id = me for update;
  if en.player_id is null then raise exception 'katılım yok' using errcode = 'TR004'; end if;

  -- Kaçak kuralı: yarım kalan savaş yenilgi sayılır.
  for open_id in
    select id from public.tournament_matches
    where event_id = p_event and player_id = me and status = 'suruyor'
  loop
    perform public.tournament_settle(open_id, false);
  end loop;
  select * into en from public.tournament_entries
    where event_id = p_event and player_id = me;

  used := case when en.ticket_day = today then en.tickets_used else 0 end;
  if used >= public.tournament_cfg(e, 'tickets', 5) then
    raise exception 'bilet yok' using errcode = 'TR005';
  end if;

  -- Rakip: puanı en yakın 5 katılımcıdan biri (son rakip değilse).
  select t.player_id, t.team, t.points into opp, opp_team, opp_points
  from (
    select x.player_id, x.team, x.points
    from public.tournament_entries x
    where x.event_id = p_event and x.player_id <> me
    order by (x.player_id = en.last_opponent), abs(x.points - en.points), random()
    limit 5
  ) t
  order by random()
  limit 1;
  -- Kimse yoksa PvP takımı olan herhangi bir oyuncunun kopyası.
  if opp is null then
    select p.id, p.pvp_team into opp, opp_team
    from public.profiles p
    where p.id <> me and p.pvp_team is not null
    order by random() limit 1;
  end if;

  update public.tournament_entries
  set ticket_day = today, tickets_used = used + 1,
      last_opponent = coalesce(opp, last_opponent), updated_at = now()
  where event_id = p_event and player_id = me;

  insert into public.tournament_matches (event_id, player_id, opponent_id, seed)
  values (p_event, me, opp, sd)
  returning id into new_id;

  return jsonb_build_object(
    'match_id', new_id,
    'seed', sd,
    'opponent_id', opp,
    'opponent_name', (select display_name from public.profiles where id = opp),
    'opponent_points', opp_points,
    'team', opp_team,
    'tickets_left', public.tournament_cfg(e, 'tickets', 5) - used - 1
  );
end $$;
revoke execute on function public.tournament_start(text) from public, anon;
grant execute on function public.tournament_start(text) to authenticated;

-- Savaş sonucu (bir kez). Puan değişimini döner.
create or replace function public.tournament_finish(p_match uuid, p_won boolean)
returns integer language plpgsql security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.tournament_matches
    where id = p_match and player_id = auth.uid() and status = 'suruyor'
  ) then
    raise exception 'savaş yok' using errcode = 'TR006';
  end if;
  return public.tournament_settle(p_match, p_won);
end $$;
revoke execute on function public.tournament_finish(uuid, boolean) from public, anon;
grant execute on function public.tournament_finish(uuid, boolean) to authenticated;

-- Yeni Yıl Turnuvası. Test için 20 Aralık'tan açık (Murat'a bildirildi).
insert into public.events (id, kind, starts_at, ends_at, config) values (
  'yeni_yil_2027', 'turnuva',
  '2026-12-20 00:00:00+03', '2027-01-01 23:59:59+03',
  '{"tickets": 5, "win": 30, "loss": 10, "streak_from": 3, "streak_bonus": 10}'
);
