-- Arkadaşlık (Murat 20 Ara): oyuncular birbirine arkadaş isteği gönderir,
-- karşı taraf kabul edince arkadaş olurlar. Arkadaşla doğrudan dostluk
-- maçı açılır (davet kodu gerekmez).
--
-- Her oyuncu çifti için TEK satır (çift sırasız benzersiz). Durum:
--   bekliyor : requester istek gönderdi, addressee cevap verecek
--   arkadas  : kabul edildi
--   bitti    : reddedildi, geri alındı ya da arkadaşlıktan çıkarıldı
-- Satır silinmez, durum değişir: Realtime'da silme olayları süzülemediği
-- için her iki taraf da yalnız kendi satırlarını dinleyebilsin diye.
-- Reddeden/çıkaran ended_by'a yazılır; reddedilen 24 saat yeniden istek
-- gönderemez (ısrar engeli).
--
-- Sonra (bu tabloya dokunmadan eklenebilsin diye ayrı tutuldu):
--   andaşlık: arkadaşlar arasında ayrı bir bağ (andaslar tablosu,
--             friendships(id)'ye bağlanır, iki tarafın onayıyla)
--   oba (ittifak): obalar + oba_uyeleri tabloları; arkadaşlık şartı yok.
--
-- İstemci tabloya doğrudan yazamaz; yalnız işlevlerle. Herkes yalnız
-- kendi satırlarını okur.

create table public.friendships (
  id bigint generated always as identity primary key,
  requester uuid not null references public.profiles(id) on delete cascade,
  addressee uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'bekliyor'
    check (status in ('bekliyor', 'arkadas', 'bitti')),
  ended_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (requester <> addressee)
);
create unique index friendships_pair_idx on public.friendships
  (least(requester, addressee), greatest(requester, addressee));
create index friendships_requester_idx on public.friendships (requester, status);
create index friendships_addressee_idx on public.friendships (addressee, status);

alter table public.friendships enable row level security;
create policy "friendships_read_own" on public.friendships for select to authenticated
  using (auth.uid() in (requester, addressee));

alter publication supabase_realtime add table public.friendships;

-- Sınırlar.
create or replace function public.friend_count(p_player uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.friendships
  where status = 'arkadas' and p_player in (requester, addressee)
$$;
revoke execute on function public.friend_count(uuid) from public, anon, authenticated;

-- Arkadaş isteği. Dönüş:
--   'gonderildi' : istek gönderildi
--   'arkadas'    : karşı taraf zaten istek göndermişti, arkadaş oldunuz
--   'bekliyor'   : isteğin zaten bekliyor
--   'zaten'      : zaten arkadaşsınız
-- Hatalar: FR001 kendine, FR002 oyuncu yok, FR003 arkadaş sınırı (100),
-- FR004 bekleyen giden istek sınırı (50), FR005 reddedildin, 24 saat bekle.
create or replace function public.friend_request(p_target uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f public.friendships;
  had boolean;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if p_target = me then
    raise exception 'kendine istek gönderemezsin' using errcode = 'FR001';
  end if;
  if not exists (select 1 from public.profiles where id = p_target) then
    raise exception 'oyuncu yok' using errcode = 'FR002';
  end if;

  select * into f from public.friendships
  where least(requester, addressee) = least(me, p_target)
    and greatest(requester, addressee) = greatest(me, p_target)
  for update;
  had := found;

  if had then
    if f.status = 'arkadas' then return 'zaten'; end if;
    if f.status = 'bekliyor' and f.requester = me then return 'bekliyor'; end if;
    if f.status = 'bekliyor' then
      -- Karşı taraf zaten istemiş: kabul sayılır.
      if public.friend_count(me) >= 100 or public.friend_count(p_target) >= 100 then
        raise exception 'arkadaş sınırı' using errcode = 'FR003';
      end if;
      update public.friendships set status = 'arkadas', ended_by = null, updated_at = now()
      where id = f.id;
      return 'arkadas';
    end if;
    -- bitti: karşı taraf son 24 saatte reddettiyse/çıkardıysa bekle.
    if f.ended_by = p_target and f.updated_at > now() - interval '24 hours' then
      raise exception 'yeniden istek için bekle' using errcode = 'FR005';
    end if;
  end if;

  if public.friend_count(me) >= 100 then
    raise exception 'arkadaş sınırı' using errcode = 'FR003';
  end if;
  if (select count(*) from public.friendships
      where requester = me and status = 'bekliyor') >= 50 then
    raise exception 'bekleyen istek sınırı' using errcode = 'FR004';
  end if;

  if had then
    update public.friendships
    set requester = me, addressee = p_target, status = 'bekliyor',
        ended_by = null, created_at = now(), updated_at = now()
    where id = f.id;
  else
    insert into public.friendships (requester, addressee) values (me, p_target);
  end if;
  return 'gonderildi';
end $$;

-- Gelen isteğe cevap. true: arkadaş oldunuz (kabulde).
create or replace function public.friend_answer(p_id bigint, p_accept boolean)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f public.friendships;
begin
  select * into f from public.friendships where id = p_id for update;
  if not found or f.addressee is distinct from me or f.status <> 'bekliyor' then
    return false;
  end if;
  if p_accept then
    if public.friend_count(me) >= 100 or public.friend_count(f.requester) >= 100 then
      raise exception 'arkadaş sınırı' using errcode = 'FR003';
    end if;
    update public.friendships set status = 'arkadas', updated_at = now() where id = p_id;
    return true;
  end if;
  update public.friendships set status = 'bitti', ended_by = me, updated_at = now()
  where id = p_id;
  return false;
end $$;

-- Giden isteği geri alır ya da arkadaşlıktan çıkarır.
create or replace function public.friend_remove(p_other uuid)
returns void language sql security definer set search_path = '' as $$
  update public.friendships
  set status = 'bitti', ended_by = auth.uid(), updated_at = now()
  where least(requester, addressee) = least(auth.uid(), p_other)
    and greatest(requester, addressee) = greatest(auth.uid(), p_other)
    and status in ('bekliyor', 'arkadas')
    and auth.uid() in (requester, addressee)
$$;

-- Arkadaşa doğrudan dostluk maçı daveti (kod yok): arkadaş 30 sn içinde
-- pvp_answer ile cevaplar. Ganimetsiz (mode 'friendly').
create or replace function public.pvp_invite_friend(p_target uuid, p_side jsonb, p_version integer)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  new_id uuid;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if not exists (
    select 1 from public.friendships
    where status = 'arkadas'
      and least(requester, addressee) = least(me, p_target)
      and greatest(requester, addressee) = greatest(me, p_target)
  ) then
    raise exception 'arkadaş değilsiniz' using errcode = 'FR006';
  end if;
  perform public.pvp_close_invites(me);
  insert into public.battles (kind, player_a, player_b, seed, setup, status, phase, expires_at)
  values ('dostluk', me, p_target, floor(random() * 2147483647)::bigint,
          jsonb_build_object('v', p_version, 'mode', 'friendly', 'a', p_side),
          'suruyor', 'davet', now() + interval '30 seconds')
  returning id into new_id;
  return new_id;
end $$;

revoke execute on function public.friend_request(uuid) from public, anon;
revoke execute on function public.friend_answer(bigint, boolean) from public, anon;
revoke execute on function public.friend_remove(uuid) from public, anon;
revoke execute on function public.pvp_invite_friend(uuid, jsonb, integer) from public, anon;
grant execute on function public.friend_request(uuid) to authenticated;
grant execute on function public.friend_answer(bigint, boolean) to authenticated;
grant execute on function public.friend_remove(uuid) to authenticated;
grant execute on function public.pvp_invite_friend(uuid, jsonb, integer) to authenticated;
