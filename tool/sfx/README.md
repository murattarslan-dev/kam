# Ses efektleri üretimi

`assets/audio/sfx/` altındaki sesler Freesound'daki **CC0 (kamu malı)** kayıtlardan kesilip karıştırıldı; ticari kullanım serbest, atıf gerekmez. Kaynak listesi: `kaynaklar.json`.

- `fs_search.py "sorgu" [maks_sn]`: Freesound'da yalnız CC0 sesleri arar (indirme sayısına göre).
- `build.py HAM_KLASOR CIKTI_KLASOR`: ham kayıtları (`<id>.wav`, 44.1 kHz mono) keser, katmanlar, aynı algılanan yüksekliğe getirir ve OGG + MP3 yazar. Oyun MP3'leri kullanır (iOS OGG çalmaz).

Seçimler (Murat, 17 Ara): savunma sesi yok; uluma = tek kurt (`bozkurt_uluma_a` → `bozkurt_uluma.mp3`); kılıç sesi şimdilik oyunda yok.

`s1.py HAM_KLASOR SFX_CIKTI AMBIENCE_CIKTI`: Birinci Sezon efektleri (akçe, zincir, su damlası, deprem, taş kapı, kanat, dev böğürmesi, ejderha, civciv, kam davulu) ve Tamag ortam döngüsü; eldeki CC0 kayıtlar + kodla sentez (20 Ara'da Freesound erişilemedi, kahkaha 21 Ara'da eklendi).

`s2.py HAM_KLASOR SFX_CIKTI AMBIENCE_CIKTI`: İkinci Sezon efektleri (fısıltı, albastı çınlaması, taş çatlaması, budama) ve yanan oba ortam döngüsü (yangin); Freesound CC0 kayıtlar + kodla sentez (21 Ara).

`s3.py HAM_KLASOR SFX_CIKTI`: Üçüncü Sezon efektleri (kervan, at nalı, kişneme, çapa, körük); Freesound CC0 kayıtlar + kodla sentez (deve çanları, körük havası; 21 Ara).
