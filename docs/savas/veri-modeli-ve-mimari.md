# Savaş veri modeli ve mimari (v2 taslak)

> **Kaynak:** [https://claude.ai/artifact/G5gmbasehTJjpPKjgQxbA1](https://claude.ai/artifact/G5gmbasehTJjpPKjgQxbA1) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> Savaş veri modeli ve PvP mimarisi. Bölüm 5'teki kararlar günceldir; bölüm 2 ve 4'teki seçenek karşılaştırmaları tarihçe olarak duruyor.

8 Aralık 2026 · Murat'ın önerisiyle, mevcut koddan bağımsız. Kod yok.

## 1. Savaş modeli

```
Savaş {
  id, mod (hikaye | bot | pvp), arena, katalog_sürümü
  taraflar[2] {
    oyuncu, tanrı
    kadro[5] {            // ilk 3 sahada, 2 yedek (başlangıç dizilimi)
      kahraman, seviye, kademe, kahraman_uyumu, element_uyumu, açık_tamgalar
    }
  }
  günlük[] {             // yalnızca hamleler, sırayla
    no, taraf, tür (saldırı | Töz | takas | mucize | sırayı_bitir | çekil),
    aktör, hedef, Töz/mucize
  }
  sonuç (kazanan, tur, rapor)
}
```

Karar (Murat): anlık durum da modelde saklanır. Her hamleden sonra güncellenir; günlük rapor, animasyon ve tekrar izleme için kalır.

```
Savaş.durum {
  tur, sıra (hangi taraf), eylem_yapanlar[]
  taraflar[2] {
    kut
    mucize_beklemeleri { mucize: kalan sıra }
    yazgı_bükümü_kullanıldı
    dizilim[5] {             // anlık sıra: ilk 3 sahada
      kahraman, can
      etkiler[] { etki, kalan_süre, kaynak }   // yalnızca Töz/mucizeyle eklenenler
      kullanılmış_tözler[], ölüme_meydan_okudu, kan_düşmanı
    }
    geçmiş[3]              // Yazgı Bükümü için son 3 turun sıra başı kopyası
  }
}
```

- Erdem, kusur, sinerji ve saha kuralları durumda tutulmaz; her seferinde arena ve kadrodan türetilir.
- PvP'de iki cihazın karşılaştırdığı özet bu durumun hash'idir.
- Tutarsızlık riski: durum ve günlük aynı işlemle yazılmalı; ikisi ayrışırsa durum esas alınır.

* Kadro, savaş başındaki hâliyle dondurulur. Savaş sırasında kahraman seviye atlasa da bu savaş etkilenmez.
* **katalog\_sürümü:** buff, Töz ve mucize kataloğu kodda. Bir güncellemede bir sayı değişirse eski savaşlar aynı sonuçla yeniden oynatılabilsin diye savaş, hangi sürümle oynandığını bilir.
* Töz'ler kahraman modelinde durur, savaş modelinde ayrıca tutulmaz.

## 2. Dürüst bir not: değişken durum nerede?

Sabit etkiler arena ve takımdan türetilir: erdem, kusur, sinerji, saha kuralı, üçgen. Ama savaş sırasında oluşan bir durum da var:

- kahramanların canı ve anlık dizilimi, ortak Kut,
- Töz ya da mucizeyle eklenen etkiler ve kalan süreleri (Ak Örtü, Kan Bedeli, DoT, Yarık...),
- mucize bekleme süreleri, kullanılmış Töz hakları, Ölüme meydan okuma hakkı, kan düşmanı,
- Yazgı Bükümü için son 3 turun kayıtları.

Bunlar arenadan ya da takımdan çıkarılamaz. İki yol var:

| Yol | Nasıl | Artı | Eksi |
| --- | --- | --- | --- |
| **Yeniden oynatma** (önerim) | Modelde yalnızca başlangıç + hamle günlüğü. Anlık durum = motor başlangıçtan tüm hamleleri yeniden oynatır. | Model tam Murat'ın tarif ettiği kadar sade. Hile tespiti, tekrar izleme ve hata ayıklama bedava. | Motor tamamen deterministik olmalı. Telefon son durumu önbellekte tutar; 25 turluk bir savaşı baştan oynatmak milisaniyeler sürer. |
| **Anlık durum saklama** | Modele bir "durum" alanı eklenir; her hamleden sonra güncellenir. | Okuması kolay. | İki gerçeklik (durum + günlük) tutarsızlaşabilir; PvP'de hangisinin doğru olduğu tartışmalı. |

**Rastgelelik:** onaylı kurallarda rastgelelik kalmadı (silme hedefli, Kargaşa kurallı). Bot da deterministik yazılırsa tohum bile gerekmez.

## 3. Motor nerede çalışır

- **Hikaye ve bot:** telefonda. Tek motor Dart'ta; bot da aynı motoru kullanır.
- Bu, önceki "tek motor Postgres RPC'de" kararını **tersine çevirir**. Sunucu artık savaşı hesaplamaz; yalnızca savaşı saklar, PvP sinyalini taşır ve (aşağıda) gerekirse doğrular.

### Hamle akışı ve sunucu kaydı (karar, Murat)

Savaş boyunca sunucu bilgilendirilir. Her hamlede:

1. Hamleyi yapan cihaz hamleyi kendi motorunda hesaplar.
2. Sunucudaki savaş kaydına tek yazımda: yeni anlık durum (snapshot), günlüğe eklenen hamle ve hamle numarası. Yazım yalnızca sunucudaki numara beklenenle aynıysa kabul edilir; böylece çift dokunuş ya da iki cihazın aynı anda yazması çakışmaz. Sunucuda motor yok, yalnızca bu kontrol var.
3. Hamle, Broadcast ile karşı cihaza gider (PvP). Karşı cihaz aynı hamleyi kendisi hesaplar ve sonucunun özetini sunucudaki snapshot'ın özetiyle karşılaştırır; fark varsa maç tartışmalı işaretlenir.
4. Uygulama kapanır ya da bağlantı koparsa savaş sunucudaki son snapshot'tan devam eder. Bot ve hikaye savaşları da aynı yolla kaydedilir.

### PvP odaları, izleyiciler ve yeniden bağlanma (karar, Murat)

- Her PvP savaşı bir Realtime odasında (Broadcast kanalı) döner. Oyuncular hamlelerini odaya yayınlar.
- **İzleyiciler** odaya yalnızca dinleyici olarak katılır. Girdiklerinde sunucudaki son snapshot'ı yükler, sonra gelen hamleleri kendi telefonlarında aynı motorla oynatıp animasyonu izlerler. Oyunda gizli bilgi olmadığı için yayına gecikme gerekmez.

  **Kimler izler:** herkese açık canlı maç listesi. Oyuncu listeden süren bir maça girip izleyebilir (karar, 2026-12-08). Oda başına izleyici sınırı maliyet notundaki gibi gerekebilir.
- **Kopma tespiti:** odada kimlerin bağlı olduğu (Presence) izlenir. Bir oyuncu düşerse rakibe ve izleyicilere "bağlantı bekleniyor" gösterilir.
- **Yeniden bağlanma:** ek süre yok, 60 saniyelik sıra saati işlemeye devam eder. Oyuncu kendi sıra süresi içinde dönerse sunucudaki son snapshot'tan devam eder; dönmezse sırası geçer. Üst üste 2 sıra kaçıran oyuncu çekilmiş sayılır (karar, 2026-12-08).
- **Maliyet notu:** Broadcast mesajları her dinleyici için sayılır; izleyici sayısı Realtime kotasını doğrudan artırır. Önceki "kota %70'e yaklaşınca P2P" planı izleyicili odalarda işe yaramaz; izleyici sayısına üst sınır gerekebilir.

## 4. PvP ve hile riski

**Murat'ın tarifi:** birinci oyuncu hesaplar, sonucu ikinciye gönderir; ikinci yalnızca hamlesini bildirir.

**Risk:** hesaplayan cihaz ikinciye istediği sonucu gönderebilir (hasarı şişirmek, rakibin canını düşürmek). İkinci oyuncunun bunu fark etmesinin yolu yok.

**Ucuz çözümler:**

1. **Eş zamanlı hesap (lockstep):** iki cihaz da aynı deterministik motoru çalıştırır. Cihazlar birbirine sonuç değil, yalnızca **hamle** gönderir; her biri sonucu kendisi hesaplar. Her hamleden sonra durumun kısa bir özeti (hash) karşılaştırılır; uyuşmazsa maç "tartışmalı" işaretlenir. Mesaj sayısı Murat'ın tarifiyle aynı, ama kimse ayrıcalıklı değil.
2. **Maç sonu sunucu doğrulaması:** ödül veren ya da sıralamayı etkileyen maçlarda sunucu günlüğü yeniden oynatır ve sonucu kendisi yazar. Bunun için Dart motorunun sunucuda da çalışması gerekir: Dart'ın JavaScript'e derlenip Supabase Edge Function'da çalıştırılması mümkün görünüyor (tahmin, denenmeli). Böylece ikinci bir motor yazılmaz.
3. **Ödüller her zaman sunucuda:** XP, uyum ve kam XP'sini istemci yazmaz. Bot ve hikaye maçlarında da sahte günlükle XP kasmak mümkün olduğundan, başta günlük üst sınırı gibi basit bir koruma, sonra (2) eklenebilir.

## 5. Kararlar

1. Değişken durum: karar verildi (Murat), anlık durum modelde saklanır (bölüm 1).
2. PvP: karar verildi (Murat). Savaş fonksiyonu iki cihazda da çalışır; hamleyi yapan yalnızca "şunu yaptım" der, karşı cihaz aynı fonksiyonla kendisi hesaplar. Motor saf ve deterministik olur; ileride rastgelelik gerekirse savaş başında paylaşılan bir tohumdan türetilir. Her hamleden sonra iki cihazın durum özetini (hash) karşılaştırması önerilir; uyuşmazlık maçı tartışmalı yapar. Postgres RPC motoru kararı geçersiz.
3. Maç sonu sunucu doğrulaması: karar verildi (Murat), yok. Sunucu istemcinin bildirdiği sonucu kaydeder. Bilinen risk: XP ve sıralama hilesi; günlük ve deterministik motor durduğu için doğrulama ileride gerekirse eklenebilir.
