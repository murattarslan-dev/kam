import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kam_account/kam_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException;

import 'audio/music.dart';
import 'audio/sfx.dart';
import 'server/game_server.dart';

enum BootStep { assets, connecting, signingIn, loadingProfile, ready, failed }

enum BootError { notConfigured, offline, signInDisabled, unknown }

/// Uygulama oturumu: açılış adımları, hesap, oyuncu adı ve dil.
///
/// Tek örnek; ekranlar [AppScope] üzerinden ulaşır.
class AppSession extends ChangeNotifier {
  AppSession({AccountConfig? config})
    : _config = config ?? AccountConfig.fromEnvironment();

  final AccountConfig _config;

  BootStep step = BootStep.assets;
  BootError? error;
  AccountService? account;
  String displayName = '';

  /// Değerli materyaller (ekonomi kararlarından; sunucu bağlanınca dolacak):
  /// Yada Taşı ekipman kademe geçişinde, Bitig araştırmada harcanır.
  int yada = 0;
  int bitig = 0;

  int heroCount = 0;

  Locale? locale;

  bool get isGuest => account?.isGuest ?? true;
  Set<LinkProvider> get linkedProviders => account?.linkedProviders ?? const {};

  /// Google bağlama yalnız istemci kimliği verildiyse açık. Web'de
  /// google_sign_in `authenticate()` desteklenmez; web yalnız test için.
  bool get canLinkGoogle => !kIsWeb && _config.googleWebClientId.isNotEmpty;

  /// Apple bağlama yalnız iOS'ta (Android'de web akışı ayrı ayar ister).
  bool get canLinkApple =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static const _localeKey = 'locale';

  /// Ayarlar (dil, ses) sunucuda; açılışta oyuncu verisiyle gelir. Ondan
  /// önce cihaz dili kullanılır.
  Future<void> loadSettings() async {}

  void _applyServerSettings() {
    final code = GameServer.instance.setting(_localeKey);
    if (code is String && code.isNotEmpty) locale = Locale(code);
    Music.instance.applyServerSettings();
    Sfx.instance.applyServerSettings();
  }

  Future<void> setLocale(Locale value) async {
    locale = value;
    notifyListeners();
    await GameServer.instance.saveSetting(_localeKey, value.languageCode);
  }

  /// Oyuncu verisini sunucudan okur (telefonda veri tutulmaz).
  Future<void> _loadGame(AccountService acc) async {
    GameServer.instance.reset();
    await GameServer.instance
        .attach(SupabaseGameBackend(acc.client))
        .timeout(const Duration(seconds: 20));
    _applyServerSettings();
  }

  /// Açılış: görseller, sunucu, hesap, profil. Hata olursa [BootStep.failed]
  /// ve [error] dolar; [start] yeniden çağrılabilir.
  Future<void> start() async {
    error = null;
    _set(BootStep.assets);

    if (_config.supabaseUrl.isEmpty || _config.supabasePublishableKey.isEmpty) {
      return _fail(BootError.notConfigured);
    }
    try {
      _set(BootStep.connecting);
      account ??= await AccountService.init(
        _config,
      ).timeout(const Duration(seconds: 15));
      final acc = account!;
      if (!acc.clock.isSynced) await acc.clock.sync();

      _set(BootStep.signingIn);
      await acc.ensureSignedIn().timeout(const Duration(seconds: 15));

      _set(BootStep.loadingProfile);
      displayName = await acc.fetchDisplayName().timeout(
        const Duration(seconds: 15),
      );
      heroCount = await _fetchHeroCount(acc);
      await _loadGame(acc);
      _set(BootStep.ready);
    } on SocketException {
      _fail(BootError.offline);
    } on TimeoutException {
      _fail(BootError.offline);
    } on AuthException catch (e) {
      debugPrint('Giriş hatası: ${e.code} ${e.message}');
      _fail(
        e.code == 'anonymous_provider_disabled'
            ? BootError.signInDisabled
            : e is AuthRetryableFetchException
            ? BootError.offline
            : BootError.unknown,
      );
    } catch (e, st) {
      debugPrint('Açılış hatası: $e\n$st');
      final text = e.toString().toLowerCase();
      _fail(
        text.contains('socket') ||
                text.contains('network') ||
                text.contains('failed host lookup') ||
                text.contains('clientexception')
            ? BootError.offline
            : BootError.unknown,
      );
    }
  }

  Future<int> _fetchHeroCount(AccountService acc) async {
    try {
      final rows = await acc.client
          .from('player_heroes')
          .select('hero_code')
          .eq('player_id', acc.playerId!);
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> rename(String input) async {
    final acc = account;
    if (acc == null) return;
    displayName = await acc.rename(input);
    notifyListeners();
  }

  /// Hesabı Google/Apple'a bağlar. Hesap başka bir oyuna aitse
  /// [confirmSwitch] sorulur; evet derse o hesaba geçilir ve profil
  /// yeniden yüklenir.
  Future<LinkResult> link(
    LinkProvider provider,
    Future<bool> Function() confirmSwitch,
  ) async {
    final acc = account!;
    final result = await acc.link(provider);
    if (result is AlreadyLinkedElsewhere && await confirmSwitch()) {
      await acc.switchTo(result.credential);
      displayName = await acc.fetchDisplayName();
      heroCount = await _fetchHeroCount(acc);
      await _loadGame(acc);
    }
    notifyListeners();
    return result;
  }

  /// Hesabı kalıcı olarak siler. Ardından açılış ekranı [start] ile yeni
  /// bir hesap açar.
  Future<void> deleteAccount() async {
    await account!.deleteAccount();
    GameServer.instance.reset();
    displayName = '';
    heroCount = 0;
  }

  void _set(BootStep s) {
    step = s;
    notifyListeners();
  }

  void _fail(BootError e) {
    error = e;
    step = BootStep.failed;
    notifyListeners();
  }
}

/// Oturumu ağaca verir.
class AppScope extends InheritedNotifier<AppSession> {
  const AppScope({super.key, required AppSession session, required super.child})
    : super(notifier: session);

  static AppSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppSession read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
