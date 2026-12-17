# Ses efektleri üretimi

`assets/audio/sfx/` altındaki sesler Freesound'daki **CC0 (kamu malı)** kayıtlardan kesilip karıştırıldı; ticari kullanım serbest, atıf gerekmez. Kaynak listesi: `kaynaklar.json`.

- `fs_search.py "sorgu" [maks_sn]`: Freesound'da yalnız CC0 sesleri arar (indirme sayısına göre).
- `build.py HAM_KLASOR CIKTI_KLASOR`: ham kayıtları (`<id>.wav`, 44.1 kHz mono) keser, katmanlar, aynı algılanan yüksekliğe getirir ve OGG + MP3 yazar. Oyun MP3'leri kullanır (iOS OGG çalmaz).

Seçimler (Murat, 17 Ara): savunma sesi yok; uluma = tek kurt (`bozkurt_uluma_a` → `bozkurt_uluma.mp3`); kılıç sesi şimdilik oyunda yok.
