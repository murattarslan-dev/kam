-- PvP (Murat 19 Ara): dostluk odası (davet kodu), profilden meydan okuma,
-- Şan puanı. Motor sunucuda yok: iki cihaz da savaşı hesaplar (lockstep),
-- sunucu yalnız odayı kurar, hamle sırasını korur ve sonucu iki tarafın
-- raporu uyuşunca işler.
--
-- Savaşın akışı yeni "phase" sütununda (status açıkken 'suruyor' kalır):
--   davet    : oda açıldı (kod bekliyor) ya da meydan okuma cevap bekliyor
--   hazirlik : iki taraf hazır, "Sırayı rakibe ver" penceresi (starts_at'e kadar)
--   savas    : hamleler yazılıyor
-- Biten savaşta status 'bitti'/'iptal', phase null. Meydan okuma kind='pvp',
-- dostluk kind='dostluk'.
--
-- Savaş satırlarına istemci doğrudan yazamaz: oda/sonuç yalnız işlevlerle.
-- (Murat bu kısmı 19 Ara'da panelin SQL Editor'ünde çalıştırdı.)

alter table public.profiles
  add column san integer not null default 1000,
  -- Oyuncunun son PvP takımı (wire biçiminde SideSetup): çevrimdışıyken
  -- dijital kopyası bu takımla savaşır.
  add column pvp_team jsonb;
create index profiles_san_idx on public.profiles (san desc);

create or replace function public.guard_profile_san()
returns trigger language plpgsql set search_path = '' as $$
begin
  -- İstemci Şan'ı değiştiremez; sunucu işlevleri tanımlayıcının yetkisiyle
  -- çalıştığı için değiştirebilir.
  if new.san is distinct from old.san and current_user in ('authenticated', 'anon') then
    new.san := old.san;
  end if;
  return new;
end $$;
revoke execute on function public.guard_profile_san() from public, anon, authenticated;

create trigger profiles_guard_san
  before update on public.profiles
  for each row execute function public.guard_profile_san();

alter table public.battles
  add column invite_code text,
  add column expires_at timestamptz,
  add column starts_at timestamptz,
  add column phase text check (phase in ('davet', 'hazirlik', 'savas'));
create unique index battles_invite_phase_idx on public.battles (invite_code)
  where phase = 'davet' and invite_code is not null;
create index battles_open_b_idx on public.battles (player_b, status)
  where status in ('davet', 'hazirlik', 'suruyor');

drop policy "battles_insert" on public.battles;
drop policy "battles_update_participants" on public.battles;

-- Oda ve meydan okuma cevapları anında görünsün.
alter publication supabase_realtime add table public.battles;

-- Hamle numaraları boşluksuz artar; hamle yalnız savaş evresinde yazılır.
create or replace function public.check_move_no()
returns trigger language plpgsql set search_path = '' as $$
declare last_no integer;
begin
  if not exists (select 1 from public.battles where id = new.battle_id and phase = 'savas') then
    raise exception 'savaş başlamadı' using errcode = 'PV004';
  end if;
  select coalesce(max(move_no), 0) into last_no
  from public.battle_moves where battle_id = new.battle_id;
  if new.move_no <> last_no + 1 then
    raise exception 'beklenen hamle no %', last_no + 1 using errcode = 'PV000';
  end if;
  return new;
end $$;
revoke execute on function public.check_move_no() from public, anon, authenticated;

create trigger battle_moves_check_no
  before insert on public.battle_moves
  for each row execute function public.check_move_no();

-- ------------------------------------------------------------ yardımcılar

-- Töre muafiyeti: son 24 saatte bu iki oyuncu arasında çekilmeye izin veren
-- (bağışlayan) oyuncu.
create or replace function public.pvp_merciful(p_x uuid, p_y uuid)
returns uuid language sql stable security definer set search_path = '' as $$
  select m.player_id
  from public.battle_moves m
  join public.battles b on b.id = m.battle_id
  where ((b.player_a = p_x and b.player_b = p_y) or (b.player_a = p_y and b.player_b = p_x))
    and m.move->>'t' = 'retreatAnswer'
    and (m.move->>'ok')::boolean
    and m.created_at > now() - interval '24 hours'
  order by m.created_at desc
  limit 1
$$;
revoke execute on function public.pvp_merciful(uuid, uuid) from public, anon, authenticated;

-- İki taraf da hazır: rakip tarafını ve muafiyeti yazar, hazırlığı açar.
create or replace function public.pvp_ready(p_battle uuid, p_b uuid, p_side jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  b public.battles;
  merciful uuid;
  s jsonb;
begin
  select * into b from public.battles where id = p_battle for update;
  s := b.setup || jsonb_build_object('b', p_side);
  merciful := public.pvp_merciful(b.player_a, p_b);
  if merciful = b.player_a then
    s := s || '{"toreExempt":"a"}';
  elsif merciful = p_b then
    s := s || '{"toreExempt":"b"}';
  end if;
  update public.battles
  set player_b = p_b, setup = s, phase = 'hazirlik',
      invite_code = null, expires_at = null,
      starts_at = now() + interval '10 seconds'
  where id = p_battle;
end $$;
revoke execute on function public.pvp_ready(uuid, uuid, jsonb) from public, anon, authenticated;

-- Oyuncunun yarım kalan davetlerini kapatır.
create or replace function public.pvp_close_invites(p_player uuid)
returns void language sql security definer set search_path = '' as $$
  update public.battles set status = 'iptal', phase = null, ended_at = now(), invite_code = null
  where player_a = p_player and phase = 'davet'
$$;
revoke execute on function public.pvp_close_invites(uuid) from public, anon, authenticated;

-- ----------------------------------------------------------- dostluk odası

-- Oda açar, 6 haneli kod döner. [p_side]: wire biçiminde tarafın kadrosu.
create or replace function public.pvp_create_room(p_side jsonb, p_version integer)
returns table (battle_id uuid, code text)
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  c text;
  new_id uuid;
begin
  if me is null then raise exception 'giriş yok'; end if;
  perform public.pvp_close_invites(me);
  loop
    c := lpad((floor(random() * 1000000))::int::text, 6, '0');
    exit when not exists (
      select 1 from public.battles where invite_code = c and phase = 'davet');
  end loop;
  insert into public.battles (kind, player_a, seed, setup, status, phase, invite_code, expires_at)
  values ('dostluk', me, floor(random() * 2147483647)::bigint,
          jsonb_build_object('v', p_version, 'mode', 'friendly', 'a', p_side),
          'suruyor', 'davet', c, now() + interval '15 minutes')
  returning id into new_id;
  return query select new_id, c;
end $$;

-- Koda katılır; savaşın kimliğini döner.
create or replace function public.pvp_join_room(p_code text, p_side jsonb, p_version integer)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  b public.battles;
begin
  if me is null then raise exception 'giriş yok'; end if;
  select * into b from public.battles
  where invite_code = p_code and phase = 'davet' and kind = 'dostluk'
    and expires_at > now()
  for update;
  if not found then
    raise exception 'oda bulunamadı' using errcode = 'PV001';
  end if;
  if b.player_a = me then
    raise exception 'kendi odana katılamazsın' using errcode = 'PV002';
  end if;
  if (b.setup->>'v')::int <> p_version then
    raise exception 'sürüm uyuşmuyor' using errcode = 'PV003';
  end if;
  perform public.pvp_close_invites(me);
  perform public.pvp_ready(b.id, me, p_side);
  return b.id;
end $$;

-- ------------------------------------------------------------ meydan okuma

-- Profilden meydan okuma: rakip 30 sn içinde cevaplar.
create or replace function public.pvp_challenge(p_target uuid, p_side jsonb, p_version integer)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  new_id uuid;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if p_target = me then
    raise exception 'kendine meydan okuyamazsın' using errcode = 'PV002';
  end if;
  perform public.pvp_close_invites(me);
  insert into public.battles (kind, player_a, player_b, seed, setup, status, phase, expires_at)
  values ('pvp', me, p_target, floor(random() * 2147483647)::bigint,
          jsonb_build_object('v', p_version, 'mode', 'pvp', 'a', p_side),
          'suruyor', 'davet', now() + interval '30 seconds')
  returning id into new_id;
  return new_id;
end $$;

-- Meydan okumaya cevap. Kabulde [p_side] rakibin kadrosu.
create or replace function public.pvp_answer(p_battle uuid, p_accept boolean, p_side jsonb, p_version integer)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  b public.battles;
begin
  select * into b from public.battles where id = p_battle for update;
  if not found or b.player_b is distinct from me or b.phase is distinct from 'davet' then
    return false;
  end if;
  if not p_accept or b.expires_at <= now() or (b.setup->>'v')::int <> p_version then
    update public.battles set status = 'iptal', phase = null, ended_at = now() where id = p_battle;
    return false;
  end if;
  perform public.pvp_close_invites(me);
  perform public.pvp_ready(b.id, me, p_side);
  return true;
end $$;

-- Davet eden vazgeçer (oda ya da meydan okuma).
create or replace function public.pvp_cancel(p_battle uuid)
returns void language sql security definer set search_path = '' as $$
  update public.battles set status = 'iptal', phase = null, ended_at = now(), invite_code = null
  where id = p_battle and player_a = auth.uid() and phase in ('davet', 'hazirlik')
$$;

-- ------------------------------------------------------------ savaş başı

-- "Sırayı rakibe ver": hazırlık penceresinde ilk basan verir, rakip başlar.
-- Savaşı hemen başlatır. true: basan bu oyuncu oldu.
create or replace function public.pvp_give_turn(p_battle uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  b public.battles;
  my_side text;
begin
  select * into b from public.battles where id = p_battle for update;
  if not found or b.phase is distinct from 'hazirlik' or b.starts_at <= now() then
    return false;
  end if;
  if me = b.player_a then my_side := 'a';
  elsif me = b.player_b then my_side := 'b';
  else return false;
  end if;
  update public.battles
  set phase = 'savas',
      setup = setup || jsonb_build_object(
        'seed', seed, 'gentleman', my_side,
        'first', case when my_side = 'a' then 'b' else 'a' end)
  where id = p_battle;
  return true;
end $$;

-- Hazırlık süresi bitti, kimse sırayı vermedi: başlayan tohumdan rastgele.
-- Her iki cihaz da çağırabilir; kurulumun son hâlini döner.
create or replace function public.pvp_begin(p_battle uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  b public.battles;
begin
  select * into b from public.battles where id = p_battle for update;
  if not found or me not in (b.player_a, b.player_b) then return null; end if;
  if b.phase = 'hazirlik' and b.starts_at <= now() then
    update public.battles
    set phase = 'savas',
        setup = setup || jsonb_build_object(
          'seed', seed,
          'first', case when random() < 0.5 then 'a' else 'b' end)
    where id = p_battle
    returning * into b;
  end if;
  if b.phase = 'savas' or b.status = 'bitti' then return b.setup; end if;
  return null;
end $$;

-- ------------------------------------------------------------ savaş sonu

-- Elo (K=32) ile Şan değişimi; [p_score] a için 1, 0,5 ya da 0.
create or replace function public.pvp_apply_san(p_battle uuid, p_score numeric)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  b public.battles;
  ra integer;
  rb integer;
  ea numeric;
  d integer;
begin
  select * into b from public.battles where id = p_battle;
  select san into ra from public.profiles where id = b.player_a for update;
  select san into rb from public.profiles where id = b.player_b for update;
  ea := 1 / (1 + power(10, (rb - ra) / 400.0));
  d := round(32 * (p_score - ea));
  update public.profiles set san = greatest(0, san + d) where id = b.player_a;
  update public.profiles set san = greatest(0, san - d) where id = b.player_b;
  return jsonb_build_object('a', d, 'b', -d);
end $$;
revoke execute on function public.pvp_apply_san(uuid, numeric) from public, anon, authenticated;

-- Oyuncu sonucu bildirir: [p_winner] 'a', 'b' ya da 'draw'; [p_hash] son
-- durum özeti; [p_moves] günlükteki hamle sayısı. İki rapor uyuşunca savaş
-- biter, meydan okumada Şan işler. Rakip hiç bildirmezse yalnız savaş
-- rakibin süre aşımıyla bittiyse (günlüğün son hamlesi kaybedenin
-- timeout'u) tek rapor yeter. Döner: {status, san?}.
create or replace function public.pvp_finish(p_battle uuid, p_winner text, p_hash bigint, p_moves integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  b public.battles;
  report jsonb := jsonb_build_object('w', p_winner, 'h', p_hash, 'n', p_moves);
  reports jsonb;
  other jsonb;
  last_move jsonb;
  agreed boolean := false;
  san jsonb;
  res jsonb;
begin
  if p_winner not in ('a', 'b', 'draw') then raise exception 'hatalı sonuç'; end if;
  select * into b from public.battles where id = p_battle for update;
  if not found or me not in (b.player_a, b.player_b) then return null; end if;
  if b.status = 'bitti' then
    return jsonb_build_object('status', 'bitti', 'san', b.result->'san');
  end if;
  if b.status <> 'suruyor' or b.phase is distinct from 'savas' then
    return jsonb_build_object('status', b.status);
  end if;

  reports := coalesce(b.result->'reports', '{}'::jsonb) || jsonb_build_object(me::text, report);
  other := reports->(case when me = b.player_a then b.player_b else b.player_a end)::text;
  if other is not null then
    agreed := other = report;
  else
    select move into last_move from public.battle_moves
    where battle_id = p_battle order by move_no desc limit 1;
    agreed := p_winner <> 'draw'
      and (select count(*) from public.battle_moves where battle_id = p_battle) = p_moves
      and last_move->>'t' = 'timeout'
      and last_move->>'s' <> p_winner;
  end if;

  res := coalesce(b.result, '{}'::jsonb) || jsonb_build_object('reports', reports);
  if not agreed then
    if other is not null then
      -- İki cihaz farklı sonuç buldu: savaş Şan'sız kapanır.
      update public.battles
      set status = 'bitti', phase = null, ended_at = now(), result = res || '{"desync":true}'
      where id = p_battle;
      return jsonb_build_object('status', 'bitti', 'desync', true);
    end if;
    update public.battles set result = res where id = p_battle;
    return jsonb_build_object('status', 'suruyor');
  end if;

  if b.kind = 'pvp' then
    san := public.pvp_apply_san(p_battle,
      case p_winner when 'a' then 1 when 'b' then 0 else 0.5 end);
    res := res || jsonb_build_object('san', san);
  end if;
  update public.battles
  set status = 'bitti', phase = null, ended_at = now(), result = res,
      winner = case p_winner when 'a' then b.player_a when 'b' then b.player_b end
  where id = p_battle;
  return jsonb_build_object('status', 'bitti', 'san', san);
end $$;

revoke execute on function public.pvp_create_room(jsonb, integer) from public, anon;
revoke execute on function public.pvp_join_room(text, jsonb, integer) from public, anon;
revoke execute on function public.pvp_challenge(uuid, jsonb, integer) from public, anon;
revoke execute on function public.pvp_answer(uuid, boolean, jsonb, integer) from public, anon;
revoke execute on function public.pvp_cancel(uuid) from public, anon;
revoke execute on function public.pvp_give_turn(uuid) from public, anon;
revoke execute on function public.pvp_begin(uuid) from public, anon;
revoke execute on function public.pvp_finish(uuid, text, bigint, integer) from public, anon;
grant execute on function public.pvp_create_room(jsonb, integer) to authenticated;
grant execute on function public.pvp_join_room(text, jsonb, integer) to authenticated;
grant execute on function public.pvp_challenge(uuid, jsonb, integer) to authenticated;
grant execute on function public.pvp_answer(uuid, boolean, jsonb, integer) to authenticated;
grant execute on function public.pvp_cancel(uuid) to authenticated;
grant execute on function public.pvp_give_turn(uuid) to authenticated;
grant execute on function public.pvp_begin(uuid) to authenticated;
grant execute on function public.pvp_finish(uuid, text, bigint, integer) to authenticated;
