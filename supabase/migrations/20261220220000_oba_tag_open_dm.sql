-- 1) Oba kısa adı (Murat 20 Ara): genel sohbette oyuncu adının yanında
--    görünür. 2-4 harf/rakam, büyük harf, obalar arasında tek. Kurarken
--    zorunlu (game işlevi denetler); eski obalara adlarının ilk üç
--    harfi verilir, çakışan kalırsa boş kalır, lider ayarlardan seçer.
alter table public.obalar add column if not exists tag text
  check (tag ~ '^[A-ZÇĞİÖŞÜ0-9]{2,4}$');
create unique index if not exists obalar_tag_idx on public.obalar (tag);

update public.obalar o set tag = t.tag
from (
  select id, tag, row_number() over (partition by tag order by id) as n
  from (
    select id, upper(left(regexp_replace(name, '[^[:alnum:]]', '', 'g'), 3)) as tag
    from public.obalar where tag is null
  ) x
) t
where o.id = t.id and t.n = 1
  and t.tag ~ '^[A-ZÇĞİÖŞÜ0-9]{2,4}$'
  and not exists (select 1 from public.obalar y where y.tag = t.tag);

-- 2) Özel mesaj artık arkadaş olmadan da yazılır (Murat 20 Ara). Engel
--    varsa yine yazılamaz (FR006), hız sınırı aynı.
create or replace function public.prepare_private_message()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.sender is distinct from auth.uid() then
    raise exception 'özel: yalnız kendi adına' using errcode = '42501';
  end if;
  if public.is_blocked_pair(new.sender, new.recipient) then
    raise exception 'özel: engelli' using errcode = 'FR006';
  end if;
  if exists (
    select 1 from public.private_messages
    where sender = new.sender and created_at > now() - interval '1 second'
  ) then
    raise exception 'özel: çok hızlı' using errcode = 'P0429';
  end if;
  new.body := btrim(new.body);
  new.created_at := now();
  new.read_at := null;
  return new;
end $$;
revoke execute on function public.prepare_private_message() from public, anon, authenticated;
