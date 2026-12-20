-- Turnuva finali (Murat 20 Ara): hafta boyu lig, hafta sonu RÖVANŞLI eleme.
-- Ligin ilk 8'i (en az bir savaş yapmış) çeyrek finale girer: 1-8, 4-5,
-- 2-7, 3-6. Çeyrek ve yarı final iki maç (ayak), büyük final tek maç.
-- Her maçın açılış saati config.legs["tur-ayak"]'ta; pencere window_min dk.
--   * İki finalist de gelirse CANLI PvP (battles kind='turnuva', ganimetsiz).
--   * Rakip copy_after_min dk içinde gelmezse gelen oyuncu rakibin dijital
--     kopyasıyla savaşır; sonuç o maçı belirler.
--   * Pencere kapanınca karar yoksa (kimse gelmedi, beraberlik, uyuşmazlık)
--     maç berabere.
-- Turu daha çok maç kazanan geçer; eşitlikte ligi üstte bitiren.

-- Her satır bir maç (ayak).
create table public.tournament_bracket (
  event_id text not null references public.events(id) on delete cascade,
  round smallint not null check (round between 1 and 3),
  slot smallint not null,
  leg smallint not null check (leg between 1 and 2),
  -- Oyuncular belli oldu mu (üst tur bitti).
  ready boolean not null default false,
  player_a uuid references public.profiles(id) on delete set null,
  player_b uuid references public.profiles(id) on delete set null,
  seed_a smallint,
  seed_b smallint,
  battle_id uuid references public.battles(id) on delete set null,
  copy_match uuid references public.tournament_matches(id) on delete set null,
  winner uuid references public.profiles(id) on delete set null,
  -- canli | kopya | berabere | bay (rakip yok)
  decided_by text check (decided_by in ('canli', 'kopya', 'berabere', 'bay')),
  primary key (event_id, round, slot, leg)
);
alter table public.tournament_bracket enable row level security;
create policy "tournament_bracket_read" on public.tournament_bracket
  for select to authenticated using (true);
alter publication supabase_realtime add table public.tournament_bracket;

alter table public.tournament_matches add column final boolean not null default false;

-- Maçın açılış ve kapanışı.
create or replace function public.tournament_leg_opens(e public.events, p_round integer, p_leg integer)
returns timestamptz language sql immutable set search_path = '' as $$
  select (e.config->'legs'->>(p_round::text || '-' || p_leg::text))::timestamptz
$$;
create or replace function public.tournament_leg_closes(e public.events, p_round integer, p_leg integer)
returns timestamptz language sql immutable set search_path = '' as $$
  select public.tournament_leg_opens(e, p_round, p_leg)
    + make_interval(mins => coalesce((e.config->>'window_min')::integer, 60))
$$;
revoke execute on function public.tournament_leg_opens(public.events, integer, integer) from public, anon;
revoke execute on function public.tournament_leg_closes(public.events, integer, integer) from public, anon;

-- Turdaki eşleşmenin sonucu: bitti mi, geçen, onun lig sırası.
create or replace function public.tournament_tie(p_event text, p_round integer, p_slot integer,
  out done boolean, out winner uuid, out seed smallint)
language plpgsql stable security definer set search_path = '' as $$
declare
  a uuid; b uuid; sa smallint; sb smallint;
  wa integer; wb integer;
begin
  done := false;
  if exists (select 1 from public.tournament_bracket
             where event_id = p_event and round = p_round and slot = p_slot
               and (decided_by is null or not ready)) then
    return;
  end if;
  select f.player_a, f.player_b, f.seed_a, f.seed_b into a, b, sa, sb
  from public.tournament_bracket f
  where f.event_id = p_event and f.round = p_round and f.slot = p_slot and f.leg = 1;
  if not found then return; end if;
  done := true;
  if a is null or b is null then
    winner := coalesce(a, b);
    seed := case when a is null then sb else sa end;
    return;
  end if;
  select count(*) filter (where f.winner = a), count(*) filter (where f.winner = b)
  into wa, wb
  from public.tournament_bracket f
  where f.event_id = p_event and f.round = p_round and f.slot = p_slot;
  if wa > wb or (wa = wb and sa <= sb) then
    winner := a; seed := sa;
  else
    winner := b; seed := sb;
  end if;
end $$;
revoke execute on function public.tournament_tie(text, integer, integer) from public, anon, authenticated;

-- Ağacı kurar (lig bittiyse, bir kez).
create or replace function public.tournament_final_build(p_event text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  e public.events;
  ids uuid[];
  pairs integer[] := array[1, 8, 4, 5, 2, 7, 3, 6];
  i integer;
  lg integer;
  a uuid;
  b uuid;
begin
  select * into e from public.events where id = p_event for update;
  if e.id is null or e.config->'legs' is null then return; end if;
  if now() < (e.config->>'league_ends')::timestamptz then return; end if;
  if exists (select 1 from public.tournament_bracket where event_id = p_event) then return; end if;
  select array_agg(player_id order by points desc, updated_at) into ids
  from (
    select player_id, points, updated_at from public.tournament_entries
    where event_id = p_event and wins + losses > 0
    order by points desc, updated_at
    limit 8
  ) t;
  ids := coalesce(ids, '{}');
  for i in 0..3 loop
    a := ids[pairs[i * 2 + 1]];
    b := ids[pairs[i * 2 + 2]];
    for lg in 1..2 loop
      insert into public.tournament_bracket
        (event_id, round, slot, leg, ready, player_a, player_b, seed_a, seed_b)
      values (p_event, 1, i + 1, lg, true, a, b,
        case when a is null then null else pairs[i * 2 + 1] end,
        case when b is null then null else pairs[i * 2 + 2] end);
    end loop;
  end loop;
  insert into public.tournament_bracket (event_id, round, slot, leg) values
    (p_event, 2, 1, 1), (p_event, 2, 1, 2), (p_event, 2, 2, 1), (p_event, 2, 2, 2),
    (p_event, 3, 1, 1);
end $$;
revoke execute on function public.tournament_final_build(text) from public, anon, authenticated;

-- Kararları işler ve geçenleri üst tura taşır. Tekrar çağrılabilir.
create or replace function public.tournament_final_advance(p_event text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  e public.events;
  m public.tournament_bracket;
  bt public.battles;
  t1 record;
  t2 record;
  w uuid;
  how text;
  r integer;
  s integer;
begin
  select * into e from public.events where id = p_event;
  if e.id is null then return; end if;
  for r in 1..3 loop
    -- Üst turun eşleşmeleri bittiyse oyuncuları yerleştir.
    if r > 1 then
      for s in select distinct slot from public.tournament_bracket
               where event_id = p_event and round = r and not ready loop
        select * into t1 from public.tournament_tie(p_event, r - 1, s * 2 - 1);
        select * into t2 from public.tournament_tie(p_event, r - 1, s * 2);
        if t1.done and t2.done then
          update public.tournament_bracket
          set ready = true, player_a = t1.winner, seed_a = t1.seed,
              player_b = t2.winner, seed_b = t2.seed
          where event_id = p_event and round = r and slot = s;
        end if;
      end loop;
    end if;
    for m in
      select * from public.tournament_bracket
      where event_id = p_event and round = r and ready and decided_by is null
      for update
    loop
      w := null; how := null;
      if m.player_a is null or m.player_b is null then
        w := coalesce(m.player_a, m.player_b); how := 'bay';
      else
        if m.battle_id is not null then
          select * into bt from public.battles where id = m.battle_id;
          if bt.status = 'bitti' and bt.winner is not null then
            w := bt.winner; how := 'canli';
          end if;
        end if;
        if how is null and m.copy_match is not null then
          select case when won then player_id
                      else case when player_id = m.player_a then m.player_b else m.player_a end end
          into w
          from public.tournament_matches where id = m.copy_match and status = 'bitti';
          if w is not null then how := 'kopya'; end if;
        end if;
        if how is null and now() >= public.tournament_leg_closes(e, r, m.leg) then
          -- Sürmekte olan savaş (canlı ya da kopya) için 30 dk daha beklenir.
          if now() < public.tournament_leg_closes(e, r, m.leg) + interval '30 minutes' and (
            exists (select 1 from public.tournament_matches
                    where id = m.copy_match and status = 'suruyor')
            or exists (select 1 from public.battles
                       where id = m.battle_id and status = 'suruyor' and phase = 'savas')
          ) then
            continue;
          end if;
          w := null; how := 'berabere';
        end if;
      end if;
      if how is not null then
        update public.tournament_bracket set winner = w, decided_by = how
        where event_id = p_event and round = r and slot = m.slot and leg = m.leg;
        update public.battles set status = 'iptal', phase = null, ended_at = now()
        where id = m.battle_id and status = 'suruyor';
      end if;
    end loop;
  end loop;
end $$;
revoke execute on function public.tournament_final_advance(text) from public, anon, authenticated;

-- İstemci finali açınca: ağacı kurar, kararları işler.
create or replace function public.tournament_final_sync(p_event text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.tournament_final_build(p_event);
  perform public.tournament_final_advance(p_event);
end $$;
revoke execute on function public.tournament_final_sync(text) from public, anon;
grant execute on function public.tournament_final_sync(text) to authenticated;

-- Oyuncunun penceresi açık maçı.
create or replace function public.tournament_bracket_mine(p_event text, e public.events)
returns public.tournament_bracket language sql stable security definer set search_path = '' as $$
  select f.* from public.tournament_bracket f
  where f.event_id = p_event and f.ready and f.decided_by is null
    and auth.uid() in (f.player_a, f.player_b)
    and f.player_a is not null and f.player_b is not null
    and now() >= public.tournament_leg_opens(e, f.round, f.leg)
    and now() < public.tournament_leg_closes(e, f.round, f.leg)
  limit 1
$$;
revoke execute on function public.tournament_bracket_mine(text, public.events) from public, anon, authenticated;

-- Maça gir: canlı savaş odasını açar ya da rakibin açtığına katılır.
-- Döner: {battle_id, phase}. İki taraf da gelince hazırlık başlar.
create or replace function public.tournament_final_join(p_event text, p_side jsonb, p_version integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  e public.events;
  m public.tournament_bracket;
  bt public.battles;
  k text;
  new_id uuid;
begin
  perform public.tournament_final_sync(p_event);
  select * into e from public.events where id = p_event;
  m := public.tournament_bracket_mine(p_event, e);
  if m.event_id is null then raise exception 'maç yok' using errcode = 'TR007'; end if;
  if m.copy_match is not null then raise exception 'kopya savaşı' using errcode = 'TR008'; end if;
  k := case when me = m.player_a then 'a' else 'b' end;
  if m.battle_id is not null then
    select * into bt from public.battles where id = m.battle_id for update;
  end if;
  if bt.id is null or bt.status <> 'suruyor' then
    insert into public.battles (kind, player_a, player_b, seed, setup, status, phase, expires_at)
    values ('turnuva', m.player_a, m.player_b, floor(random() * 2147483647)::bigint,
            jsonb_build_object('v', p_version, 'mode', 'friendly', 'event', p_event,
              'round', m.round, 'slot', m.slot, 'leg', m.leg, k, p_side),
            'suruyor', 'davet', public.tournament_leg_closes(e, m.round, m.leg))
    returning id into new_id;
    update public.tournament_bracket set battle_id = new_id
    where event_id = p_event and round = m.round and slot = m.slot and leg = m.leg;
    return jsonb_build_object('battle_id', new_id, 'phase', 'davet');
  end if;
  if bt.phase = 'davet' then
    if (bt.setup->>'v')::integer <> p_version then
      raise exception 'sürüm' using errcode = 'TR009';
    end if;
    update public.battles
    set setup = setup || jsonb_build_object(k, p_side)
    where id = bt.id
    returning * into bt;
    if bt.setup ? 'a' and bt.setup ? 'b' then
      update public.battles
      set phase = 'hazirlik', starts_at = now() + interval '10 seconds', expires_at = null
      where id = bt.id
      returning * into bt;
    end if;
  end if;
  return jsonb_build_object('battle_id', bt.id, 'phase', bt.phase);
end $$;
revoke execute on function public.tournament_final_join(text, jsonb, integer) from public, anon;
grant execute on function public.tournament_final_join(text, jsonb, integer) to authenticated;

-- Rakip gelmedi: kopyasıyla savaş (copy_after_min dakikadan sonra).
create or replace function public.tournament_final_copy(p_event text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  e public.events;
  m public.tournament_bracket;
  bt public.battles;
  opp uuid;
  new_id uuid;
  sd bigint := floor(random() * 2147483647)::bigint;
begin
  perform public.tournament_final_sync(p_event);
  select * into e from public.events where id = p_event;
  m := public.tournament_bracket_mine(p_event, e);
  if m.event_id is null then raise exception 'maç yok' using errcode = 'TR007'; end if;
  if m.copy_match is not null then raise exception 'kopya savaşı' using errcode = 'TR008'; end if;
  if now() < public.tournament_leg_opens(e, m.round, m.leg)
      + make_interval(mins => coalesce((e.config->>'copy_after_min')::integer, 10)) then
    raise exception 'erken' using errcode = 'TR010';
  end if;
  opp := case when me = m.player_a then m.player_b else m.player_a end;
  if m.battle_id is not null then
    select * into bt from public.battles where id = m.battle_id for update;
    -- Rakip gelmişse kopya yok.
    if bt.status = 'suruyor' and bt.phase in ('hazirlik', 'savas') then
      raise exception 'rakip burada' using errcode = 'TR011';
    end if;
    update public.battles set status = 'iptal', phase = null, ended_at = now()
    where id = bt.id and status = 'suruyor';
  end if;
  insert into public.tournament_matches (event_id, player_id, opponent_id, seed, final)
  values (p_event, me, opp, sd, true)
  returning id into new_id;
  update public.tournament_bracket set copy_match = new_id
  where event_id = p_event and round = m.round and slot = m.slot and leg = m.leg;
  return jsonb_build_object(
    'match_id', new_id,
    'seed', sd,
    'opponent_id', opp,
    'opponent_name', (select display_name from public.profiles where id = opp),
    'team', (select team from public.tournament_entries where event_id = p_event and player_id = opp),
    'tickets_left', 0
  );
end $$;
revoke execute on function public.tournament_final_copy(text) from public, anon;
grant execute on function public.tournament_final_copy(text) to authenticated;

-- Final kopya savaşı puanı değiştirmez; lig yarım savaşları finali kapatmaz.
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
  if m.final then
    update public.tournament_matches
    set status = 'bitti', won = p_won, delta = 0, ended_at = now()
    where id = p_match;
    perform public.tournament_final_advance(m.event_id);
    return 0;
  end if;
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

-- Lig savaşı: lig bitince açılmaz; yarım lig savaşları yenilgi (final hariç).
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
  if now() >= coalesce((e.config->>'league_ends')::timestamptz, e.ends_at) then
    raise exception 'bitti' using errcode = 'TR002';
  end if;
  select * into en from public.tournament_entries
    where event_id = p_event and player_id = me for update;
  if en.player_id is null then raise exception 'katılım yok' using errcode = 'TR004'; end if;

  for open_id in
    select id from public.tournament_matches
    where event_id = p_event and player_id = me and status = 'suruyor' and not final
  loop
    perform public.tournament_settle(open_id, false);
  end loop;
  select * into en from public.tournament_entries
    where event_id = p_event and player_id = me;

  used := case when en.ticket_day = today then en.tickets_used else 0 end;
  if used >= public.tournament_cfg(e, 'tickets', 5) then
    raise exception 'bilet yok' using errcode = 'TR005';
  end if;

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

-- Canlı final savaşı bitince ağaç hemen ilerler.
create or replace function public.tournament_on_battle_end()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.kind = 'turnuva' and new.status = 'bitti' and old.status is distinct from 'bitti'
      and new.setup ? 'event' then
    perform public.tournament_final_advance(new.setup->>'event');
  end if;
  return null;
end $$;
revoke execute on function public.tournament_on_battle_end() from public, anon, authenticated;

create trigger battles_tournament_end
  after update of status on public.battles
  for each row execute function public.tournament_on_battle_end();

-- Yeni Yıl Turnuvası: lig 1 Ocak Cuma 23:59'a dek; çeyrek final 2 Ocak
-- Cumartesi 10:00 ve 20:00, yarı final 3 Ocak Pazar 10:00 ve 14:00, büyük
-- final Pazar 21:00 (Türkiye saati).
update public.events
set ends_at = '2027-01-03 23:59:59+03',
    config = config || jsonb_build_object(
  'league_ends', '2027-01-01T23:59:59+03:00',
  'legs', jsonb_build_object(
    '1-1', '2027-01-02T10:00:00+03:00',
    '1-2', '2027-01-02T20:00:00+03:00',
    '2-1', '2027-01-03T10:00:00+03:00',
    '2-2', '2027-01-03T14:00:00+03:00',
    '3-1', '2027-01-03T21:00:00+03:00'),
  'window_min', 60,
  'copy_after_min', 10)
where id = 'yeni_yil_2027';
