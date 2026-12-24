-- Telefon bildirimleri (Murat 24 Ara). Yalnız game işlevi okur ve yazar:
-- RLS açık, istemciye kural yok.

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- Oyuncunun telefonları.
create table public.push_tokens (
  token text primary key,
  player_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in ('android', 'ios')),
  lang text not null default 'tr',
  updated_at timestamptz not null default now()
);
create index push_tokens_player_idx on public.push_tokens (player_id);

-- Zamanı gelince gidecek bildirimler (turnuva maçı).
create table public.push_queue (
  player_id uuid not null references public.profiles(id) on delete cascade,
  key text not null,
  due_at timestamptz not null,
  data jsonb not null,
  primary key (player_id, key)
);
create index push_queue_due_idx on public.push_queue (due_at);

-- Sıklık sınırı: aynı konuda son bildirim.
create table public.push_log (
  player_id uuid not null references public.profiles(id) on delete cascade,
  key text not null,
  ref bigint not null default 0,
  at timestamptz not null default now(),
  primary key (player_id, key)
);

-- Zamanlayıcının game işlevine kendini tanıttığı anahtar.
create table public.app_secrets (name text primary key, value text not null);
insert into public.app_secrets values
  ('cron', gen_random_uuid()::text || gen_random_uuid()::text);

alter table public.push_tokens enable row level security;
alter table public.push_queue enable row level security;
alter table public.push_log enable row level security;
alter table public.app_secrets enable row level security;
revoke all on public.push_tokens, public.push_queue, public.push_log,
  public.app_secrets from anon, authenticated;

-- Dakikada bir bakar; yalnız iş varsa game işlevini çağırır: zamanı gelen
-- bildirim ya da (5 dakikada bir) finali süren turnuva.
select cron.schedule('kam-push', '* * * * *', $$
  select net.http_post(
    url := 'https://rcnhqwqjmnmclwyetlaf.supabase.co/functions/v1/game',
    headers := jsonb_build_object('Content-Type', 'application/json',
      'x-kam-cron', (select value from public.app_secrets where name = 'cron')),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000)
  where exists (select 1 from public.push_queue where due_at <= now())
    or (extract(minute from now())::int % 5 = 1 and exists (
      select 1 from public.events
      where kind = 'turnuva' and not (config ? 'prizes_sent')
        and coalesce((config->>'league_ends')::timestamptz, ends_at) <= now()
        and ends_at > now() - interval '1 day'))
$$);
select cron.schedule('kam-push-temizlik', '17 3 * * *',
  $$ delete from cron.job_run_details where end_time < now() - interval '2 days' $$);
