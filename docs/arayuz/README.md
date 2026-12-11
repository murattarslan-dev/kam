# Arayüz ve görsel tasarım

11 Aralık 2026, "Arayüz ve görsel tasarımı belirle" çalışmasının son durumu. Bu çalışma hâlâ sürüyor; açık noktalar aşağıda.

## Kararlar

- **Görsel stil (Murat, 11 Aralık):** koyu, boyalı, destansı 2D illüstrasyon. Aşağıdaki referans görseller esas.
  - Çerçeveler: eskimiş deri, bronz, oyma kemik. Kenarlarda Orhun runik yazıları, kırmızı-siyah-okra kilim şeritleri, ikon olarak tamgalar.
  - Renk: koyu kahve/deri zemin, eski altın/bronz, köz turuncusu, kemik/fildişi metin, kilim kırmızısı; ikincil buton yeşil.
  - Font: altın, kazınmış serif başlık + okunaklı fildişi sans metin (Türkçe karakterli).
  - Kilim motifleri ve tamga gibi Türk kültürüne uygun semboller **bolca** kullanılır (çerçeve, buton, ayraç, arka plan deseni).
- Ana sayfa alt menüsü: **Hikaye, Kahramanlar, Savaş, Tanrılar.**
- Hikaye diyalog kutusu: isim plakası + replik + ikilem seçenek butonları; üstte Geç / Otomatik.
- Önceki "düz vektör / çizgi film" stil seçimi **geçersiz** (Murat maketleri hayalinden uzak buldu).
- Görseller yapay zekâ destekli (Nano Banana) üretilir, yönetimi bizde.
- **Parça üretim ilkesi (karar, Murat 11 Aralık):** yazı, sayı, bar dolgusu, Orhun yazısı ve harita yolları **kodla** çizilir (TR + EN için görsele yazı gömülmez); çerçeveler 9-slice, butonlar durum setiyle, ikonlar, kart çerçeveleri (Gök/Yer/Kaos), portreler (karakter sayfası referansıyla) ve arayüzsüz arka planlar **görsel** olur. Nano Banana şeffaf zemin vermediği için düz #00FF00 zemin + arka plan silme.

## Referans görseller

Murat'ın Nano Banana ile ürettiği beş ekran (`referans/`). Tam ekran görseller doğrudan kullanılamaz; parçalara ayrılacak (bkz. [promptlar/arayuz-parcalari.md](promptlar/arayuz-parcalari.md)).

| Ana sayfa | Kahraman kartı | Hikaye sahnesi | Sezon 1 haritası | Savaş ekranı |
| --- | --- | --- | --- | --- |
| <img src="referans/ana-sayfa.jpg" width="160"> | <img src="referans/kahraman-karti.jpg" width="160"> | <img src="referans/hikaye-sahnesi.jpg" width="160"> | <img src="referans/sezon-1-harita.jpg" width="160"> | <img src="referans/savas-ekrani.jpg" width="160"> |

**Görsellerdeki içerik stil değildir;** kurallarımıza uydurulacak:

- Yıldız / "Mitik" nadirlik yok; 3 evrim kademesi var.
- "Kut Bağı 8/10" değil, uyum 0–100 puan + mizaç.
- Süreler "sn" değil, tur cinsinden.
- Tepegöz bizim ekipte; Erlik adına konuşan bir düşman değil.
- Savaş ekranındaki takım üçgeni eski kuraldan ("Kaos > Gök"); güncel kural Gök > Yer > Kaos.
- Para: yalnızca kristal kararlaştırıldı (gerçek parayla alınır). Görsellerdeki altın ve et henüz yok; Görevler/Etkinlik ilk sürümde yok. Savaş gücü gösterilir (kahraman başına + kam toplamı).

## Promptlar

| Dosya | İçerik |
| --- | --- |
| [promptlar/ana-stil-promptu.md](promptlar/ana-stil-promptu.md) | İlk üç ekranı üreten ana stil promptu. |
| [promptlar/nano-banana-promptlari.md](promptlar/nano-banana-promptlari.md) | Ortak stil bloğu + savaş ekranı ve dünya haritası promptları. |
| [promptlar/arayuz-parcalari.md](promptlar/arayuz-parcalari.md) | Neyi kodun, neyi görselin çizeceği; parça listesi ve parça başı promptlar. |

## Açık

- Gündemin kalanı: renk ve tipografinin kesinleşmesi, ana ekran/menü akışı, savaş ekranı, kahraman kartı, hikaye/harita ekranı ayrıntıları.
- Mevcut kodda tema yok; ekranlar sabit koyu tonlar ve 'monospace'/'Serif' fontlar kullanıyor.
