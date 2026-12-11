# Hikayenin oyuna aktarımı

11 Aralık 2026, "Hikayeyi oyuna aktarmayı planla" çalışmasında Murat'ın verdiği kararlar. Yalnızca karar; kod için ayrıca onay bekleniyor.

**Repo durumu (11 Aralık):** hikaye/sahne/diyalog sistemi, yerelleştirme (l10n), ses ve Rive altyapısı yok; sıfırdan kurulacak.

## 1. Veri formatı

- Hikaye verisi repoda **kendi YAML dosyalarımızda**, bölüm başına bir dosya: sahne türü, replikler, ikilem, uyum etkisi, savaş tanımı. (Yarn ya da Supabase paneli seçilmedi.)
- Öneri: replik başına TR + EN metin ve ses kimliği aynı YAML satırında.

## 2. Sahne gösterimi

- Arka plan + konuşan karakter portresi + alttan diyalog kutusu.
- Kritik anlarda kısa Rive animasyonu, büyük anlarda video.

## 3. Uyum ve ikilemler

- **Uyum** (hikayede "bağ" da denir; ikisi aynı şeydir, tek mekanik). Kahraman başına 0–100 **sayı puanı**, eşiklere göre etki. Oyuncuya açık sayı/bar olarak görünür.
- Artar: savaşa katılmak, kazanmak (daha çok), kahramanın kendi yan hikaye ağacı, antrenman. Düşer: savaşa götürülüp yedekte kalmak, hiç savaşa götürülmemek (daha çok).
- **Mizaç:** sadık (30'un altına inmez, yavaş düşer), dengeli, asi (hızlı düşer, sıfıra iner). Kahramanlar hazırlanırken atanacak.
- **Söz dinlememe:** puan 30'un altına inince başlar (~%5), 0'da ~%35; savaş tohumundan deterministik çekilir.
- **İkilem seçimi kesin:** anında sunucuya yazılır. Bölüm tekrar izlenebilir ama puan ve sınav durumu değişmez.
- Öneri (onay bekliyor): başlangıç 50, <30 zayıf, >70 güçlü, seçim başı ±15; ikilem seçimleri de uyumu etkiler; yüksek uyum stat bonusu verir; kullanılmayan kahramanın düşüşüne taban.

## 4. Sahneden savaşa geçiş

- Savaşın türü YAML'da savaş başına belirlenir: **kazanmak şart** (tekrar), **kayıp dalı var** (yenilgi sahnesiyle devam), **senaryo gereği yenilgi**.
- Kadroyu **sahne belirler** (o anki ekip + bölüm müttefiki); oyuncu yalnızca sıralamayı ve yedekleri seçer.
- **Senaryolu savaş:** savaş başına bot hedef önceliği (ör. hep Semruk'a), özel bitiş koşulu (ör. Yelbegen ölünce biter), tetikleyici → eylem (tur N / can %X altı / kahraman öldü → bot takası, savaş içi replik, takviye ya da müttefik girişi). Sabit, küçük bir tetikleyici/eylem listesi; koşul dili yok. Veri olduğu için deterministik kalır.

## 5. Ara sahne videoları

- **~10 tam animasyon video:** önsöz baskını, her sezonun açılışı ve finali, 2–3 dönüm noktası (Kut'un doğuşu, Arçura'nın kaçırılışı, Gökbörü'nün ölümü). Gerisi portre + Rive.
- Video: tek görüntü + TR/EN ayrı ses izi + ayrı altyazı; anlatıcı ağırlıklı kurgu, dudak senkronu yok.

## 6. Yerelleştirme ve seslendirme

- **Tüm diyalog replikleri seslendirilir;** karakter başına sabit yapay zekâ sesi (TR + EN). Metin değişince ses yeniden üretilir.
- EN metin, bölümün TR'si kesinleşince yapay zekâyla uyarlanır (sabit ad/terim sözlüğüyle), insan okumasından geçer; ses en son üretilir.

## 7. İlk uçtan uca deneme

- **Önsöz (3 sahne) + S1 B1 "Yemin" (5 sahne)**, geçici görseller, ses ve video yer tutucu. Senaryolu savaş da bu denemeye girer.
