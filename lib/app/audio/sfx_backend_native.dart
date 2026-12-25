import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'game_player.dart';

/// Telefon: her ses için bir just_audio oynatıcısı. Aynı ses yeniden
/// çalınınca önceki kesilip baştan çalar, üst üste binmez (Murat 17 Ara).
/// Farklı seslerin oynatıcıları ayrı olduğundan birlikte çalabilirler.
///
/// Not: just_audio'da ses bitince `playing` true kalır (durum "completed");
/// o hâlde yalnız seek(0)+play() bazı platformlarda yeniden çalmaz. Bu
/// yüzden her çalıştan önce oynatıcı durdurulup başa sarılır.
class SfxBackend {
  static const _poolSize = 1;

  final Map<String, List<AudioPlayer>> _pools = {};
  final Map<String, int> _next = {};

  Future<bool> prepare(String asset) async {
    if (_pools.containsKey(asset)) return true;
    final pool = <AudioPlayer>[];
    try {
      for (var i = 0; i < _poolSize; i++) {
        final p = gamePlayer();
        pool.add(p);
        await p.setAsset(asset);
      }
      _pools[asset] = pool;
      return true;
    } catch (_) {
      for (final p in pool) {
        unawaited(p.dispose());
      }
      rethrow;
    }
  }

  Future<void> play(String asset, double volume) async {
    final pool = _pools[asset];
    if (pool == null) return;
    final i = _next[asset] ?? 0;
    _next[asset] = (i + 1) % pool.length;
    final p = pool[i];
    await p.pause();
    await p.seek(Duration.zero);
    await p.setVolume(volume);
    // play() ses bitene dek tamamlanmaz; beklenmez.
    unawaited(p.play());
  }

  void unlock() {}
}
