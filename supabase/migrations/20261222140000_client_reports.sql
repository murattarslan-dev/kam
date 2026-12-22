-- Beta takibi (22 Ara): uygulamanın yakaladığı hatalar ve oyuncunun
-- yazdığı geri bildirimler. Yalnız game işlevi yazar; istemci okuyamaz.
create table if not exists public.client_reports (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('hata', 'geri_bildirim')),
  message text not null,
  detail text not null default '',
  version text not null default '',
  platform text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists client_reports_player
  on public.client_reports (player_id, created_at desc);
alter table public.client_reports enable row level security;
revoke all on public.client_reports from anon, authenticated;
