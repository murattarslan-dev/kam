-- Sıralama ekranı anlık güncellensin (Murat 19 Ara): profillerdeki
-- değişiklikler Supabase Realtime ile bağlı oyunculara yayınlanır.
alter publication supabase_realtime add table public.profiles;
