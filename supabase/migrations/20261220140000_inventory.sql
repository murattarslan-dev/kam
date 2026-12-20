-- Sunucu envanteri (Murat 20 Ara, oba takası için): akçe, altı cevher ve
-- kahraman parçaları artık sunucuda da tutulur. Oyuncular arası takasta
-- (oba teklifleri) mal bir oyuncudan ötekine sunucuda, tek işlemde geçer;
-- karşı taraf çevrimdışı olsa da payı hesabına yazılır.
--
-- Telefon değerlerin bir kopyasını tutar (hızlı açılış); kendi kazanç ve
-- harcamalarını inv_apply ile fark (delta) olarak bildirir. Sunucu toplamı
-- döndürür, telefon onu esas alır. Takas işlemleri (oba_offer_*) yetmeyen
-- malı reddeder; inv_apply ise sıfırın altına inmeyi sıfırda keser.
--
-- Not: savaş ganimeti hâlâ telefonda hesaplanıyor; bu tablo hileye karşı
-- tam koruma değil, oyuncular arası geçişin atomik olması içindir.
--
--   ore    : {"od": 12, "sub": 0, ...}       (HeroElement adları)
--   shards : {"bozkurt": 4, "tulpar": 11, ...} (kahraman kimlikleri)

create table public.player_inventory (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  akce bigint not null default 0 check (akce >= 0),
  ore jsonb not null default '{}'::jsonb,
  shards jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.player_inventory enable row level security;
create policy "inventory_read_own" on public.player_inventory for select to authenticated
  using (player_id = (select auth.uid()));
-- Yazma yalnız aşağıdaki işlevlerle.

alter publication supabase_realtime add table public.player_inventory;

-- Kalemin geçerli olup olmadığı.
create or replace function public.inv_valid(p_kind text, p_id text)
returns boolean language sql immutable set search_path = '' as $$
  select case p_kind
    when 'akce' then true
    when 'ore' then p_id in ('od', 'sub', 'toprak', 'agac', 'temur', 'yel')
    when 'shard' then p_id ~ '^[A-Za-z]{2,24}$'
    else false
  end
$$;

create or replace function public.inv_json(r public.player_inventory)
returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('akce', r.akce, 'ore', r.ore, 'shards', r.shards)
$$;

-- Bir oyuncunun tek kalemine ekler (eksi: düşer). p_strict: yetmezse
-- OB007 hatası; değilse sıfırda keser. Satır yoksa açılır.
create or replace function public.inv_add(
  p_player uuid, p_kind text, p_id text, p_qty bigint, p_strict boolean default true)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r public.player_inventory;
  cur bigint;
  nxt bigint;
begin
  if not public.inv_valid(p_kind, p_id) then
    raise exception 'geçersiz kalem' using errcode = 'OB008';
  end if;
  if p_qty = 0 then return; end if;
  insert into public.player_inventory (player_id) values (p_player)
  on conflict (player_id) do nothing;
  select * into r from public.player_inventory where player_id = p_player for update;
  cur := case p_kind
    when 'akce' then r.akce
    when 'ore' then coalesce((r.ore ->> p_id)::bigint, 0)
    else coalesce((r.shards ->> p_id)::bigint, 0)
  end;
  nxt := cur + p_qty;
  if nxt < 0 then
    if p_strict then
      raise exception 'yetersiz' using errcode = 'OB007';
    end if;
    nxt := 0;
  end if;
  update public.player_inventory set
    akce = case when p_kind = 'akce' then nxt else akce end,
    ore = case when p_kind = 'ore' then jsonb_set(ore, array[p_id], to_jsonb(nxt)) else ore end,
    shards = case when p_kind = 'shard' then jsonb_set(shards, array[p_id], to_jsonb(nxt)) else shards end,
    updated_at = now()
  where player_id = p_player;
end $$;
revoke execute on function public.inv_add(uuid, text, text, bigint, boolean) from public, anon, authenticated;

-- İlk eşitleme: satır yoksa telefondaki değerlerle açılır; varsa
-- dokunulmaz. Her iki durumda sunucudaki toplamı döndürür.
create or replace function public.inv_init(p_akce bigint, p_ore jsonb, p_shards jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  r public.player_inventory;
  e record;
  ore jsonb := '{}'::jsonb;
  sh jsonb := '{}'::jsonb;
begin
  if me is null then raise exception 'giriş yok'; end if;
  select * into r from public.player_inventory where player_id = me;
  if found then return public.inv_json(r); end if;
  for e in select key, value from jsonb_each(coalesce(p_ore, '{}'::jsonb)) loop
    if public.inv_valid('ore', e.key) and jsonb_typeof(e.value) = 'number' then
      ore := ore || jsonb_build_object(e.key, greatest(0, (e.value #>> '{}')::numeric::bigint));
    end if;
  end loop;
  for e in select key, value from jsonb_each(coalesce(p_shards, '{}'::jsonb)) loop
    if public.inv_valid('shard', e.key) and jsonb_typeof(e.value) = 'number' then
      sh := sh || jsonb_build_object(e.key, greatest(0, (e.value #>> '{}')::numeric::bigint));
    end if;
  end loop;
  insert into public.player_inventory (player_id, akce, ore, shards)
  values (me, greatest(0, coalesce(p_akce, 0)), ore, sh)
  on conflict (player_id) do nothing;
  select * into r from public.player_inventory where player_id = me;
  return public.inv_json(r);
end $$;

-- Telefonun kendi kazanç/harcama farkları. Toplamı döndürür.
create or replace function public.inv_apply(p_akce bigint, p_ore jsonb, p_shards jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  r public.player_inventory;
  e record;
begin
  if me is null then raise exception 'giriş yok'; end if;
  perform public.inv_add(me, 'akce', '', coalesce(p_akce, 0), false);
  for e in select key, value from jsonb_each(coalesce(p_ore, '{}'::jsonb)) loop
    if public.inv_valid('ore', e.key) and jsonb_typeof(e.value) = 'number' then
      perform public.inv_add(me, 'ore', e.key, (e.value #>> '{}')::numeric::bigint, false);
    end if;
  end loop;
  for e in select key, value from jsonb_each(coalesce(p_shards, '{}'::jsonb)) loop
    if public.inv_valid('shard', e.key) and jsonb_typeof(e.value) = 'number' then
      perform public.inv_add(me, 'shard', e.key, (e.value #>> '{}')::numeric::bigint, false);
    end if;
  end loop;
  insert into public.player_inventory (player_id) values (me)
  on conflict (player_id) do nothing;
  select * into r from public.player_inventory where player_id = me;
  return public.inv_json(r);
end $$;

revoke execute on function public.inv_init(bigint, jsonb, jsonb) from public, anon;
revoke execute on function public.inv_apply(bigint, jsonb, jsonb) from public, anon;
grant execute on function public.inv_init(bigint, jsonb, jsonb) to authenticated;
grant execute on function public.inv_apply(bigint, jsonb, jsonb) to authenticated;
