# Teknik mimari

Murat'ın 8 Aralık 2026'daki kararlarının son hali. Ayrıntı: [savas/veri-modeli-ve-mimari.md](savas/veri-modeli-ve-mimari.md), [savas/sade-algoritma.md](savas/sade-algoritma.md), [yol-haritasi/yol-haritasi-ve-tasarim.md](yol-haritasi/yol-haritasi-ve-tasarim.md).

## Platform ve teknolojiler

- Flutter; yalnızca **Android ve iOS**. Web yalnızca test için.
- Animasyon: **Flutter + Rive** (karakterler Rive iskelet animasyonu, efektler Flutter).
- Arka uç: **Supabase** (Auth, Postgres, Realtime, depolama). Firebase'den geçiliyor; Realtime Database planı iptal.

## Mevcut kod (8 Aralık incelemesi)

- Flutter (Dart 3.9) + Firebase (Auth, Firestore), flutter_bloc/Cubit, get_it, go_router. Web, master'a push ile GitHub Pages'e deploy.
- Savaş çekirdeği çalışıyor (3 saha + 2 yedek, Töz, Kut, 6 element, 7 arena, bot, PvP davet kodu + 60 sn sayaç), ama motor hatalı (buff stat bonusları kaydedilmiyor, otomatik buff'lar yanlış tarafa gidiyor). Motor yeniden yazılacak.
- Eksik: hikaye, tanrılar, evrim, mucizeler, kahraman kazanma, kam karakteri, testler, `firestore.rules`.
- README'deki tasarım (eşzamanlı gizli hamle vb.) güncel kararlardan farklı.

## Savaş motoru

- **Telefonda**, saf ve deterministik Dart. Hikaye ve bot savaşları tamamen telefonda; bot da aynı motoru kullanır.
- "Tek motor Postgres RPC'de" kararı **iptal**.
- Sade model: tek Etki yapısı, 5 kanca (stat, izin, sıra başı, hasar, ölüm), tek olay kuyruğu. İşlenen her olay istemciye sırayla gider ve animasyon olarak oynatılır.
- Tüm buff/debuff/erdem/kusur/saha kuralı/mucizeler kodda **tek katalog dosyasında**; yönetici panelinden buff eklenmez, koşul dili yok. Savaş, hangi katalog sürümüyle oynandığını bilir.
- Rastgelelik gerekirse savaş başında paylaşılan bir tohumdan türetilir.
- Öneri: test referansı kod değil, kural tablosu + örnek senaryolar.

## Savaş verisi

- Savaş = arena + iki kadro (savaş başında dondurulmuş: kahraman, seviye, kademe, uyum, açık tamgalar) + hamle günlüğü + katalog sürümü.
- **Anlık durum da saklanır** (Kut, can, etkiler ve kalan süreleri, beklemeler, son 3 turun kopyası); günlük rapor, animasyon ve tekrar izleme için kalır.
- Her hamlede hamleyi yapan cihaz hesaplar; **snapshot + hamle + hamle no tek yazımda** sunucuya gider. Yazım yalnızca beklenen hamle no tutarsa kabul edilir. Sunucuda motor yok.
- Kopmada savaş sunucudaki son snapshot'tan devam eder. Bot ve hikaye savaşları da aynı yolla kaydedilir.

## PvP

- **Lockstep:** iki cihaz da aynı motoru çalıştırır; hamleyi yapan yalnızca hamlesini gönderir. Karşı cihaz kendi hesabının özetini sunucudaki snapshot özetiyle karşılaştırır; fark varsa maç tartışmalı işaretlenir.
- **Sinyal:** hamle başına tek Supabase Broadcast mesajı; P2P (WebRTC) yalnızca kota %70'e yaklaşırsa.
- PvP savaşları Realtime odalarında; izleyiciler herkese açık canlı maç listesinden dinleyici olarak girer. Oda başına izleyici sınırı gerekebilir (Broadcast her alıcı için ayrı sayılır).
- **Yeniden bağlanma:** ek süre yok, 60 sn sıra saati işler; dönmezse sırası geçer, üst üste 2 sıra kaçıran çekilmiş sayılır.
- **Maç sonu sunucu doğrulaması yok:** istemcinin bildirdiği sonuç kaydedilir. XP/sıralama hilesi bilinen risk; günlük ve deterministik motor sayesinde ileride eklenebilir.

## Veri ve medya

- Kahraman statik verisi uygulamada (Dart); sunucuda yalnızca XP, seviye, kademe, sahiplik. Öneri: repoda tek veri dosyasından üretmek.
- Hikaye verisi repoda YAML (bkz. [hikaye-aktarimi.md](hikaye-aktarimi.md)).
- Tüm medya uygulamada; büyük paketler mağazanın sonradan indirilen paketleriyle (Play Asset Delivery, iOS indirmeli paketler).
- Demo: aynı uygulama, hesapsız ve çevrimdışı açılır; devam için giriş (bkz. [kararlar.md](kararlar.md)).
