-- Sohbet çıkartmaları (Murat 20-21 Ara). Çıkartma, mesaj gövdesinde
-- `:stk:<set>_<sıra>:` olarak gider (genel, boy ve özel sohbet). Gönderen
-- seti sahiplenmiyorsa mesaj reddedilir (ST001). Varsayılan setler herkese
-- açık; ötekiler player_state.data->'stickers' listesinde (kristalle alınır
-- ya da etkinlikte kazanılır; yazan yalnız `game` Edge Function'ı).
-- Katalog: packages/kam_core/lib/src/stickers.dart.

create or replace function public.sticker_allowed(p_player uuid, p_body text)
returns boolean language plpgsql stable security definer set search_path = '' as $$
declare
  m text[];
begin
  m := regexp_match(btrim(p_body), '^:stk:([a-z]+)_([0-9]+):$');
  if m is null then return true; end if;  -- çıkartma değil
  if m[1] = 'insan' then return true; end if;  -- varsayılan set
  return exists (
    select 1 from public.player_state
    where player_id = p_player and coalesce(data -> 'stickers', '[]'::jsonb) ? m[1]
  );
end $$;
revoke execute on function public.sticker_allowed(uuid, text) from public, anon, authenticated;

-- TG_ARGV[0]: gönderen sütunu.
create or replace function public.sticker_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  sender uuid;
begin
  -- security definer içinde current_user tanımlayıcıdır; oyuncu isteği
  -- auth.uid() ile anlaşılır (sunucu/sistem yazımında boş).
  if auth.uid() is null then return new; end if;
  sender := (to_jsonb(new) ->> tg_argv[0])::uuid;
  if not public.sticker_allowed(sender, new.body) then
    raise exception 'çıkartma kilitli' using errcode = 'ST001';
  end if;
  return new;
end $$;
revoke execute on function public.sticker_guard() from public, anon, authenticated;

create trigger chat_messages_sticker before insert on public.chat_messages
  for each row execute function public.sticker_guard('player_id');
create trigger private_messages_sticker before insert on public.private_messages
  for each row execute function public.sticker_guard('sender');
create trigger oba_messages_sticker before insert on public.oba_messages
  for each row execute function public.sticker_guard('player_id');

-- Düzeltme: oba_message_stamp security definer içinde current_user'a
-- bakıyordu (orada hep tanımlayıcı, postgres); boy sohbetinde ad yazılmıyor,
-- hız sınırı çalışmıyordu. Oyuncu isteği auth.uid() ile anlaşılır.
create or replace function public.oba_message_stamp()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is not null then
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
