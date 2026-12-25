import 'dart:async';

import 'package:flutter/foundation.dart';

import 'other_audio_backend.dart';

/// Telefonda başka bir uygulama müzik çalıyor mu?
///
/// Çalıyorsa oyunun müziği susar, oyuncununki sürer; efektler onun üstüne
/// çalar (testçi geri bildirimi, 25 Ara).
class OtherAudio extends ChangeNotifier {
  OtherAudio({OtherAudioBackend? backend})
    : _backend = backend ?? OtherAudioBackend();

  static final instance = OtherAudio();

  /// Başka müzik durunca beklenen süre: şarkılar arasındaki kısa boşlukta
  /// oyunun müziği girip çıkmasın.
  static const quiet = Duration(seconds: 2);

  final OtherAudioBackend _backend;
  bool _playing = false;
  Timer? _quietTimer;

  bool get playing => _playing;

  /// Ses oturumunu kurar; ilk oynatıcı çalmadan önce beklenmeli.
  Future<void> load() async {
    try {
      await _backend.init(_update);
    } catch (e) {
      debugPrint('Ses oturumu kurulamadı: $e');
    }
    await refresh();
  }

  /// Durumu yeniden sorar (uygulama öne gelince).
  Future<void> refresh() async {
    try {
      _update(await _backend.check());
    } catch (e) {
      debugPrint('Telefonda çalan ses okunamadı: $e');
    }
  }

  void _update(bool playing) {
    if (playing) {
      _quietTimer?.cancel();
      _quietTimer = null;
      _set(true);
    } else if (_playing) {
      _quietTimer ??= Timer(quiet, () {
        _quietTimer = null;
        _set(false);
      });
    }
  }

  void _set(bool value) {
    if (_playing == value) return;
    _playing = value;
    notifyListeners();
  }
}
