-- Kristal satın almaları (22 Ara). Google Play'in satın alma anahtarı
-- (token) birincil anahtardır: aynı satın alma ikinci kez kristal vermez.
-- Yalnız game işlevi yazar; istemci okuyamaz. Hesap silinince kayıt
-- oyuncudan kopar ama kalır (aynı anahtar yeniden kullanılamasın).
create table if not exists public.purchases (
  token text primary key,
  player_id uuid references public.profiles(id) on delete set null,
  product text not null,
  quantity int not null default 1,
  crystals int not null,
  order_id text not null default '',
  purchased_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists purchases_player on public.purchases (player_id);
alter table public.purchases enable row level security;
revoke all on public.purchases from anon, authenticated;
