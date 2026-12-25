# Telefon bildirimleri

Bildirimleri Supabase'deki `game` işlevi (`push.ts`) Firebase Cloud Messaging
(`kam-1a8ab`) üzerinden gönderir. İki tek seferlik kurulum gerekir:

1. **Gönderim anahtarı:** Cloud Shell'de `setup.sh` çalışır, indirdiği metin
   Supabase > Edge Functions > Secrets'ta `FCM_SERVICE_ACCOUNT` olur.
2. **iPhone:** Apple Developer > Keys'te APNs açık bir anahtar üretilir
   (Sandbox & Production, Team Scoped) ve `.p8` dosyası Firebase > Project
   settings > Cloud Messaging > Kam'ın Apple uygulamasına Key ID ve Team ID
   ile yüklenir. Bu, App Store Connect API anahtarından ayrıdır.

Anahtarı sınamak için `game` işlevi `x-kam-cron` (app_secrets) ve `x-kam-check`
başlıklarıyla çağrılır; hangi adımda takıldığını söyler.

iPhone paketinin bildirim yetkisini `tool/ios/team.py` yükleme sırasında açar.
