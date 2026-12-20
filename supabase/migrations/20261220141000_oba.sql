-- Obalar (Murat 20 Ara): oyuncular kendi aralarında oba (ittifak) kurup
-- yönetir. Bir oyuncu tek obada olur.
--
--   Roller : lider (1), yardımcı (en çok 4), üye. Oba en çok 30 kişi.
--   Katılma: acik (doğrudan katılır), basvuru (lider/yardımcı onaylar),
--            davet (yalnız davetle). min_power: katılmak için en az güç.
--   Yetki  : lider her şeyi yapar, liderliği devreder, obayı dağıtır.
--            Yardımcı başvuru/davet yönetir, üye atar (yardımcı atamaz),
--            oba postası gönderir, ayarları değiştirir.
--   Kurma  : 1.000 akçe (sunucu envanterinden).
--   Ayrılma: lider ayrılırsa liderlik en eski yardımcıya, yoksa en eski
--            üyeye geçer; son kişi ayrılırsa oba dağılır.
--
-- Oba sohbeti oba_messages'ta (yalnız üyeler okur/yazar); sistem
-- satırları (katıldı, ayrıldı...) işlevlerden yazılır.
--
-- Oba takası (Pazar'ın Oba sekmesi): üye elindeki bir malı (akçe, cevher,
-- parça) istediği karşılıkla, kendi koyduğu miktarlarla satışa koyar.
-- Koyulan mal hemen envanterinden düşer (emanet); biri alınca karşılık
-- satıcıya, mal alıcıya geçer; iptal ya da obadan ayrılınca mal geri
-- döner. Oyuncu başına en çok 5 açık teklif. Kristal takasa girmez.
--
-- Değişiklik bildirimleri: obalar.rev her üye/başvuru/ayar değişikliğinde
-- artar; istemci obalar satırını Realtime ile dinleyip yeniler.
--
-- Hata kodları:
--   OB001 zaten bir obadasın        OB008 geçersiz değer
--   OB002 obada değilsin            OB009 teklif sınırı (5)
--   OB003 yetkin yok                OB010 teklif yok ya da kapandı
--   OB004 bu ad alınmış             OB011 gücün yetmiyor
--   OB005 oba dolu                  OB012 oba yalnız davetle
--   OB006 oba yok                   OB013 çok hızlı (sohbet)
--   OB007 yetersiz (envanter)       OB014 posta sınırı / yardımcı sınırı

create table public.obalar (
  id bigint generated always as identity primary key,
  name text not null check (char_length(btrim(name)) between 3 and 20),
  motto text not null default '' check (char_length(motto) <= 120),
  banner text not null default 'bozkurt' check (banner ~ '^[A-Za-z]{2,24}$'),
  join_mode text not null default 'acik' check (join_mode in ('acik', 'basvuru', 'davet')),
  min_power bigint not null default 0 check (min_power >= 0),
  leader_id uuid references public.profiles(id) on delete set null,
  member_count integer not null default 0,
  rev bigint not null default 0,
  created_at timestamptz not null default now()
);
create unique index obalar_name_idx on public.obalar (lower(btrim(name)));

create table public.oba_members (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  oba_id bigint not null references public.obalar(id) on delete cascade,
  role text not null default 'uye' check (role in ('lider', 'yardimci', 'uye')),
  joined_at timestamptz not null default now()
);
create index oba_members_oba_idx on public.oba_members (oba_id);

create table public.oba_requests (
  id bigint generated always as identity primary key,
  oba_id bigint not null references public.obalar(id) on delete cascade,
  player_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('basvuru', 'davet')),
  status text not null default 'bekliyor' check (status in ('bekliyor', 'kabul', 'red', 'iptal')),
  by_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index oba_requests_open_idx on public.oba_requests (oba_id, player_id)
  where status = 'bekliyor';
create index oba_requests_player_idx on public.oba_requests (player_id, status);

create table public.oba_messages (
  id bigint generated always as identity primary key,
  oba_id bigint not null references public.obalar(id) on delete cascade,
  player_id uuid references public.profiles(id) on delete set null,
  sender_name text not null default '',
  kind text not null default 'mesaj' check (kind in ('mesaj', 'sistem')),
  body text not null check (char_length(btrim(body)) between 1 and 300),
  created_at timestamptz not null default now()
);
create index oba_messages_oba_idx on public.oba_messages (oba_id, id desc);

create table public.oba_offers (
  id bigint generated always as identity primary key,
  oba_id bigint not null references public.obalar(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  give_kind text not null,
  give_id text not null default '',
  give_qty bigint not null check (give_qty between 1 and 1000000),
  want_kind text not null,
  want_id text not null default '',
  want_qty bigint not null check (want_qty between 1 and 1000000),
  status text not null default 'acik' check (status in ('acik', 'satildi', 'iptal')),
  buyer_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  closed_at timestamptz
);
create index oba_offers_oba_idx on public.oba_offers (oba_id, status);
create index oba_offers_seller_idx on public.oba_offers (seller_id, status);

-- ------------------------------------------------------------------ yardımcılar

create or replace function public.oba_of(p_player uuid)
returns bigint language sql stable security definer set search_path = '' as $$
  select oba_id from public.oba_members where player_id = p_player
$$;

create or replace function public.oba_role(p_player uuid)
returns text language sql stable security definer set search_path = '' as $$
  select role from public.oba_members where player_id = p_player
$$;
revoke execute on function public.oba_role(uuid) from public, anon;
grant execute on function public.oba_of(uuid) to authenticated;
grant execute on function public.oba_role(uuid) to authenticated;

-- Üye sayısını yeniler, rev'i artırır.
create or replace function public.oba_touch(p_oba bigint)
returns void language sql security definer set search_path = '' as $$
  update public.obalar set
    member_count = (select count(*) from public.oba_members where oba_id = p_oba),
    rev = rev + 1
  where id = p_oba
$$;
revoke execute on function public.oba_touch(bigint) from public, anon, authenticated;

create or replace function public.oba_system(p_oba bigint, p_body text)
returns void language sql security definer set search_path = '' as $$
  insert into public.oba_messages (oba_id, kind, body) values (p_oba, 'sistem', left(p_body, 300))
$$;
revoke execute on function public.oba_system(bigint, text) from public, anon, authenticated;

create or replace function public.oba_name_of(p_player uuid)
returns text language sql stable security definer set search_path = '' as $$
  select coalesce(display_name, '?') from public.profiles where id = p_player
$$;
revoke execute on function public.oba_name_of(uuid) from public, anon, authenticated;

-- Oyuncuya oba postası (olay türü + veri).
create or replace function public.oba_mail_to(
  p_player uuid, p_oba bigint, p_event text, p_sender uuid, p_extra jsonb default '{}'::jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  insert into public.mail (player_id, kind, sender_id, data)
  select p_player, 'oba', p_sender,
    jsonb_build_object('oba_id', p_oba, 'oba_name', o.name, 'event', p_event) || coalesce(p_extra, '{}'::jsonb)
  from public.obalar o where o.id = p_oba;
exception when others then
  -- Posta yazılamazsa asıl işlem bozulmasın.
  null;
end $$;
revoke execute on function public.oba_mail_to(uuid, bigint, text, uuid, jsonb) from public, anon, authenticated;

-- Oyuncunun açık tekliflerini kapatıp emaneti geri verir.
create or replace function public.oba_refund_offers(p_player uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  f public.oba_offers;
begin
  for f in select * from public.oba_offers
           where seller_id = p_player and status = 'acik' for update loop
    perform public.inv_add(f.seller_id, f.give_kind, f.give_id, f.give_qty);
    update public.oba_offers set status = 'iptal', closed_at = now() where id = f.id;
  end loop;
end $$;
revoke execute on function public.oba_refund_offers(uuid) from public, anon, authenticated;

-- Oyuncuyu obaya ekler (sınırlar denetlenir), bekleyen isteklerini kapatır.
create or replace function public.oba_add_member(p_oba bigint, p_player uuid, p_role text default 'uye')
returns void language plpgsql security definer set search_path = '' as $$
declare
  o public.obalar;
begin
  select * into o from public.obalar where id = p_oba for update;
  if not found then raise exception 'oba yok' using errcode = 'OB006'; end if;
  if exists (select 1 from public.oba_members where player_id = p_player) then
    raise exception 'zaten bir obada' using errcode = 'OB001';
  end if;
  if (select count(*) from public.oba_members where oba_id = p_oba) >= 30 then
    raise exception 'oba dolu' using errcode = 'OB005';
  end if;
  insert into public.oba_members (player_id, oba_id, role) values (p_player, p_oba, p_role);
  update public.oba_requests set status = 'iptal', updated_at = now()
  where player_id = p_player and status = 'bekliyor';
  perform public.oba_touch(p_oba);
  perform public.oba_system(p_oba, public.oba_name_of(p_player) || ' obaya katıldı.');
end $$;
revoke execute on function public.oba_add_member(bigint, uuid, text) from public, anon, authenticated;

-- Oyuncuyu obadan çıkarır; lider çıkıyorsa liderlik devredilir, son kişi
-- çıkıyorsa oba dağılır.
create or replace function public.oba_remove_member(p_player uuid, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  m public.oba_members;
  heir uuid;
begin
  select * into m from public.oba_members where player_id = p_player for update;
  if not found then return; end if;
  perform 1 from public.obalar where id = m.oba_id for update;
  perform public.oba_refund_offers(p_player);
  delete from public.oba_members where player_id = p_player;
  if not exists (select 1 from public.oba_members where oba_id = m.oba_id) then
    delete from public.obalar where id = m.oba_id;
    return;
  end if;
  if m.role = 'lider' then
    select player_id into heir from public.oba_members where oba_id = m.oba_id
    order by (role = 'yardimci') desc, joined_at asc limit 1;
    update public.oba_members set role = 'lider' where player_id = heir;
    update public.obalar set leader_id = heir where id = m.oba_id;
    perform public.oba_system(m.oba_id, public.oba_name_of(heir) || ' obanın yeni lideri.');
  end if;
  perform public.oba_touch(m.oba_id);
  if p_note is not null then
    perform public.oba_system(m.oba_id, public.oba_name_of(p_player) || ' ' || p_note);
  end if;
end $$;
revoke execute on function public.oba_remove_member(uuid, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ işlevler

-- Oba kurar (1.000 akçe). Dönüş: oba kimliği.
create or replace function public.oba_create(
  p_name text, p_motto text, p_join_mode text, p_banner text, p_min_power bigint default 0)
returns bigint language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if exists (select 1 from public.oba_members where player_id = me) then
    raise exception 'zaten bir obada' using errcode = 'OB001';
  end if;
  if exists (select 1 from public.obalar where lower(btrim(name)) = lower(btrim(p_name))) then
    raise exception 'ad alınmış' using errcode = 'OB004';
  end if;
  perform public.inv_add(me, 'akce', '', -1000);
  begin
    insert into public.obalar (name, motto, banner, join_mode, min_power, leader_id)
    values (btrim(p_name), btrim(coalesce(p_motto, '')), coalesce(p_banner, 'bozkurt'),
            coalesce(p_join_mode, 'acik'), greatest(0, coalesce(p_min_power, 0)), me)
    returning id into oid;
  exception
    when unique_violation then raise exception 'ad alınmış' using errcode = 'OB004';
    when check_violation then raise exception 'geçersiz' using errcode = 'OB008';
  end;
  insert into public.oba_members (player_id, oba_id, role) values (me, oid, 'lider');
  update public.oba_requests set status = 'iptal', updated_at = now()
  where player_id = me and status = 'bekliyor';
  perform public.oba_touch(oid);
  perform public.oba_system(oid, public.oba_name_of(me) || ' obayı kurdu.');
  return oid;
end $$;

-- Ayarlar (lider/yardımcı).
create or replace function public.oba_update(
  p_motto text, p_join_mode text, p_banner text, p_min_power bigint)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if public.oba_role(me) not in ('lider', 'yardimci') then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  begin
    update public.obalar set
      motto = btrim(coalesce(p_motto, motto)),
      join_mode = coalesce(p_join_mode, join_mode),
      banner = coalesce(p_banner, banner),
      min_power = greatest(0, coalesce(p_min_power, min_power)),
      rev = rev + 1
    where id = oid;
  exception when check_violation then
    raise exception 'geçersiz' using errcode = 'OB008';
  end;
end $$;

-- Katıl ya da başvur. Dönüş: 'katildi' | 'basvurdu' | 'bekliyor'.
-- Bu obadan davetin varsa doğrudan katılırsın.
create or replace function public.oba_join(p_oba bigint)
returns text language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  o public.obalar;
  pw bigint;
begin
  if me is null then raise exception 'giriş yok'; end if;
  if exists (select 1 from public.oba_members where player_id = me) then
    raise exception 'zaten bir obada' using errcode = 'OB001';
  end if;
  select * into o from public.obalar where id = p_oba;
  if not found then raise exception 'oba yok' using errcode = 'OB006'; end if;
  if exists (select 1 from public.oba_requests where oba_id = p_oba and player_id = me
             and kind = 'davet' and status = 'bekliyor') then
    perform public.oba_add_member(p_oba, me);
    return 'katildi';
  end if;
  select coalesce(war_power, 0) into pw from public.profiles where id = me;
  if pw < o.min_power then raise exception 'güç yetmiyor' using errcode = 'OB011'; end if;
  if o.join_mode = 'davet' then raise exception 'yalnız davetle' using errcode = 'OB012'; end if;
  if o.join_mode = 'acik' then
    perform public.oba_add_member(p_oba, me);
    return 'katildi';
  end if;
  if exists (select 1 from public.oba_requests where oba_id = p_oba and player_id = me
             and status = 'bekliyor') then
    return 'bekliyor';
  end if;
  if (select count(*) from public.oba_requests where player_id = me and kind = 'basvuru'
      and status = 'bekliyor') >= 5 then
    raise exception 'başvuru sınırı' using errcode = 'OB009';
  end if;
  insert into public.oba_requests (oba_id, player_id, kind, by_id) values (p_oba, me, 'basvuru', me);
  perform public.oba_touch(p_oba);
  return 'basvurdu';
end $$;

-- Davet (lider/yardımcı).
create or replace function public.oba_invite(p_player uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if public.oba_role(me) not in ('lider', 'yardimci') then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  if not exists (select 1 from public.profiles where id = p_player) then
    raise exception 'oyuncu yok' using errcode = 'OB008';
  end if;
  if exists (select 1 from public.oba_members where player_id = p_player) then
    raise exception 'zaten bir obada' using errcode = 'OB001';
  end if;
  if exists (select 1 from public.player_blocks where blocker = p_player and blocked = me) then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  if exists (select 1 from public.oba_requests where oba_id = oid and player_id = p_player
             and status = 'bekliyor') then
    -- Zaten başvurmuşsa davet kabul sayılır.
    if exists (select 1 from public.oba_requests where oba_id = oid and player_id = p_player
               and kind = 'basvuru' and status = 'bekliyor') then
      perform public.oba_add_member(oid, p_player);
    end if;
    return;
  end if;
  insert into public.oba_requests (oba_id, player_id, kind, by_id) values (oid, p_player, 'davet', me);
  perform public.oba_touch(oid);
  perform public.oba_mail_to(p_player, oid, 'davet', me);
end $$;

-- İsteğe cevap. Başvuruya lider/yardımcı, davete davet edilen cevap verir.
-- Geri çekme: başvuran kendi başvurusunu, lider/yardımcı daveti p_accept
-- false ile iptal eder. Dönüş: true = obaya katıldı.
create or replace function public.oba_answer(p_request bigint, p_accept boolean)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  q public.oba_requests;
  staff boolean;
begin
  select * into q from public.oba_requests where id = p_request for update;
  if not found or q.status <> 'bekliyor' then
    raise exception 'istek yok' using errcode = 'OB010';
  end if;
  staff := public.oba_of(me) = q.oba_id and public.oba_role(me) in ('lider', 'yardimci');
  if q.kind = 'basvuru' then
    if q.player_id = me and not p_accept then
      update public.oba_requests set status = 'iptal', updated_at = now() where id = q.id;
      perform public.oba_touch(q.oba_id);
      return false;
    end if;
    if not staff then raise exception 'yetki yok' using errcode = 'OB003'; end if;
  else
    if staff and not p_accept then
      update public.oba_requests set status = 'iptal', updated_at = now() where id = q.id;
      perform public.oba_touch(q.oba_id);
      return false;
    end if;
    if q.player_id <> me then raise exception 'yetki yok' using errcode = 'OB003'; end if;
  end if;
  if not p_accept then
    update public.oba_requests set status = 'red', by_id = me, updated_at = now() where id = q.id;
    perform public.oba_touch(q.oba_id);
    if q.kind = 'basvuru' then
      perform public.oba_mail_to(q.player_id, q.oba_id, 'basvuru_red', me);
    end if;
    return false;
  end if;
  update public.oba_requests set status = 'kabul', by_id = me, updated_at = now() where id = q.id;
  perform public.oba_add_member(q.oba_id, q.player_id);
  if q.kind = 'basvuru' then
    perform public.oba_mail_to(q.player_id, q.oba_id, 'basvuru_kabul', me);
  end if;
  return true;
end $$;

create or replace function public.oba_leave()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.oba_of(auth.uid()) is null then
    raise exception 'obada değilsin' using errcode = 'OB002';
  end if;
  perform public.oba_remove_member(auth.uid(), 'obadan ayrıldı.');
end $$;

-- Üye atar. Lider herkesi, yardımcı yalnız üyeleri.
create or replace function public.oba_kick(p_player uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
  my_role text := public.oba_role(auth.uid());
  their text;
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  select role into their from public.oba_members where player_id = p_player and oba_id = oid;
  if their is null or p_player = me then raise exception 'geçersiz' using errcode = 'OB008'; end if;
  if not (my_role = 'lider' or (my_role = 'yardimci' and their = 'uye')) then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  perform public.oba_remove_member(p_player, 'obadan çıkarıldı.');
  perform public.oba_mail_to(p_player, oid, 'atildi', me);
end $$;

-- Rol verir (yalnız lider). 'lider' verilirse liderlik devredilir, eski
-- lider yardımcı olur.
create or replace function public.oba_set_role(p_player uuid, p_role text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if public.oba_role(me) <> 'lider' then raise exception 'yetki yok' using errcode = 'OB003'; end if;
  if p_player = me or p_role not in ('lider', 'yardimci', 'uye') then
    raise exception 'geçersiz' using errcode = 'OB008';
  end if;
  if not exists (select 1 from public.oba_members where player_id = p_player and oba_id = oid) then
    raise exception 'geçersiz' using errcode = 'OB008';
  end if;
  perform 1 from public.obalar where id = oid for update;
  if p_role = 'yardimci' and (select count(*) from public.oba_members
      where oba_id = oid and role = 'yardimci' and player_id <> p_player) >= 4 then
    raise exception 'yardımcı sınırı' using errcode = 'OB014';
  end if;
  if p_role = 'lider' then
    update public.oba_members set role = 'yardimci' where player_id = me;
    update public.oba_members set role = 'lider' where player_id = p_player;
    update public.obalar set leader_id = p_player where id = oid;
    perform public.oba_system(oid, public.oba_name_of(p_player) || ' obanın yeni lideri.');
  else
    update public.oba_members set role = p_role where player_id = p_player;
    if p_role = 'yardimci' then
      perform public.oba_system(oid, public.oba_name_of(p_player) || ' yardımcı oldu.');
    end if;
  end if;
  perform public.oba_touch(oid);
end $$;

-- Obayı dağıtır (yalnız lider): açık teklifler geri döner, herkese posta.
create or replace function public.oba_disband()
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
  m record;
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if public.oba_role(me) <> 'lider' then raise exception 'yetki yok' using errcode = 'OB003'; end if;
  perform 1 from public.obalar where id = oid for update;
  for m in select player_id from public.oba_members where oba_id = oid loop
    perform public.oba_refund_offers(m.player_id);
    if m.player_id <> me then
      perform public.oba_mail_to(m.player_id, oid, 'dagildi', me);
    end if;
  end loop;
  delete from public.obalar where id = oid;
end $$;

-- Oba postası (lider/yardımcı): tüm üyelerin posta kutusuna; günde 5.
create or replace function public.oba_send_mail(p_title text, p_body text)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
  n integer;
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if public.oba_role(me) not in ('lider', 'yardimci') then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  if char_length(btrim(coalesce(p_body, ''))) not between 1 and 1000
     or char_length(btrim(coalesce(p_title, ''))) > 60 then
    raise exception 'geçersiz' using errcode = 'OB008';
  end if;
  if (select count(distinct created_at) from public.mail where sender_id = me and kind = 'oba'
      and data ->> 'event' = 'posta' and created_at > now() - interval '24 hours') >= 5 then
    raise exception 'posta sınırı' using errcode = 'OB014';
  end if;
  insert into public.mail (player_id, kind, sender_id, data)
  select m.player_id, 'oba', me, jsonb_build_object(
    'oba_id', oid, 'oba_name', o.name, 'event', 'posta',
    'title', btrim(coalesce(p_title, '')), 'body', btrim(p_body),
    'sender_name', public.oba_name_of(me))
  from public.oba_members m join public.obalar o on o.id = m.oba_id
  where m.oba_id = oid;
  get diagnostics n = row_count;
  return n;
end $$;

-- ------------------------------------------------------------------ takas

create or replace function public.oba_offer_create(
  p_give_kind text, p_give_id text, p_give_qty bigint,
  p_want_kind text, p_want_id text, p_want_qty bigint)
returns bigint language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  oid bigint := public.oba_of(auth.uid());
  fid bigint;
  gid text := case when p_give_kind = 'akce' then '' else coalesce(p_give_id, '') end;
  wid text := case when p_want_kind = 'akce' then '' else coalesce(p_want_id, '') end;
begin
  if oid is null then raise exception 'obada değilsin' using errcode = 'OB002'; end if;
  if not public.inv_valid(p_give_kind, gid) or not public.inv_valid(p_want_kind, wid)
     or (p_give_kind = p_want_kind and gid = wid)
     or p_give_qty not between 1 and 1000000 or p_want_qty not between 1 and 1000000 then
    raise exception 'geçersiz' using errcode = 'OB008';
  end if;
  if (select count(*) from public.oba_offers where seller_id = me and status = 'acik') >= 5 then
    raise exception 'teklif sınırı' using errcode = 'OB009';
  end if;
  perform public.inv_add(me, p_give_kind, gid, -p_give_qty);
  insert into public.oba_offers (oba_id, seller_id, give_kind, give_id, give_qty, want_kind, want_id, want_qty)
  values (oid, me, p_give_kind, gid, p_give_qty, p_want_kind, wid, p_want_qty)
  returning id into fid;
  return fid;
end $$;

-- İptal: satıcı ya da lider/yardımcı. Mal satıcıya döner.
create or replace function public.oba_offer_cancel(p_offer bigint)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f public.oba_offers;
begin
  select * into f from public.oba_offers where id = p_offer for update;
  if not found or f.status <> 'acik' then raise exception 'teklif yok' using errcode = 'OB010'; end if;
  if f.seller_id <> me and not (public.oba_of(me) = f.oba_id
      and public.oba_role(me) in ('lider', 'yardimci')) then
    raise exception 'yetki yok' using errcode = 'OB003';
  end if;
  perform public.inv_add(f.seller_id, f.give_kind, f.give_id, f.give_qty);
  update public.oba_offers set status = 'iptal', closed_at = now() where id = f.id;
end $$;

-- Satın alma: karşılık alıcıdan satıcıya, mal alıcıya; tek işlemde.
create or replace function public.oba_offer_buy(p_offer bigint)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f public.oba_offers;
begin
  select * into f from public.oba_offers where id = p_offer for update;
  if not found or f.status <> 'acik' then raise exception 'teklif yok' using errcode = 'OB010'; end if;
  if public.oba_of(me) is distinct from f.oba_id then
    raise exception 'obada değilsin' using errcode = 'OB002';
  end if;
  if f.seller_id = me then raise exception 'geçersiz' using errcode = 'OB008'; end if;
  perform public.inv_add(me, f.want_kind, f.want_id, -f.want_qty);
  perform public.inv_add(f.seller_id, f.want_kind, f.want_id, f.want_qty);
  perform public.inv_add(me, f.give_kind, f.give_id, f.give_qty);
  update public.oba_offers set status = 'satildi', buyer_id = me, closed_at = now() where id = f.id;
  perform public.oba_mail_to(f.seller_id, f.oba_id, 'satis', me, jsonb_build_object(
    'buyer_name', public.oba_name_of(me),
    'give_kind', f.give_kind, 'give_id', f.give_id, 'give_qty', f.give_qty,
    'want_kind', f.want_kind, 'want_id', f.want_id, 'want_qty', f.want_qty));
end $$;

-- ------------------------------------------------------------------ RLS

alter table public.obalar enable row level security;
alter table public.oba_members enable row level security;
alter table public.oba_requests enable row level security;
alter table public.oba_messages enable row level security;
alter table public.oba_offers enable row level security;

create policy "obalar_read" on public.obalar for select to authenticated using (true);
create policy "oba_members_read" on public.oba_members for select to authenticated using (true);
create policy "oba_requests_read" on public.oba_requests for select to authenticated
  using (player_id = (select auth.uid())
         or (oba_id = (select public.oba_of(auth.uid()))
             and (select public.oba_role(auth.uid())) in ('lider', 'yardimci')));
create policy "oba_messages_read" on public.oba_messages for select to authenticated
  using (oba_id = (select public.oba_of(auth.uid())));
create policy "oba_messages_write" on public.oba_messages for insert to authenticated
  with check (player_id = (select auth.uid()) and kind = 'mesaj'
              and oba_id = (select public.oba_of(auth.uid())));
create policy "oba_offers_read" on public.oba_offers for select to authenticated
  using (seller_id = (select auth.uid()) or buyer_id = (select auth.uid())
         or oba_id = (select public.oba_of(auth.uid())));

-- Sohbet mesajı: ad ve zaman sunucuda, saniyede bir mesaj.
create or replace function public.oba_message_stamp()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if current_user in ('authenticated', 'anon') then
    if exists (select 1 from public.oba_messages where player_id = new.player_id
               and created_at > now() - interval '1 second') then
      raise exception 'çok hızlı' using errcode = 'OB013';
    end if;
    new.sender_name := public.oba_name_of(new.player_id);
    new.created_at := now();
    new.body := btrim(new.body);
  end if;
  return new;
end $$;
revoke execute on function public.oba_message_stamp() from public, anon, authenticated;
create trigger oba_messages_stamp before insert on public.oba_messages
  for each row execute function public.oba_message_stamp();

alter table public.oba_members replica identity full;
alter publication supabase_realtime add table public.obalar;
alter publication supabase_realtime add table public.oba_members;
alter publication supabase_realtime add table public.oba_requests;
alter publication supabase_realtime add table public.oba_messages;
alter publication supabase_realtime add table public.oba_offers;

revoke execute on function public.oba_create(text, text, text, text, bigint) from public, anon;
revoke execute on function public.oba_update(text, text, text, bigint) from public, anon;
revoke execute on function public.oba_join(bigint) from public, anon;
revoke execute on function public.oba_invite(uuid) from public, anon;
revoke execute on function public.oba_answer(bigint, boolean) from public, anon;
revoke execute on function public.oba_leave() from public, anon;
revoke execute on function public.oba_kick(uuid) from public, anon;
revoke execute on function public.oba_set_role(uuid, text) from public, anon;
revoke execute on function public.oba_disband() from public, anon;
revoke execute on function public.oba_send_mail(text, text) from public, anon;
revoke execute on function public.oba_offer_create(text, text, bigint, text, text, bigint) from public, anon;
revoke execute on function public.oba_offer_cancel(bigint) from public, anon;
revoke execute on function public.oba_offer_buy(bigint) from public, anon;
