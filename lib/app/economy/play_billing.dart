// Mağaza bağlantısı: Android'de Google Play, iPhone'da App Store, web'de satış yok.
export 'play_billing_stub.dart' if (dart.library.io) 'play_billing_native.dart';
