import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'music_backend.dart';
import 'sfx.dart';

/// Hikaye sahnelerinin ortam sesleri (orman, dere, ocak, rüzgâr...).
///
/// Müzikle birlikte, onun altında döngüde çalar. Kayıtlar Freesound CC0
/// (kaynaklar tool/sfx/kaynaklar.json), dikişsiz döngü olarak kesildi ve
/// ~-24 LUFS'a eşitlendi; müziğin altında kalır, efektler üstte duyulur.
///
/// Hikaye YAML'ında sahnenin `ambience:` adıyla seçilir ([key]).
/// OGG Vorbis (müzik gibi; iOS derlemesinde ayrı biçim gerekecek).
enum AmbienceTrack {
  forestMorning('orman_sabah'),
  stream('dere'),
  hearth('ocak'),
  nightForest('gece_orman'),
  wind('ruzgar'),
  cauldron('kazan'),
  horses('atlar'),
  tamag('tamag'),
  fire('yangin');

  const AmbienceTrack(this.key);

  final String key;

  String get asset => 'assets/audio/ambience/$key.ogg';

  static AmbienceTrack? byKey(String key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// Tek ortam sesi çalar. Ses efekti ayarına bağlıdır: efektler kapalıysa
/// susar, efekt düzeyiyle kısılır.
class Ambience with WidgetsBindingObserver {
  Ambience._();

  static final instance = Ambience._();

  /// Tam düzeydeki yükseklik (efektler 0,9, müzik 0,6 ile çalar).
  static const _volume = 0.7;
  static const _fade = Duration(milliseconds: 1200);

  MusicBackend? _backend;
  AmbienceTrack? _track;
  int _suspended = 0;
  bool _foreground = true;

  MusicBackend get _player {
    var p = _backend;
    if (p == null) {
      p = _backend = MusicBackend();
      unawaited(p.init(_currentVolume));
      Sfx.instance.addListener(_onSettings);
      WidgetsBinding.instance.addObserver(this);
    }
    return p;
  }

  double get _currentVolume => _volume * Sfx.instance.level;

  AmbienceTrack? get track => _track;

  /// [track]'i döngüde çalar; null ise susar.
  Future<void> play(AmbienceTrack? track) async {
    if (track == _track) return;
    _track = track;
    if (track == null) {
      _sync();
      return;
    }
    try {
      await _player.setAsset(track.asset, fade: _fade);
    } catch (e) {
      debugPrint('Ortam sesi yüklenemedi (${track.asset}): $e');
      if (_track == track) _track = null;
      return;
    }
    _sync();
  }

  /// Geçici susturur (hikaye savaşı). Her [suspend] bir [resume] ister.
  void suspend() {
    _suspended++;
    _sync();
  }

  void resume() {
    if (_suspended > 0) _suspended--;
    _sync();
  }

  void _onSettings() {
    _backend?.setVolume(_currentVolume);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    final p = _backend;
    if (p == null) return;
    final should =
        Sfx.instance.enabled &&
        _track != null &&
        _suspended == 0 &&
        _foreground;
    if (should && !p.playing) {
      unawaited(
        p.play().catchError((Object e) {
          debugPrint('Ortam sesi başlatılamadı: $e');
          unawaited(p.pause());
        }),
      );
    } else if (!should && p.playing) {
      unawaited(p.pause());
    }
  }

  /// Tarayıcı ilk dokunuştan önce sesi açmaz; dokunuşta yeniden dener.
  void unlock() {
    _backend?.unlock();
    _sync();
  }
}
