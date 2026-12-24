-- Arkadaş daveti (Murat 24 Ara). Yalnız game işlevi okur ve yazar:
-- RLS açık, istemciye kural yok.

create table public.invite_codes (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  code text not null unique
);

create table public.invites (
  invitee uuid primary key references public.profiles(id) on delete cascade,
  inviter uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  check (invitee <> inviter)
);
create index invites_inviter_idx on public.invites (inviter);

alter table public.invite_codes enable row level security;
alter table public.invites enable row level security;
