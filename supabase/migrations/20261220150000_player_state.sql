-- Bütün oyuncu verisi sunucuda (Murat 20 Ara 11:38): telefonda veri
-- tutulmaz, hesaplar sunucuda yapılır.
--
-- player_state.data, packages/kam_core/lib/src/player.dart PlayerData.toJson
-- biçimindedir (akce, crystals, ore{element}, shards{kahraman}, stars, tiers,
-- unlocked, granted, xp, kamXp, bond, health, toz, story, shelf, teams,
-- settings). Tek yazıcı `game` Edge Function'ıdır (service rolüyle, satırı
-- FOR UPDATE kilitleyip kam_core kurallarını çalıştırır) ve aşağıdaki
-- sunucu içi işlevler. İstemci yalnız kendi satırını okur.

create table public.player_state (
  player_id uuid primary key references public.profiles (id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  rev integer not null default 0,
  updated_at timestamptz not null default now()
);

alter table public.player_state enable row level security;

create policy player_state_select_own on public.player_state
  for select to authenticated using (player_id = auth.uid());

revoke insert, update, delete on public.player_state from anon, authenticated;

-- Oba pazarı (oba thread'i) mal hareketlerini inv_add ile yapar; imza aynı
-- kalır, veri artık player_state.data içinde.
create or replace function public.inv_add(
  p_player uuid,
  p_kind text,
  p_id text,
  p_qty bigint,
  p_strict boolean default true
) returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  d jsonb;
  path text[];
  cur bigint;
  nxt bigint;
begin
  if not public.inv_valid(p_kind, p_id) then
    raise exception 'geçersiz kalem' using errcode = 'OB008';
  end if;
  if p_qty = 0 then return; end if;
  insert into public.player_state (player_id) values (p_player)
  on conflict (player_id) do nothing;
  select data into d from public.player_state where player_id = p_player for update;
  path := case p_kind
    when 'akce' then array['akce']
    when 'ore' then array['ore', p_id]
    else array['shards', p_id]
  end;
  cur := coalesce((d #>> path)::bigint, 0);
  nxt := cur + p_qty;
  if nxt < 0 then
    if p_strict then
      raise exception 'yetersiz' using errcode = 'OB007';
    end if;
    nxt := 0;
  end if;
  if p_kind <> 'akce' and not (d ? path[1]) then
    d := jsonb_set(d, array[path[1]], '{}'::jsonb);
  end if;
  update public.player_state set
    data = jsonb_set(d, path, to_jsonb(nxt)),
    rev = rev + 1,
    updated_at = now()
  where player_id = p_player;
end $$;

revoke execute on function public.inv_add(uuid, text, text, bigint, boolean) from public, anon, authenticated;

-- Savaş gücü ve Şan artık yalnız sunucuda yazılır; oyuncu adını, resmini ve
-- PvP takımını kendisi değiştirebilir.
revoke update on public.profiles from authenticated;
grant update (display_name, avatar, pvp_team) on public.profiles to authenticated;

-- Oba pazarındaki alışverişler satırı başka oyuncu adına değiştirir;
-- istemci Realtime ile haberdar olur.
alter publication supabase_realtime add table public.player_state;

-- Ara çözüm player_inventory'deki (oba thread'i) akçe/cevher/parça
-- toplamları ilk kayda taşınır.
insert into public.player_state (player_id, data)
select player_id, jsonb_build_object('akce', akce, 'ore', ore, 'shards', shards)
from public.player_inventory
on conflict (player_id) do nothing;
