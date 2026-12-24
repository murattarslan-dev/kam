# kam_engine

Kam: Kut'un Doğuşu savaş motoru. Saf ve deterministik Dart; Flutter'a, saate,
ağa ya da `dart:math` rastgeleliğine bağlı değil. Aynı kurulum (`BattleSetup`)
ve aynı hamle dizisi her cihazda aynı sonucu verir. PvP'de iki telefon da
savaşı hesaplar, hamleyi yapan yalnızca hamlesini gönderir; `state.hash` iki
cihazın aynı hâlde olduğunu doğrulamak için kullanılır.

Kurallar: "Kam savaş kuralları v3" belgesi. Sayılar `lib/src/rules.dart` ve
`lib/src/miracles.dart` içinde.

```sh
dart pub get
dart test
```

## Kullanım

```dart
final battle = Battle.start(BattleSetup(
  mode: BattleMode.story,
  seed: 1234,
  firstSide: Side.a,
  a: SideSetup(field: [UnitSetup(def: Roster.bozkurt, ownedTier: 3)]),
  b: SideSetup(field: [...]),
));
final result = battle.apply(const Attack(Side.a, attackerId: 'a0', targetId: 'b0'));
if (!result.accepted) {
  // result.rejection.code; kilitlerde result.rejection.source engelleyen
  // Töz ya da mucizeyi söyler (titreşim + ses, sonra kaynağı göster).
}
for (final event in result.events) {
  // Arayüz olayları sırayla oynatır.
}
```

Savaş bitince `BattleReport.from(battle.state)` kahramanların çıkış canlarını
ve kullanılan mucizeleri verir; `chargeAfterBattle` mucize şarjlarını
günceller. Bunlar oyuncu hesabına (Supabase) yazılır.

## Kurallarda belgede açık kalan, motorda varsayılanlar

- Töz saldırı hakkını harcamaz (Murat): oyuncu Töz'den sonra aynı sırada
  saldırabilir. Her Töz kendi bekleme süresiyle sınırlı.
- Yer'in Ağırkanlı kusuru yalnız saldırıyı engeller, Töz'ü değil.
- Evrim yalnız sahadaki kahramana yapılır.
- Kargaşa bedeli kahraman pasiflerini söndürür; takım erdem ve kusurları sürer.
- Ak Örtü rakibin 3 sırası boyunca sürer.
- Yazgı Bükümü canı, yeri ve etkileri geri sarar; kademe, Kut, Töz beklemeleri
  ve mucizeler geri sarılmaz. Dirilenler o sıra saldıramaz.
- Bir mucize savaşta bir kez kullanılır.
- Senaryo olayı sahaya kahraman indirir, diyalog gösterir ya da savaşı bitirir;
  sahadaki-boşaldı kontrolünden önce çalışır.
- PvP centilmenliği (Murat): ilk sırayı kimin alacağı motor dışında çözülür;
  "Sırayı rakibe ver" butonuna ilk basan `BattleSetup.gentleman` olur, rakip
  başlar. Sırayı veren savaş boyu %5 kritik şansı alır (ıska %3 kalır) ve
  ikinci başlayan olarak +1 Kut'u da alır.
- Dinlenme (Murat 16 Ara): kenara çekilen kahraman her kendi sırasının
  başında maks canının %2'si kadar iyileşir; 2 kendi sırası dinlenince yeniden
  sürülebilir (takasla ya da boş yuvaya). Çekilirken Töz/mucize etkileri
  silinir. Bir sırada en fazla bir kenara çekme (takas dahil).
- Çekilme (Murat 17 Ara): `Retreat` yalnız kendi sırasında. Hikayede savaş
  hemen kaybedilir. PvP, dostluk ve turnuvada rakibe sorulur; cevap gelene
  dek yalnız rakibin `RetreatAnswer`ı kabul edilir (cevap süresi dolarsa
  uygulama izin vermiş sayıp `allow: true` gönderir). İzin: çekilen kaybeder
  (Murat onayladı). İzin yok: %35 olasılıkla (paylaşılan tohumdan) cevap
  veren sahada en canlı tek kahramanla %3 canla kalır, diğerleri savaş dışı
  kalıp canlarıyla çıkar; kalan %65'te ceza çıkmaz, savaş olduğu gibi sürer.
  Her iki durumda sıra çekilmek isteyende sürer. Yazgı Bükümü bu cezayı geri sarmaz.
- Töre muafiyeti (Murat 18 Ara): aynı rakibin çekilmesine izin veren
  (bağışlayan) taraf, bağışlamadan sonraki 24 saat içinde o rakiple yeniden
  savaşırsa `BattleSetup.toreExempt` olur: rakip yine çekilmek isteyince izin
  vermeyip saldırabilir, ceza zarı atılmaz (`RetreatDenied.exempt`). Yalnız
  bağışlayan muaftır; roller tersine dönerse ceza normal işler. Süre takvim
  günü değil, `Rules.toreExemptWindow` (24 saat). Motor geçmişi bilmez;
  eşleşmede sunucu son bağışlamanın zamanına bakıp doldurur.
- Kut hamleleri (Murat 24 Ara, yalnız `BattleSetup.tactics` açıksa; bugün
  hikaye savaşları): her kahraman 2 Kut'la **Güçlü vuruş** (`Attack.power`,
  +%80 hasar) ya da **Siper** (`Guard`, saldırı hakkının yerine; rakibin
  sonraki sırasında %60 az hasar) yapabilir. Kademe ya da Töz gerekmez.
- Ağır darbe (`BattleSetup.heavySide`): o taraf 2. turdan başlayarak her 3
  turda bir, karşı tarafın sırası başında hedef yuvasını göstererek 2,5 katlık
  bir vuruş hazırlar (`HeavyPrepared`). O sıra `HeavyBlow.need` kadar hasar
  alırsa ya da düşerse bozulur (`HeavyBroken`) ve saldıramaz; takasla yuvaya
  giren darbeyi üstlenir.
