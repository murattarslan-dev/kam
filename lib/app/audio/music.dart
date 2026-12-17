import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Oyundaki müzik parçaları. Hepsi 30 sn'lik dikişsiz döngü: son örnek
/// doğrudan ilk örneğe akar. Ana menü gerçek CC0 kayıtlarla kuruldu
/// (Freesound: gırtlak, kam davulu, at nalı, komus); kaynaklar proje
/// dosyalarında muzik/kaynaklar.md.
///
/// OGG Vorbis: MP3'ün baş/son dolgusu döngüde boşluk bırakır. iOS OGG
/// çalmaz; iOS derlemesi geldiğinde bu parçalar için iOS'a uygun biçim
/// (ör. FLAC/CAF) eklenmeli.
enum MusicTrack {
  mainMenu('assets/audio/music/ana_menu.ogg');

  const MusicTrack(this.asset);
  final String asset;
}

/// Tek müzik çalar: seçili parçayı döngüde çalar.
///
/// Çalma koşulu: müzik ayarı açık, bir parça seçili, üstte müziği susturan
/// bir ekran yok ([suspend]/[resume]) ve uygulama ön planda.
class Music extends ChangeNotifier with WidgetsBindingObserver {
  Music._();

  static final instance = Music._();

  static const _enabledKey = 'musicEnabled';
  static const _volume = 0.6;

  final AudioPlayer _player = AudioPlayer();
  bool _enabled = true;
  MusicTrack? _track;
  int _suspended = 0;
  bool _foreground = true;

  bool get enabled => _enabled;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? true;
    WidgetsBinding.instance.addObserver(this);
    await _player.setLoopMode(LoopMode.one);
    await _player.setVolume(_volume);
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

  /// Tarayıcılar ilk dokunuştan önce sesi engeller; dokunuşta yeniden dener.
  void unlock() => _sync();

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
