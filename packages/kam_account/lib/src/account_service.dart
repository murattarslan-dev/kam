import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Widget;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_config.dart';
import 'display_name.dart';
import 'google_button.dart';
import 'link_result.dart';
import 'server_clock.dart';

/// Web'de Google'ın düğmesini ([button]) gösterir. Oyuncu hesabını seçince
/// [done] tamamlanır; arayüz pencereyi kapatır. Oyuncu vazgeçip kapatırsa da
/// döner.
typedef GoogleButtonPrompt =
    Future<void> Function(Widget button, Future<void> done);

/// Oyuncu hesabı.
///
/// Kullanım:
/// ```dart
/// final account = await AccountService.init(AccountConfig.fromEnvironment());
/// await account.ensureSignedIn();
/// ```
class AccountService {
  final AccountConfig config;
  final SupabaseClient _db;
  final ServerClock clock;
  bool _googleReady = false;

  AccountService._(this.config, this._db, this.clock);

  /// Supabase'i başlatır ve sunucu saatini eşitler.
  static Future<AccountService> init(AccountConfig config) async {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
    );
    final clock = ServerClock.supabase(
      supabaseUrl: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
    );
    final service = AccountService._(config, Supabase.instance.client, clock);
    await clock.sync();
    return service;
  }

  SupabaseClient get client => _db;
  User? get currentUser => _db.auth.currentUser;
  String? get playerId => currentUser?.id;
  Stream<AuthState> get authChanges => _db.auth.onAuthStateChange;

  /// Hesap henüz Google/Apple'a bağlanmadıysa `true`. Böyle bir hesap telefon
  /// silinince ya da uygulama kaldırılınca kaybolur.
  bool get isGuest => currentUser?.isAnonymous ?? true;

  /// Bağlı dış hesaplar.
  Set<LinkProvider> get linkedProviders {
    final ids = currentUser?.identities ?? const <UserIdentity>[];
    return {
      for (final i in ids)
        if (i.provider == 'google')
          LinkProvider.google
        else if (i.provider == 'apple')
          LinkProvider.apple,
    };
  }

  /// Oturum yoksa yeni hesap açar. Profil (otomatik "KamNNNN" adıyla)
  /// veritabanında kendiliğinden oluşur.
  Future<User> ensureSignedIn() async {
    final existing = currentUser;
    if (existing != null) return existing;
    final res = await _db.auth.signInAnonymously();
    return res.user!;
  }

  // ---------------------------------------------------------------------------
  // Dış hesap bağlama
  // ---------------------------------------------------------------------------

  /// Google ya da Apple hesabını bu oyun hesabına bağlar. Web'de Google için
  /// [googlePrompt] gerekir.
  Future<LinkResult> link(
    LinkProvider provider, {
    GoogleButtonPrompt? googlePrompt,
  }) async {
    final credential = await _obtainCredential(provider, googlePrompt);
    if (credential == null) return const LinkCancelled();
    try {
      await _db.auth.linkIdentityWithIdToken(
        provider: credential.oauthProvider,
        idToken: credential.idToken,
        accessToken: credential.accessToken,
        nonce: credential.rawNonce,
      );
      await _db.auth.refreshSession();
      return const Linked();
    } on AuthException catch (e) {
      if (e.code == ErrorCode.identityAlreadyExists.code) {
        return AlreadyLinkedElsewhere(credential);
      }
      rethrow;
    }
  }

  /// Oyuncu "o hesaba geç" dediğinde çağrılır. Bu cihazdaki hesabın
  /// ilerlemesi BİRLEŞTİRİLMEZ; arayüz bunu önceden söylemiş olmalı.
  Future<void> switchTo(ProviderCredential credential) async {
    await _db.auth.signOut();
    await _db.auth.signInWithIdToken(
      provider: credential.oauthProvider,
      idToken: credential.idToken,
      accessToken: credential.accessToken,
      nonce: credential.rawNonce,
    );
  }

  /// Bağlı bir hesapla yeniden girmek için (ör. yeni telefonda).
  /// Bağlı değilse Supabase yeni bir hesap açar.
  Future<bool> signInWith(
    LinkProvider provider, {
    GoogleButtonPrompt? googlePrompt,
  }) async {
    final credential = await _obtainCredential(provider, googlePrompt);
    if (credential == null) return false;
    await switchTo(credential);
    return true;
  }

  Future<ProviderCredential?> _obtainCredential(
    LinkProvider provider,
    GoogleButtonPrompt? googlePrompt,
  ) => switch (provider) {
    LinkProvider.google when kIsWeb => _googleWebCredential(googlePrompt!),
    LinkProvider.google => _googleCredential(),
    LinkProvider.apple => _appleCredential(),
  };

  /// Web: jeton, Google'ın düğmesine basılınca olay akışından gelir.
  Future<ProviderCredential?> _googleWebCredential(
    GoogleButtonPrompt prompt,
  ) async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(clientId: config.googleWebClientId);
      _googleReady = true;
    }
    final token = Completer<String>();
    final events = google.authenticationEvents.listen((e) {
      if (e is! GoogleSignInAuthenticationEventSignIn) return;
      final idToken = e.user.authentication.idToken;
      if (idToken != null && !token.isCompleted) token.complete(idToken);
    }, onError: (Object e) => debugPrint('Google web girişi: $e'));
    try {
      await prompt(googleButton(), token.future);
    } finally {
      await events.cancel();
    }
    if (!token.isCompleted) return null;
    return ProviderCredential(
      provider: LinkProvider.google,
      idToken: await token.future,
    );
  }

  Future<ProviderCredential?> _googleCredential() async {
    final google = GoogleSignIn.instance;
    // iOS'ta Google SDK'sı jetona hep bir nonce koyar; Supabase eşini ister.
    final rawNonce = defaultTargetPlatform == TargetPlatform.iOS
        ? _googleNonce
        : null;
    if (!_googleReady) {
      await google.initialize(
        clientId: config.googleIosClientId,
        serverClientId: config.googleWebClientId,
        nonce: rawNonce == null ? null : _hash(rawNonce),
      );
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthException('Google kimlik jetonu alınamadı');
      }
      return ProviderCredential(
        provider: LinkProvider.google,
        idToken: idToken,
        rawNonce: rawNonce,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  Future<ProviderCredential?> _appleCredential() async {
    final rawNonce = _randomNonce();
    try {
      final cred = await SignInWithApple.getAppleIDCredential(
        scopes: const [],
        nonce: _hash(rawNonce),
      );
      final idToken = cred.identityToken;
      if (idToken == null) {
        throw const AuthException('Apple kimlik jetonu alınamadı');
      }
      return ProviderCredential(
        provider: LinkProvider.apple,
        idToken: idToken,
        rawNonce: rawNonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }

  /// Google yalnız bir kez kurulduğu için oturum boyunca aynı kalır.
  late final String _googleNonce = _randomNonce();

  static String _hash(String raw) =>
      sha256.convert(utf8.encode(raw)).toString();

  static String _randomNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final r = Random.secure();
    return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
  }

  // ---------------------------------------------------------------------------
  // Oyuncu adı
  // ---------------------------------------------------------------------------

  Future<String> fetchDisplayName() async {
    final row = await _db
        .from('profiles')
        .select('display_name')
        .eq('id', _requirePlayerId())
        .single();
    return row['display_name'] as String;
  }

  /// Adı değiştirir. Geçersiz adda [ArgumentError] atar.
  Future<String> rename(String input) async {
    final name = DisplayName.normalize(input);
    if (name == null) {
      throw ArgumentError.value(
        input,
        'input',
        '1-${DisplayName.maxLength} karakter olmalı',
      );
    }
    // Sunucu addaki küfrü yıldızlar; kaydedilen hâli döner.
    final row = await _db
        .from('profiles')
        .update({'display_name': name})
        .eq('id', _requirePlayerId())
        .select('display_name')
        .single();
    return row['display_name'] as String;
  }

  Future<void> signOut() => _db.auth.signOut();

  /// Hesabı ve bütün oyun verisini sunucudan kalıcı olarak siler
  /// (`account-delete` Edge Function), sonra bu cihazdaki oturumu kapatır.
  Future<void> deleteAccount() async {
    await _db.functions.invoke('account-delete');
    // Sunucudaki kullanıcı artık yok; yalnız cihazdaki oturum temizlenir.
    await _db.auth.signOut(scope: SignOutScope.local);
  }

  String _requirePlayerId() {
    final id = playerId;
    if (id == null) throw StateError('Oturum yok');
    return id;
  }

  @visibleForTesting
  static String randomNonceForTest() => _randomNonce();
}
