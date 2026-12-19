-- Oyun içi sohbet (Murat 19 Ara): tüm oyuncuların ortak "genel" kanalı.
-- Mesajlar tabloda kalır (yeni açan son mesajları görür), yenileri
-- Supabase Realtime ile bağlı oyunculara anında gider.
--
-- Gönderen adı ve zaman sunucuda yazılır (istemci başkası adına yazamaz);
-- mesaj 1-200 karakter, oyuncu başına 2 saniyede en çok bir mesaj.
-- Mesajlar düzenlenemez, silinemez (moderasyon sonra).

create table public.chat_messages (
  id bigint generated always as identity primary key,
  channel text not null default 'genel' check (channel in ('genel')),
  player_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  sender_name text not null default '',
  body text not null check (char_length(btrim(body)) between 1 and 200),
  created_at timestamptz not null default now()
);
create index chat_messages_channel_idx on public.chat_messages (channel, id desc);
create index chat_messages_player_idx on public.chat_messages (player_id, created_at desc);

create or replace function public.prepare_chat_message()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.player_id is distinct from auth.uid() then
    raise exception 'sohbet: yalnız kendi adına yazılır' using errcode = '42501';
  end if;
  if exists (
    select 1 from public.chat_messages
    where player_id = new.player_id and created_at > now() - interval '2 seconds'
  ) then
    raise exception 'sohbet: çok hızlı' using errcode = 'P0429';
  end if;
  new.body := btrim(new.body);
  new.created_at := now();
  select display_name into new.sender_name from public.profiles where id = new.player_id;
  return new;
end $$;
revoke execute on function public.prepare_chat_message() from public, anon, authenticated;

create trigger chat_messages_prepare
  before insert on public.chat_messages
  for each row execute function public.prepare_chat_message();

alter table public.chat_messages enable row level security;
create policy "chat_read" on public.chat_messages for select to authenticated using (true);
create policy "chat_insert_own" on public.chat_messages for insert to authenticated
  with check (player_id = auth.uid());

alter publication supabase_realtime add table public.chat_messages;
