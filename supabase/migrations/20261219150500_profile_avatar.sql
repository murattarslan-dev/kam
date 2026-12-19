-- Profil resmi (Murat 19 Ara): şimdilik sahip olunan kahramanların kademe
-- portrelerinden biri, "kahramanId_kademe" (ör. bozkurt_2). Boşsa varsayılan
-- avatar. Oyuncu kendi satırına yazar (profiles_update_own), herkes okur.
-- Sahiplik istemcide denetlenir; ilerleme sunucuya taşınınca sunucuya alınmalı.
alter table public.profiles
  add column avatar text check (avatar ~ '^[A-Za-z]{2,24}_[1-3]$');
