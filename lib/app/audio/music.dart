import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_backend.dart';

/// Oyundaki müzik parçaları. Hepsi ~30 sn'lik dikişsiz döngü: son örnek
/// doğrudan ilk örneğe akar. Gerçek CC0 kayıtlar (Freesound: gırtlak, kam
/// davulu, at nalı, komus...) ve ACE-Step 1.5 (MIT) ile üretilmiş dombra;
/// kaynaklar proje dosyalarında muzik/kaynaklar.md.
///
/// Hikaye sahneleri parçayı YAML'daki `music:` adıyla seçer ([key]).
///
/// OGG Vorbis: MP3'ün baş/son dolgusu döngüde boşluk bırakır. iOS OGG
/// çalmaz; iOS derlemesi geldiğinde bu parçalar için iOS'a uygun biçim
/// (ör. FLAC/CAF) eklenmeli.
enum MusicTrack {
  mainMenu('ana_menu'),
  calm('sakin'),
  happy('mutlu'),
  tense('gergin'),
  sad('kederli'),
  epic('destansi'),
  mystic('gizemli');

  const MusicTrack(this.key);

  /// Dosya adı ve hikaye YAML'ındaki adı.
  final String key;

  String get asset => 'assets/audio/music/$key.ogg';

  /// YAML adından parça; bilinmiyorsa null.
  static MusicTrack? byKey(String key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// Tek müzik çalar: seçili parçayı döngüde çalar.
///
/// Oyun müziğidir, medya çalar değil: sistem medya bildirimi, kilit ekranı
/// ya da denetim merkezi denetimi göstermez ([MusicBackend]).
///
/// Çalma koşulu: müzik ayarı açık, bir parça seçili, üstte müziği susturan
/// bir ekran yok ([suspend]/[resume]) ve uygulama ön planda.
class Music extends ChangeNotifier with WidgetsBindingObserver {
  Music._();

  static final instance = Music._();

  static const _enabledKey = 'musicEnabled';
  static const _levelKey = 'musicLevel';

  /// Tam düzeydeki ses yüksekliği; ayarlardaki düzey bununla çarpılır.
  /// Parçalar -16 LUFS'a eşitlendi (17 Ara); bu çarpanla müzik ~-20 LUFS
  /// çalar, savaş efektleri (-14..-18 LUFS) onun üstünde duyulur.
  static const _volume = 0.6;

  final MusicBackend _player = MusicBackend();
  bool _enabled = true;
  double _level = 1;
  MusicTrack? _track;
  int _suspended = 0;
  bool _foreground = true;

  bool get enabled => _enabled;

  /// Ayarlardaki ses düzeyi (0-1).
  double get level => _level;

  /// Seçili parça (null: sessiz).
  MusicTrack? get track => _track;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? true;
    _level = (prefs.getDouble(_levelKey) ?? 1).clamp(0.0, 1.0);
    WidgetsBinding.instance.addObserver(this);
    await _player.init(_volume * _level);
  }

  /// [track]'i seçer ve koşullar uygunsa çalar.
  Future<void> play(MusicTrack track) async {
    if (_track != track) {
      _track = track;
      try {
        await _player.setAsset(track.asset);
      } catch (e) {
        debugPrint('Müzik yüklenemedi (${track.asset}): $e');
        _track = null;
        return;
      }
    }
    _sync();
  }

  /// [track] null ise müziği keser (sessiz sahne), değilse [play].
  Future<void> playOrSilence(MusicTrack? track) async {
    if (track != null) return play(track);
    _track = null;
    _sync();
  }

  /// Müziği geçici susturur (hikaye, savaş). Her [suspend] bir [resume] ister.
  void suspend() {
    _suspended++;
    _sync();
  }

  void resume() {
    if (_suspended > 0) _suspended--;
    _sync();
  }

  /// [suspend] ile açıp kapanınca [resume] eden yardımcı.
  Future<T> whileSuspended<T>(Future<T> Function() body) async {
    suspend();
    try {
      return await body();
    } finally {
      resume();
    }
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    _sync();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  /// Ses düzeyini anında uygular; [save] ise telefona yazar (kaydırırken
  /// her adımda yazmamak için bırakınca kaydedilir).
  Future<void> setLevel(double value, {bool save = true}) async {
    _level = value.clamp(0.0, 1.0);
    notifyListeners();
    _player.setVolume(_volume * _level);
    if (!save) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_levelKey, _level);
  }

  /// Tarayıcılar ilk dokunuştan önce sesi engeller; dokunuşta yeniden dener.
  void unlock() {
    _player.unlock();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    final should = _enabled && _track != null && _suspended == 0 && _foreground;
    if (should && !_player.playing) {
      // play() çalma bitene dek tamamlanmaz; beklenmez. Tarayıcı reddederse
      // playing'i geri al ki sonraki dokunuşta yeniden denensin.
      unawaited(
        _player.play().catchError((Object e) {
          debugPrint('Müzik başlatılamadı: $e');
          unawaited(_player.pause());
        }),
      );
    } else if (!should && _player.playing) {
      unawaited(_player.pause());
    }
  }
}
