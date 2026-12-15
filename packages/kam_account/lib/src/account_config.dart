/// Hesap katmanının ayarları. Değerler uygulamadan `--dart-define` ile gelir,
/// repoya anahtar yazılmaz.
class AccountConfig {
  /// Supabase proje adresi, ör. `https://<ref>.supabase.co`.
  final String supabaseUrl;

  /// Supabase publishable (anon) anahtarı.
  final String supabasePublishableKey;

  /// Google Cloud'daki "Web application" istemci kimliği. Android'de kimlik
  /// jetonu almak ve Supabase'in jetonu doğrulaması için gerekir.
  final String googleWebClientId;

  /// Google Cloud'daki iOS istemci kimliği (yalnız iOS).
  final String? googleIosClientId;

  const AccountConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.googleWebClientId,
    this.googleIosClientId,
  });

  /// `--dart-define` değerlerinden okur:
  /// SUPABASE_URL, SUPABASE_KEY, GOOGLE_WEB_CLIENT_ID, GOOGLE_IOS_CLIENT_ID.
  factory AccountConfig.fromEnvironment() {
    const ios = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    return const AccountConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: String.fromEnvironment('SUPABASE_KEY'),
      googleWebClientId: String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
    ).copyWithIos(ios.isEmpty ? null : ios);
  }

  AccountConfig copyWithIos(String? iosClientId) => AccountConfig(
        supabaseUrl: supabaseUrl,
        supabasePublishableKey: supabasePublishableKey,
        googleWebClientId: googleWebClientId,
        googleIosClientId: iosClientId,
      );
}
