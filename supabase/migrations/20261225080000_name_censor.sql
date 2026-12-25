-- Murat 25 Ara: adlara da sansür; denetim oyundan değil, buradan yapılır.
--
-- Oyundaki denetçi hesabı ve şikâyet bildirimi kalktı. Açık şikâyetler:
--   player_reports (handled_at boş olanlar)
-- Susturma: chat_mutes'e satır (until), kaldırma: satırı silmek.

drop trigger player_reports_notify on public.player_reports;
drop function public.report_notify();
drop table public.moderators;

-- Oyuncu ve boy adındaki küfür: baş harf kalır, gerisi yıldız. Sohbetten
-- farkı, adlarda kelimeler bitişik yazılır: rakam, alt çizgi ve büyük harfle
-- ayrılan parçalara da tek tek bakılır ("Amk31", "xX_Amk_Xx").
create or replace function public.censor_name(p_name text)
returns text language sql stable security definer set search_path = '' as $$
  select coalesce(string_agg(public.censor_text(m[1]), '' order by i), p_name)
  from regexp_matches(public.censor_text(p_name),
    '([A-ZÇĞİÖŞÜ]?[a-zçğıöşü]+|[A-ZÇĞİÖŞÜ]+|[^A-ZÇĞİÖŞÜa-zçğıöşü]+)', 'g')
    with ordinality as t(m, i)
$$;
revoke execute on function public.censor_name(text) from public, anon, authenticated;

-- Oyuncu adını istemci doğrudan yazar. Boy adı game işlevinde (social.ts).
create or replace function public.profile_name_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.display_name := public.censor_name(new.display_name);
  return new;
end $$;
revoke execute on function public.profile_name_guard() from public, anon, authenticated;
create trigger profiles_name_guard
  before insert or update of display_name on public.profiles
  for each row execute function public.profile_name_guard();
