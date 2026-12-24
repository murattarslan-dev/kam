-- Hediye kodları (Murat 24 Ara). Yalnız game işlevi okur ve yazar.
--
-- Yeni kod:
--   insert into public.gift_codes (code, prize)
--   values ('TEPEGOZ111', '{"heroes": {"tepegoz": 10}}');
--
-- code: büyük harf ve rakam, Türkçe harfsiz (oyuncu "tepegöz 111" yazsa da
-- bulunur). prize alanları: crystals, akce, shards (seçmeli parça), heroes
-- (kahraman → parça), sticker. ends_at ve max_uses boşsa sınır yoktur.
create table if not exists public.gift_codes (
  code text primary key check (code ~ '^[A-Z0-9]{4,30}$'),
  prize jsonb not null check (jsonb_typeof(prize) = 'object'),
  note text not null default '',
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  max_uses integer check (max_uses > 0),
  uses integer not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.gift_code_uses (
  code text not null references public.gift_codes(code) on update cascade on delete cascade,
  player_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (code, player_id)
);
create index if not exists gift_code_uses_player
  on public.gift_code_uses (player_id);
alter table public.gift_codes enable row level security;
alter table public.gift_code_uses enable row level security;
revoke all on public.gift_codes, public.gift_code_uses from anon, authenticated;
