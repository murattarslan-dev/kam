-- Ortak boss etkinliği (Erlik'in Kapısı): oyuncunun toplam hasar puanı.
-- Yalnız game işlevi okur ve yazar (istemciye politika yok); istemci
-- sıralamayı ve kapının durumunu event_board eylemiyle alır.
create table if not exists public.event_entries (
  event_id text not null,
  player_id uuid not null references public.profiles(id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  -- Kapının o an açılan payı (binde); en büyüğü geçerlidir, yeni katılan
  -- oyuncu hedefi büyütünce kapı geri kapanmasın.
  gate smallint not null default 0,
  prized boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (event_id, player_id)
);
create index if not exists event_entries_points_idx
  on public.event_entries (event_id, points desc, updated_at);
alter table public.event_entries enable row level security;
