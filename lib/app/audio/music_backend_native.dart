import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Telefon: just_audio (Android ExoPlayer, iOS AVPlayer). MediaSession ya da
/// Now Playing bilgisi kurulmaz, ses odağı istenmez; bu yüzden bildirimde,
/// kilit ekranında ya da denetim merkezinde müzik görünmez.
class MusicBackend {
  final AudioPlayer _player = AudioPlayer();

  bool get playing => _player.playing;

  Future<void> init(double volume) async {
    await _player.setLoopMode(LoopMode.one);
    await _player.setVolume(volume);
  }

  void setVolume(double volume) => unawaited(_player.setVolume(volume));

  Future<void> setAsset(String asset) => _player.setAsset(asset);

  /// Çalma bitene dek tamamlanmaz; beklenmemeli.
  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  void unlock() {}
}
