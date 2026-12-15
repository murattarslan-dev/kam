-- Kam ilk şema (15 Ara 2026). Supabase projesine uygulandı: ref rcnhqwqjmnmclwyetlaf.

-- Oyuncu profili: hesap açılınca otomatik oluşur
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 24),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, 'Kam' || lpad((floor(random() * 10000))::int::text, 4, '0'));
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Sahip olunan kahramanlar (statik veri telefonda; burada yalnız oyuncuya özel durum)
create table public.player_heroes (
  player_id uuid not null references public.profiles(id) on delete cascade,
  hero_code text not null,
  tier smallint not null default 1 check (tier between 1 and 3),
  hp integer not null check (hp >= 0),
  hp_at timestamptz not null default now(),
  acquired_at timestamptz not null default now(),
  primary key (player_id, hero_code)
);

-- Can her yazıldığında an sunucu saatinden alınır (telefon saatine güvenilmez)
create or replace function public.set_hp_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.hp is distinct from old.hp then
    new.hp_at := now();
  else
    new.hp_at := old.hp_at;
  end if;
  return new;
end $$;

create trigger player_heroes_hp_at
  before insert or update on public.player_heroes
  for each row execute function public.set_hp_at();

-- Açılan mucizeler ve kalan şarj turu (savaşlar arası taşınır)
create table public.player_miracles (
  player_id uuid not null references public.profiles(id) on delete cascade,
  miracle_code text not null,
  charge_left smallint not null default 0 check (charge_left >= 0),
  unlocked_at timestamptz not null default now(),
  primary key (player_id, miracle_code)
);

-- Hikaye ilerlemesi
create table public.story_progress (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  position text not null default 'onsoz',
  flags jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- Savaşlar
create table public.battles (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('hikaye', 'pvp', 'dostluk', 'turnuva')),
  player_a uuid not null references public.profiles(id) on delete cascade,
  player_b uuid references public.profiles(id) on delete set null,
  seed bigint not null,
  setup jsonb not null,
  status text not null default 'suruyor' check (status in ('suruyor', 'bitti', 'iptal')),
  winner uuid references public.profiles(id) on delete set null,
  result jsonb,
  created_at timestamptz not null default now(),
  ended_at timestamptz
);
create index battles_player_a_idx on public.battles (player_a, created_at desc);
create index battles_player_b_idx on public.battles (player_b, created_at desc);
create index battles_live_idx on public.battles (status) where status = 'suruyor';

-- Savaş günlüğü: hamle no anahtarın parçası, aynı numara iki kez yazılamaz
create table public.battle_moves (
  battle_id uuid not null references public.battles(id) on delete cascade,
  move_no integer not null check (move_no >= 1),
  player_id uuid not null references public.profiles(id) on delete cascade,
  move jsonb not null,
  result jsonb,
  created_at timestamptz not null default now(),
  primary key (battle_id, move_no)
);

-- Satın alımlar: yalnız sunucu (service role) yazar
create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.profiles(id) on delete cascade,
  store text not null check (store in ('google', 'apple')),
  product_id text not null,
  receipt_id text not null unique,
  created_at timestamptz not null default now()
);
create index purchases_player_idx on public.purchases (player_id);

-- Erişim kuralları
alter table public.profiles enable row level security;
alter table public.player_heroes enable row level security;
alter table public.player_miracles enable row level security;
alter table public.story_progress enable row level security;
alter table public.battles enable row level security;
alter table public.battle_moves enable row level security;
alter table public.purchases enable row level security;

create policy "profiles_read" on public.profiles for select to authenticated using (true);
create policy "profiles_update_own" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "heroes_read" on public.player_heroes for select to authenticated using (true);
create policy "heroes_insert_own" on public.player_heroes for insert to authenticated
  with check (player_id = (select auth.uid()));
create policy "heroes_update_own" on public.player_heroes for update to authenticated
  using (player_id = (select auth.uid())) with check (player_id = (select auth.uid()));

create policy "miracles_own" on public.player_miracles for all to authenticated
  using (player_id = (select auth.uid())) with check (player_id = (select auth.uid()));
create policy "story_own" on public.story_progress for all to authenticated
  using (player_id = (select auth.uid())) with check (player_id = (select auth.uid()));

create policy "battles_read" on public.battles for select to authenticated using (true);
create policy "battles_insert" on public.battles for insert to authenticated
  with check (player_a = (select auth.uid()));
create policy "battles_update_participants" on public.battles for update to authenticated
  using ((select auth.uid()) in (player_a, player_b))
  with check ((select auth.uid()) in (player_a, player_b));

create policy "moves_read" on public.battle_moves for select to authenticated using (true);
create policy "moves_insert" on public.battle_moves for insert to authenticated
  with check (
    player_id = (select auth.uid())
    and exists (
      select 1 from public.battles b
      where b.id = battle_id and b.status = 'suruyor'
        and (select auth.uid()) in (b.player_a, b.player_b)
    )
  );

create policy "purchases_read_own" on public.purchases for select to authenticated
  using (player_id = (select auth.uid()));
