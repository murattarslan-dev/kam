-- Kristal satışı izni (Murat 1 Ocak 2027). TestFlight'ta Apple para almaz;
-- betada satış ekranı yalnız buradaki oyunculara açılır (Android ve iPhone).
-- Yalnız game işlevi okur (iap.ts).
--
-- Açmak için:
--   insert into public.iap_access (player_id, note) values ('<oyuncu>', '<kim>');
-- Kapatmak için satır silinir. Oyuncu oyunu yeniden açınca görür.
create table if not exists public.iap_access (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  note text not null default '',
  created_at timestamptz not null default now()
);
alter table public.iap_access enable row level security;
revoke all on public.iap_access from anon, authenticated;
