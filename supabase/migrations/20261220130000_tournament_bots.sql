-- Turnuva finali: gelmeyenin yerine bot, izleme (Murat 20 Ara).
--
-- Her final maçı bir battles satırıdır (kind='turnuva'), hamleler
-- battle_moves'a yazılır; savaşlar ve hamleler herkese okunur, böylece
-- diğer oyuncular canlı izler ya da sonradan tekrar oynatır.
--   * İki finalist gelirse canlı PvP (tournament_final_join).
--   * Rakip copy_after_min dk içinde gelmezse gelen oyuncu, rakibin turnuva
--     takımıyla oynayan BOTA karşı savaşır (setup.bot = botun tarafı). Gelen
--     oyuncunun cihazı botu oynatır ve iki tarafın hamlelerini de yazar.
--   * İkisi de gelmezse bot-bot maçı (setup.bot = 'ab'). Savaş deterministik
--     (tohum + iki bot); ağacı açan ilk istemci hesaplayıp sonucu yazar,
--     izleyenler aynı savaşı kendi cihazlarında oynatır.
--   * Pencere kapandıktan 30 dk sonra hâlâ karar yoksa maç berabere.

-- Bot maçı kurar: iki tarafın kadrosu, tohum, ilk sıra.
create or replace function public.tournament_bot_battle(
  p_event text, m public.tournament_bracket, p_bot text,
  p_side_a jsonb, p_side_b jsonb, p_version integer)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  sd bigint := floor(random() * 2147483647)::bigint;
  new_id uuid;
begin
  if m.battle_id is not null then
    update public.battles set status = 'iptal', phase = null, ended_at = now()
    where id = m.battle_id and status = 'suruyor';
  end if;
  insert into public.battles (kind, player_a, player_b, seed, setup, status, phase)
  values ('turnuva', m.player_a, m.player_b, sd,
          jsonb_build_object('v', p_version, 'mode', 'friendly', 'event', p_event,
            'round', m.round, 'slot', m.slot, 'leg', m.leg, 'bot', p_bot,
            'a', p_side_a, 'b', p_side_b, 'seed', sd,
            'first', case when random() < 0.5 then 'a' else 'b' end),
          'suruyor', 'savas')
  returning id into new_id;
  update public.tournament_bracket set battle_id = new_id
  where event_id = p_event and round = m.round and slot = m.slot and leg = m.leg;
  return new_id;
end $$;
revoke execute on function public.tournament_bot_battle(text, public.tournament_bracket, text, jsonb, jsonb, integer) from public, anon, authenticated;

-- Rakip gelmedi: gelen oyuncu rakibin botuna karşı. Döner: savaş satırı.
create or replace function public.tournament_final_vs_bot(p_event text, p_side jsonb, p_version integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  e public.events;
  m public.tournament_bracket;
  bt public.battles;
  opp uuid;
  opp_team jsonb;
  new_id uuid;
begin
  perform public.tournament_final_sync(p_event);
  select * into e from public.events where id = p_event;
  m := public.tournament_bracket_mine(p_event, e);
  if m.event_id is null then raise exception 'maç yok' using errcode = 'TR007'; end if;
  if now() < public.tournament_leg_opens(e, m.round, m.leg)
      + make_interval(mins => coalesce((e.config->>'copy_after_min')::integer, 10)) then
    raise exception 'erken' using errcode = 'TR010';
  end if;
  if m.battle_id is not null then
    select * into bt from public.battles where id = m.battle_id for update;
    if bt.status = 'suruyor' and bt.phase in ('hazirlik', 'savas') then
      if bt.setup ? 'bot' and bt.setup->>'bot' <> 'ab' then
        return to_jsonb(bt); -- yarım kalan bot maçı
      end if;
      raise exception 'rakip burada' using errcode = 'TR011';
    end if;
  end if;
  opp := case when me = m.player_a then m.player_b else m.player_a end;
  select team into opp_team from public.tournament_entries
  where event_id = p_event and player_id = opp;
  if me = m.player_a then
    new_id := public.tournament_bot_battle(p_event, m, 'b', p_side, opp_team, p_version);
  else
    new_id := public.tournament_bot_battle(p_event, m, 'a', opp_team, p_side, p_version);
  end if;
  select * into bt from public.battles where id = new_id;
  return to_jsonb(bt);
end $$;
revoke execute on function public.tournament_final_vs_bot(text, jsonb, integer) from public, anon;
grant execute on function public.tournament_final_vs_bot(text, jsonb, integer) to authenticated;

-- Bot maçının sonucu: tek bot varsa yalnız insan oyuncu, bot-bot'ta ilk
-- bildiren (savaş deterministik). p_winner: 'a' | 'b' | 'draw'.
create or replace function public.tournament_final_report(p_battle uuid, p_winner text, p_hash bigint, p_moves integer)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  bt public.battles;
  bot text;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if p_winner not in ('a', 'b', 'draw') then raise exception 'hatalı sonuç'; end if;
  select * into bt from public.battles where id = p_battle for update;
  if bt.id is null or bt.kind <> 'turnuva' or not (bt.setup ? 'bot') then return; end if;
  if bt.status <> 'suruyor' then return; end if;
  bot := bt.setup->>'bot';
  if bot = 'a' and me <> bt.player_b then return; end if;
  if bot = 'b' and me <> bt.player_a then return; end if;
  update public.battles
  set status = 'bitti', phase = null, ended_at = now(),
      result = coalesce(result, '{}'::jsonb) || jsonb_build_object(
        'report', jsonb_build_object('by', me, 'h', p_hash, 'n', p_moves)),
      winner = case p_winner when 'a' then bt.player_a when 'b' then bt.player_b end
  where id = p_battle;
end $$;
revoke execute on function public.tournament_final_report(uuid, text, bigint, integer) from public, anon;
grant execute on function public.tournament_final_report(uuid, text, bigint, integer) to authenticated;

-- Kararları işler; kimse gelmeyen maçlara bot-bot kurar.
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
  ta jsonb;
  tb jsonb;
begin
  select * into e from public.events where id = p_event;
  if e.id is null then return; end if;
  for r in 1..3 loop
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
      bt := null;
      if m.player_a is null or m.player_b is null then
        w := coalesce(m.player_a, m.player_b); how := 'bay';
      else
        if m.battle_id is not null then
          select * into bt from public.battles where id = m.battle_id;
          if bt.status = 'bitti' and bt.winner is not null then
            w := bt.winner;
            how := case when bt.setup ? 'bot' then 'kopya' else 'canli' end;
          elsif bt.status = 'bitti' then
            how := 'berabere';
          end if;
        end if;
        -- Kimse gelmedi (ya da gelen ayrıldı): bot-bot.
        if how is null
            and now() >= public.tournament_leg_opens(e, r, m.leg)
              + make_interval(mins => coalesce((e.config->>'copy_after_min')::integer, 10) + 2)
            and now() < public.tournament_leg_closes(e, r, m.leg)
            and (bt.id is null or bt.status <> 'suruyor' or bt.phase = 'davet') then
          select team into ta from public.tournament_entries
            where event_id = p_event and player_id = m.player_a;
          select team into tb from public.tournament_entries
            where event_id = p_event and player_id = m.player_b;
          perform public.tournament_bot_battle(p_event, m, 'ab', ta, tb,
            1);
        end if;
        if how is null and now() >= public.tournament_leg_closes(e, r, m.leg)
            + interval '30 minutes' then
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

-- Maça gir: bot oynuyorsa giremez.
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
  -- Gelmeyen oyuncunun yerine bot oynuyor (izleyebilir).
  if bt.status = 'suruyor' and bt.setup ? 'bot' then
    raise exception 'bot oynuyor' using errcode = 'TR012';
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

-- Eski kopya yolu (tournament_matches) artık kullanılmıyor.
revoke execute on function public.tournament_final_copy(text) from authenticated;
