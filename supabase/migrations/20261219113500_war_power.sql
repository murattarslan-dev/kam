-- Genel güç sıralaması (Murat 19 Ara): savaş gücü telefonda hesaplanır,
-- oyuncu kendi değerini yazar (profiles_update_own), herkes okur.
alter table public.profiles
  add column war_power bigint not null default 0 check (war_power >= 0);

create index profiles_war_power_idx
  on public.profiles (war_power desc, created_at);
