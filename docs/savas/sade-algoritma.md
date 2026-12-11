# Sade savaş algoritması (onaylı yön)

> **Kaynak:** [https://claude.ai/artifact/EiKESb5z38egpmUFbzTHLz](https://claude.ai/artifact/EiKESb5z38egpmUFbzTHLz) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> Murat'ın onayladığı sade motor yönü: tek Etki yapısı, 5 kanca, tek olay kuyruğu; tüm etkiler kodda tek katalog dosyasında.

8 Aralık 2026 · Kural tablosundaki onaylı davranışları koruyarak savaş fonksiyonunu ve buff sistemini baştan, sade kurma önerisi. Kod yok.

## 1. Bugünkü karmaşıklığın kaynakları

- **Çok fazla eksen:** buff = 7 tür × 11 tetikleyici × 5 hedef tipi × iki ayrı ön koşul listesi. Her kombinasyon ayrı bir kod yolunda.
- **Aynı olay farklı yerlerde farklı işleniyor:** ölüm saldırıda ve yansıtmada işleniyor, DoT'ta ve emmede işlenmiyor.
- **Dağınık sıra:** tetikleyici kontrolleri motorun farklı noktalarından elle çağrılıyor; hangi kuralın önce çalıştığı koda bakılmadan bilinmiyor.
- **Saklanan statlar:** buff bonusları kahramana yazılıp sonra kayboluyor (inceleme B1).
- **Bakış açısı çevirme:** her adımda "oyuncu/düşman" yer değiştiriyor; otomatik buff'ların yanlış tarafa gitmesi buradan (B2).

## 2. Sade model: üç fikir

### a) Her şey bir "etki"

Buff, debuff, erdem, kusur, sinerji, saha kuralı, mucizenin kalıcı kısmı: hepsi aynı yapı.

```
Etki {
  ad
  kaynak    // kahraman, Töz, mucize, saha, takım
  sahip     // etkinin üzerinde olduğu kahraman ya da taraf
  süre     // sıra sayısı, -1 = savaş boyu
  kanca     // ne zaman çalışır (aşağıdaki 5 kancadan biri)
  koşul    // tek bir ifade, örn. "can < %50" ya da "saldıranın canı < benimkinden"
  işlem    // tek bir iş: çarpan, hasar, iyileştirme, yasak, ...
}
```

### b) Yalnızca 5 kanca

| Kanca | Ne zaman | Örnekler |
| --- | --- | --- |
| **Stat** | Bir stat okunurken (her zaman) | Sinerji +%10, Toprak'ın Koruması savunma ×1,5, Hafife alır savunma ×0,75 |
| **İzin** | Bir eylem doğrulanırken | Susturma, eylem engeli, takas yasağı, İnat, alay, tamga kilidi |
| **Sıra başı** | Sahibin sırası başlarken | DoT, HoT, Orman/Yeraltı saha kuralları, süre azalması |
| **Hasar** | Bir hasar uygulanmadan hemen önce | Yansıtma, emme, kalkan, tevazu (yarı hasar) |
| **Ölüm** | Can 0'a inince | Ölüme meydan okur, Kut ödülü, ölüm tetikleri |

Bugünkü 11 tetikleyici bunlara iner: "can eşiğin altında" bir **koşul**dur, ayrı tetikleyici değil.

### c) Tek olay kuyruğu

Her hamle bir olaya dönüşür. Olay işlenir, yeni olaylar doğurabilir; kuyruk boşalana kadar devam edilir. İşlenen her olay istemciye sırayla gider ve animasyon olarak oynatılır.

Olay türleri: Saldırı · Hasar · İyileştirme · EtkiEkle · EtkiKaldır · Ölüm · Takas · SıraBaşı · SıraSonu · SavaşSonu.

## 3. Sözde kod

```
hamle_işle(durum, hamle):
  izin_kancalarını sor(hamle)      // yasaksa: ret, hiçbir şey değişmez
  kuyruk = [hamle'nin olayı]
  giden  = []
  kuyruk boş değilken:
    olay = kuyruk.ilk()
    yeni = uygula(durum, olay)      // durumu değiştirir
    giden.ekle(olay)
    kuyruk.ekle(yeni)
  eğer sıradaki tüm canlılar oynadı: kuyruğa SıraSonu, sonra SıraBaşı(karşı taraf)
  kazanma / tur sınırı kontrolü
  dön: durum, giden

stat(kahraman, ad):                 // hiç saklanmaz, her seferinde hesaplanır
  temel × kademe × seviye × uyum × (stat kancalı etkilerin çarpanları)

uygula(Saldırı a → h):
  hasar = max(1, stat(a, saldırı) × üçgen × arena − stat(h, savunma) × arena)
  dön [Hasar(h, hasar, kaynak = a)]

uygula(Hasar h, miktar):
  miktar = hasar_kancaları(h, miktar)  // gelen çarpanlar → yansıtma → emme → kalkan;
                                       // her biri kendi Hasar olayını doğurabilir
  h.can -= miktar
  eğer h.can <= 0: dön [Ölüm(h)]

uygula(Ölüm h):
  ölüm_kancaları(h)                 // Ölüme meydan okur burada iptal edebilir
  Kut ödülü (kaynağa göre), rapor kaydı
```

## 4. Örnek tur

A'nın Kaos kahramanı (saldırı 120), B'nin Gök kahramanına (savunma 40, üzerinde Ak Örtü %40 yansıtma) saldırıyor. Kaos, Gök'ü yener: ×1,25.

| # | Olay | Ne oldu |
| --- | --- | --- |
| 1 | Saldırı | İzin kancaları: alay yok, engel yok. 120 × 1,25 − 40 = 110 |
| 2 | Hasar → Gök | Hasar kancası: Ak Örtü 110'un %40'ını (44) A'ya dağıtır; Gök'e 66 kalır |
| 3 | Hasar → A'nın 3 kahramanı | Yansıyan 44, A'nın sahadaki 3 kahramanına 15/15/14. Kaynak: Ak Örtü |
| 4 | Hasar → Gök (66) | Can 200 → 134 |
| 5 | (yok) | Can 0'a inmediği için Ölüm olayı yok |

İstemci 1–4'ü sırayla oynatır. Hiçbir kural "bir yerden elle çağrılmadı": hepsi kanca + kuyruk.

## 5. Onaylı kurallarda neler değişir

- **Davranış olarak değişmez:** tur akışı, hasar formülü, Kut, süreler, mucizeler, erdem/kusurlar, saha kuralları.
- **Buff'lar artık panelde değil, kodda (Murat'ın kararı):** tüm buff, debuff, erdem, kusur, saha kuralı ve mucizeler tek bir katalog dosyasında tanımlanır; istemci ve sunucu aynı dosyadan okur. Yönetici panelindeki buff yönetimi kalkar; koşul dili gerekmez, koşul koddaki küçük bir fonksiyondur.
- **Passive yeniden değerlendirme kalkar:** stat kancalı etkiler her okumada zaten hesaplanır.

## 6. Netleştireceğimiz adımlar

1. Bu üç fikir (tek etki yapısı, 5 kanca, tek kuyruk) doğru yön mü?
2. Etki alanlarının tam listesi ve yönetici panelinde nasıl görüneceği.
3. Koşul dili: gerekmiyor, etkiler kodda (karar verildi).
4. Hasar kancasının sırası (karar verildi): gelen hasar çarpanları (tevazu gibi) → yansıtma → emme → kalkan → can.

## 7. Etki alanları (öneri)

Katalog dosyasında her etki bu alanlarla tanımlanır. Panelden ekleme yok; yeni etki = kataloğa bir kayıt (gerekirse yeni bir koşul fonksiyonu).

| Alan | Değerler |
| --- | --- |
| Ad, açıklama | TR + EN metin |
| Kaynak | Kahraman (erdem/kusur) · Töz · Mucize · Saha · Takım (sinerji) |
| Hedef | Kendisi · Seçilen düşman · Seçilen dost · Tüm dostlar · Tüm düşmanlar · Sahadaki herkes · En yüksek canlı düşman · En düşük canlı dost |
| Kanca | Anında (uygulandığı an bir kez) · Stat · İzin · Sıra başı · Hasar · Ölüm |
| Koşul | Kodda adı olan bir fonksiyon (örn. can\_yarının\_altında, saldıran\_daha\_zayıf); yoksa her zaman |
| İşlem | Stat çarpanı · Hasar · İyileştirme · Kalkan · Yansıtma % · Emme % · Gelen hasar çarpanı · Yasak (eylem / takas / Töz) · Hedef zorla (alay) · Silme N · Ölümü bir kez iptal · Kut ±N |
| Değer | Sayı + biçim (yüzde / düz) |
| Süre | Sıra sayısı · −1 savaş boyu |
| Silinebilir mi | Evet / Hayır (erdem, kusur, saha, sinerji: hayır) |

- Bir Töz ya da mucize birden çok etki taşıyabilir (örn. Yarık = hasar + eylem engeli + takas yasağı + susturma).
- Kargaşa ve Yazgı Bükümü bu tabloya sığmaz; motorda kendi adıyla birer özel işlem olur (şimdilik yalnızca bu ikisi).
