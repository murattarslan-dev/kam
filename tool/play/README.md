# Google Play yayını ve Google ile giriş

## 1. Sürüm yükleme (tek seferlik)

[Cloud Shell](https://shell.cloud.google.com)'de:

```
git clone --depth 1 https://github.com/murattarslan-dev/kam && bash kam/tool/play/setup.sh
```

Betik Play API'sini açar, `play-upload` hizmet hesabını ve GitHub bağlantısını kurar, yükleme anahtarını üretir, GitHub secret ve değişkenlerini yazar. Sonra:

1. Play Console'da uygulamayı oluştur (paket adı `com.murattarslan.kam`).
2. "Google Play sürümü" iş akışını `yalniz-derle` ile çalıştır, `test-apk` sürümündeki `kam.aab` dosyasını dahili teste elle yükle.
3. "Kullanıcılar ve izinler" sayfasından hizmet hesabını, bu uygulamada test kanallarına sürüm yayınlama izniyle davet et.

Sonraki sürümlerde iş akışını `internal` (dahili test) ya da `kapali-test` (iki kapalı kanal: alpha ve Tester Community) ile çalıştırmak yeter.

## 2. Google ile giriş

Aynı Google Cloud projesinde, Google Auth Platform altında:

1. İzin ekranını doldur ve yayına al (yalnız ad ve e-posta kullanılır).
2. Web istemcisi aç. Kimliği (gizli değildir) `play-store.yml` ve `app-apk.yml` dosyalarında durur; aynısı Supabase'de Google sağlayıcısının "Client IDs" alanına da yazılır.
3. `com.murattarslan.kam` için her imzaya bir Android istemcisi aç:
   - test APK'sı: `3A:CC:0D:F5:21:00:76:DB:43:E9:8F:7D:1B:DB:40:E3:55:15:D8:B2`
   - Play sürümü: Play Console'daki **uygulama imzalama anahtarının** SHA-1'i (yükleme anahtarınınki değil)

Supabase'de "Allow manual linking" de açık olmalı, yoksa anonim hesaba Google bağlanamaz.
