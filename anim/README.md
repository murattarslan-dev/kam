# Savaş animasyonları (ücretsiz 3D hattı)

Görsel (Gemini/Nano Banana) → arka plan ve aura temizliği (rembg, birefnet-general-lite) → TRELLIS v1 ile 3D model (Hugging Face, MIT) → Blender (pip `bpy`, ekransız) iskelet + hareketler → cel gölgeli render → 2D kareler.

## Klasörler
- `hat/hat.py`: Blender hattı. Türler: `dortayak` (Bozkurt), `kanatli` (Semruk), `insan` (Al Karısı; `--parlak 1.7` koyu renkler için). Açılar: `yan`, `capraz` (savaş alanı, 35° yukarıdan).
- `hat/trellis_v1.py`: görseli 3D modele çevirir (`HF_TOKEN` ortam değişkeni; ücretsiz hesap kotasına sığar).
- `hat/trellis.py`: TRELLIS.2 denemesi (ücretsiz hesapta çalışmıyor, PRO ister).
- `<kahraman>/`: kaynak görsel, temizlenmiş kesik, `.glb` model, TRELLIS önizlemesi, kareler.
  - `kareler/` veya `kareler_yan/`: yandan görünüm.
  - `capraz_72/`: bizim taraf (sağ üste bakar), `capraz_252/`: rakip (sol alta bakar).
  - Her klasörde `meta.json`: kare sayısı, döngü, `zemin_noktasi` (sprite'ın yere bastığı piksel), saldırıda `vurus_karesi` ve Semruk ve Al Karısı'nda `agiz_noktasi` (ateşin ya da lanetin çıktığı piksel: gaga ya da el).
- `demo/`: çapraz savaş demosu; her iki tarafta Bozkurt, Semruk, Al Karısı (`sahne.py` kareleri birleştirir; yakın dövüş, ateş, lanet, Ak Örtü sisi).

## Örnek
```
python3 hat/trellis_v1.py                     # çalışma klasöründe kesik_s.png
python3 hat/hat.py --glb semruk.glb --tur kanatli --bas 90 --aci capraz --yon 72 --out capraz_72 --boyut 384
```
`--bas`: modelin başını +X'e çevirmek için açı (`oto` dört ayaklılarda çalışır).
