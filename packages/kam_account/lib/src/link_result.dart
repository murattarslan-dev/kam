import 'package:supabase_flutter/supabase_flutter.dart';

/// Bağlanacak dış hesap türü.
enum LinkProvider { google, apple }

/// Dış hesaptan alınmış, henüz kullanılmamış kimlik bilgisi. Hesap zaten
/// başka bir oyun hesabına aitse oyuncu "o hesaba geç" derse bununla girilir.
class ProviderCredential {
  final LinkProvider provider;
  final String idToken;
  final String? accessToken;
  final String? rawNonce;

  const ProviderCredential({
    required this.provider,
    required this.idToken,
    this.accessToken,
    this.rawNonce,
  });

  OAuthProvider get oauthProvider => switch (provider) {
        LinkProvider.google => OAuthProvider.google,
        LinkProvider.apple => OAuthProvider.apple,
      };
}

/// Bağlama denemesinin sonucu.
sealed class LinkResult {
  const LinkResult();
}

/// Dış hesap bu oyun hesabına bağlandı; ilerleme korunur.
class Linked extends LinkResult {
  const Linked();
}

/// Oyuncu dış hesap penceresini kapattı.
class LinkCancelled extends LinkResult {
  const LinkCancelled();
}

/// Dış hesap zaten başka bir oyun hesabına ait. Arayüz oyuncuya sorar;
/// geçmek isterse [AccountService.switchTo] çağrılır.
class AlreadyLinkedElsewhere extends LinkResult {
  final ProviderCredential credential;
  const AlreadyLinkedElsewhere(this.credential);
}
