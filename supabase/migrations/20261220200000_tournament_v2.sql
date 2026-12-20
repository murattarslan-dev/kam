-- Turnuva şablonu (Murat 20 Ara 13:19-14:22): her turnuvanın kuralları
-- events.config'te; ligde her biletle 5 rakip sunulur, oyuncu seçer,
-- puan rakibin gücüne göre; liste akçeyle yenilenir; reklamla ek bilet.
-- Yalnız sütunlar (kurallar game işlevinde).

alter table public.events
  add column if not exists organizer uuid references auth.users(id) on delete set null;
comment on column public.events.organizer is
  'Turnuvayı açan oyuncu (null: oyunun turnuvası). Oyuncu turnuvası henüz yok, altyapı.';

alter table public.tournament_entries
  add column if not exists team_ids jsonb,
  add column if not exists offers jsonb,
  add column if not exists refreshes int not null default 0,
  add column if not exists ad_tickets int not null default 0,
  add column if not exists fee_paid boolean not null default false;

alter table public.tournament_matches
  add column if not exists tier text;

-- Yeni Yıl Turnuvası'na şablon kuralları (varsayılanlarla aynı).
update public.events
set config = config || jsonb_build_object(
  'name', jsonb_build_object('tr', 'Yeni Yıl Turnuvası', 'en', 'New Year Tournament'),
  'banner', 'event_new_year',
  'tickets', 5,
  'ad_tickets', 1,
  'health', 'full',
  'entry', '{}'::jsonb,
  'teams', '[]'::jsonb,
  'elements', '[]'::jsonb,
  'points', jsonb_build_object(
    'strong', jsonb_build_array(50, 5),
    'above', jsonb_build_array(40, 8),
    'even', jsonb_build_array(30, 10),
    'weak', jsonb_build_array(15, 15)),
  'refresh_base', 100,
  'refresh_max', 1000,
  'notify_before_min', 60)
where id = 'yeni_yil_2027';
