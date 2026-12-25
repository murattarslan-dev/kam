import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'game_player.dart';

/// Telefon: just_audio (Android ExoPlayer, iOS AVPlayer). MediaSession ya da
/// Now Playing bilgisi kurulmaz, ses odağı istenmez ([gamePlayer]); bu yüzden
/// bildirimde, kilit ekranında ya da denetim merkezinde müzik görünmez.
///
/// Parçalar arası yumuşak geçiş için iki oynatıcı sırayla kullanılır: yeni
/// parça diğerinde sessiz başlar, sesler [fade] boyunca yer değiştirir.
class MusicBackend {
  final List<AudioPlayer> _players = [gamePlayer(), gamePlayer()];
  int _cur = 0;
  bool _playing = false;
  double _volume = 1;
  Timer? _fadeTimer;
  AudioPlayer? _fadingOut;
  Future<void> _queue = Future.value();
  String? _wanted;

  AudioPlayer get _player => _players[_cur];

  bool get playing => _playing;

  Future<void> init(double volume) async {
    _volume = volume;
    for (final p in _players) {
      await p.setLoopMode(LoopMode.one);
    }
    await _player.setVolume(volume);
  }

  void setVolume(double volume) {
    _volume = volume;
    if (_fadeTimer == null) unawaited(_player.setVolume(volume));
  }

  /// [asset]'i seçer. Çalarken [fade] varsa eski parçadan yumuşak geçer,
  /// yoksa doğrudan yükler.
  ///
  /// Geçişler sırayla yapılır ve arada daha yeni bir parça istendiyse eskisi
  /// atlanır; üst üste gelen istekler iki oynatıcıyı birlikte çaldırmasın.
  Future<void> setAsset(String asset, {Duration fade = Duration.zero}) {
    _wanted = asset;
    final f = _queue.then((_) {
      if (_wanted == asset) return _switch(asset, fade);
    });
    _queue = f.catchError((Object _) {});
    return f;
  }

  Future<void> _switch(String asset, Duration fade) async {
    _finishFade();
    if (!_playing || fade == Duration.zero || _player.audioSource == null) {
      await _player.setAsset(asset);
      return;
    }
    final old = _player;
    _cur = 1 - _cur;
    final next = _player;
    await next.setVolume(0);
    await next.setAsset(asset);
    if (!_playing) {
      // Yüklenirken durduruldu: eskisini bırak, yenisi tam seste beklesin.
      await old.stop();
      await next.setVolume(_volume);
      return;
    }
    unawaited(next.play());
    _fadingOut = old;
    const steps = 30;
    var i = 0;
    _fadeTimer = Timer.periodic(fade ~/ steps, (_) {
      i++;
      final t = i / steps;
      unawaited(old.setVolume(_volume * (1 - t)));
      unawaited(next.setVolume(_volume * t));
      if (i >= steps) _finishFade();
    });
  }

  /// Süren geçişi hemen bitirir: eski parça durur, yenisi tam seste.
  void _finishFade() {
    _fadeTimer?.cancel();
    _fadeTimer = null;
    final old = _fadingOut;
    _fadingOut = null;
    if (old != null) unawaited(old.stop());
    unawaited(_player.setVolume(_volume));
  }

  /// Çalma bitene dek tamamlanmaz; beklenmemeli.
  Future<void> play() {
    _playing = true;
    return _player.play();
  }

  Future<void> pause() async {
    _playing = false;
    _finishFade();
    await _player.pause();
  }

  void unlock() {}
}
