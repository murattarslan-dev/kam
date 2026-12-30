# iOS ve TestFlight

`.github/workflows/ios.yml` yalnız elle çalışır, çünkü Mac makineleri sınırlı.
`deneme` uygulamayı iPhone benzeticisinde açar ve bir savaş oynatır;
`testflight` master'ı derleyip TestFlight'a yükler.

Yükleme için üç depo gizli değeri gerekir (Settings > Secrets and variables >
Actions). Değerler App Store Connect > Users and Access > Integrations >
App Store Connect API > Team Keys sayfasından gelir:

| Ad | Değer |
| --- | --- |
| `APPLE_ISSUER_ID` | Sayfanın üstündeki Issuer ID |
| `APPLE_KEY_ID` | Anahtarın Key ID'si |
| `APPLE_API_KEY` | İndirilen `.p8` dosyasının bütün metni |

Anahtarın rolü **Admin** olmalı: Xcode bulut imzası daha düşük rolde dağıtım
sertifikasına erişemiyor. Bu rol hesaptaki bütün uygulamaları kapsar; anahtar
sızarsa aynı sayfadan iptal edilir. Takım kimliği ayrıca istenmez, `team.py`
onu Apple'dan okur.

`.github/workflows/app-store.yml` (elle, Mac kullanmaz) TestFlight incelemesinin
ve mağaza sayfasının durumunu günlüğe yazar. `gorseller` ve `hepsi` seçenekleri
`tool/ios/listing` içindeki görüntüleri ve metinleri sayfanın taslağına koyar;
uygulamayı yayına göndermez. `kristal` dört kristal paketini App Store Connect'te açar
(Paid Apps sözleşmesi etkin değilse paketler oyunda görünmez). `harici-test`, `paket`
numarası verilen TestFlight paketini harici gruba açar ve beta incelemesine
gönderir.
