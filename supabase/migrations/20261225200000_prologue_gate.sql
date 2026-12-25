-- Önsöz'ü bitirmeyen oyuncu sohbette, boylarda ve sıralamada yer almaz
-- (Murat 25 Ara). Değeri yalnız game işlevi yazar (savaş gücü gibi);
-- istemci okur. Boy kuralları game/social.ts'te, sıralama game/ranking.ts'te.

alter table public.profiles add column if not exists prologue_done boolean not null default false;

update public.profiles p set prologue_done = true
from public.player_state s
where s.player_id = p.id and coalesce((s.data->'story'->>'done')::int, 0) >= 4;

-- Genel, boy ve özel sohbete yalnız Önsöz'ü bitiren yazar.
alter policy "chat_insert_own" on public.chat_messages
  with check (
    player_id = (select auth.uid())
    and (select p.prologue_done from public.profiles p where p.id = (select auth.uid()))
  );
alter policy "dm_insert_own" on public.private_messages
  with check (
    sender = (select auth.uid())
    and (select p.prologue_done from public.profiles p where p.id = (select auth.uid()))
  );
alter policy "oba_messages_write" on public.oba_messages
  with check (
    player_id = (select auth.uid())
    and kind = 'mesaj'
    and oba_id = (select public.oba_of(auth.uid()))
    and (select p.prologue_done from public.profiles p where p.id = (select auth.uid()))
  );
