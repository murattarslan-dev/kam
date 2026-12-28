-- Uygulama etkileşimi kayıtları (Murat 28 Ara). Yalnız game işlevi yazar
-- (play_log.ts, shared.ts logEconomy); istemci okuyamaz. Hesap silinince
-- kayıtlar da silinir.

-- Bir oturum: uygulamanın açılıp 30 dakikadan uzun kapanana kadarki kullanımı.
create table if not exists public.play_sessions (
  id uuid primary key,
  player_id uuid not null references public.profiles(id) on delete cascade,
  started_at timestamptz not null default now(),
  last_at timestamptz not null default now(),
  -- Uygulamanın ekranda olduğu süre (saniye).
  active_s integer not null default 0,
  version text not null default '',
  platform text not null default '',
  -- Gezilen ekranlar sırayla, "ekran:saniye"; "!" uygulamadan o ekranda çıkıldı.
  path text not null default '',
  path_n integer not null default 0
);
create index if not exists play_sessions_player
  on public.play_sessions (player_id, started_at);

-- Bir bölümün bir kez oynanışı.
create table if not exists public.chapter_plays (
  id uuid primary key,
  player_id uuid not null references public.profiles(id) on delete cascade,
  session_id uuid not null,
  chapter text not null,
  replay boolean not null default false,
  started_at timestamptz not null default now(),
  last_at timestamptz not null default now(),
  read_s integer not null default 0,
  battle_s integer not null default 0,
  -- "Geç"e basılan sahneler, gelinen son sahne/satır ve öğretici adımı.
  skipped smallint[] not null default '{}',
  scene smallint not null default 0,
  line smallint not null default 0,
  tutorial smallint,
  -- acik: sürüyor ya da uygulama kapandı.
  outcome text not null check (outcome in ('acik', 'bitti', 'cikti'))
);
create index if not exists chapter_plays_player
  on public.chapter_plays (player_id, started_at);

-- Günlük kazanç ve harcama; source: hangi eylem (shelf_buy, chapter_done...).
create table if not exists public.daily_economy (
  player_id uuid not null references public.profiles(id) on delete cascade,
  day date not null,
  source text not null,
  times integer not null default 0,
  akce_in bigint not null default 0,
  akce_out bigint not null default 0,
  crystals_in bigint not null default 0,
  crystals_out bigint not null default 0,
  ore_in bigint not null default 0,
  ore_out bigint not null default 0,
  shards_in bigint not null default 0,
  shards_out bigint not null default 0,
  primary key (player_id, day, source)
);

alter table public.play_sessions enable row level security;
alter table public.chapter_plays enable row level security;
alter table public.daily_economy enable row level security;
revoke all on public.play_sessions, public.chapter_plays, public.daily_economy
  from anon, authenticated;

-- Ekran ziyaretleri tek tek: en çok kalınan, girer girmez çıkılan (3 sn'den
-- az) ve ardından gidilen ekran bununla sorgulanır.
create or replace view public.screen_visits with (security_invoker = true) as
select s.id as session_id, s.player_id, s.started_at, s.version, s.platform,
       v.n,
       split_part(v.step, ':', 1) as screen,
       rtrim(split_part(v.step, ':', 2), '!')::int as seconds,
       v.step like '%!' as left_app,
       lead(split_part(v.step, ':', 1)) over (partition by s.id order by v.n) as next_screen
from public.play_sessions s
cross join lateral string_to_table(s.path, ',') with ordinality as v(step, n)
where s.path <> '';
revoke all on public.screen_visits from anon, authenticated;
