-- Takılan avatar çerçevesi ve unvan (Murat 29 Ara). Herkes okur; yalnız
-- sunucu yazar (authenticated'ın bu sütunlara güncelleme izni yok).
alter table public.profiles
  add column if not exists frame text,
  add column if not exists title text;
