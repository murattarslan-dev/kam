import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Oyundaki ses efektleri.
///
/// Kayıtlar Freesound'daki CC0 (kamu malı) seslerden kesildi ve eşit
/// yüksekliğe getirildi (üretim: /mnt/project-files/ses/uretim/build.py).
/// MP3: Android, iOS ve web'in hepsinde çalar; kısa seslerde MP3'ün baş
/// dolgusu (~25 ms) fark edilmez.
enum SfxSound {
  tiklama('tiklama', 0.7),
  uyari('uyari'),
  parsomenAc('parsomen_ac'),
  sayfaGecis('sayfa_gecis', 0.8),
  kartSec('kart_sec'),
  saldiriIsirik('saldiri_isirik'),
  saldiriSihir('saldiri_sihir'),
  saldiriAtes('saldiri_ates'),
  saldiriTas('saldiri_tas'),
  saldiriSopa('saldiri_sopa'),
  darbe('darbe'),
  toz('toz'),
  bozkurtUluma('bozkurt_uluma'),
  bozkurtHirlama('bozkurt_hirlama');

  const SfxSound(this.file, [this.volume = 1.0]);

  final String file;
  final double volume;

  String get asset => 'assets/audio/sfx/$file.mp3';
}

/// Ses efekti çalar. Her ses için bir oynatıcı ilk çalışta hazırlanır ve
/// sonra baştan çalınır; aynı ses üst üste gelirse öncekini keser.
class Sfx extends ChangeNotifier {
  Sfx._();

  static final instance = Sfx._();

  static const _enabledKey = 'sfxEnabled';
  static const _levelKey = 'sfxLevel';

  /// Tüm efektlerin ortak yüksekliği (müzik 0,6 ile çalar). Dosyalar
  /// eşitlendi (17 Ara): savaş/yaratık sesleri ~-14 LUFS, arayüz sesleri
  /// (tıklama, sayfa, kart, parşömen, uyarı) ~-19 LUFS, tepe -1,5 dBTP.
  static const _masterVolume = 0.9;

  final Map<SfxSound, AudioPlayer> _players = {};
  final Map<SfxSound, Future<bool>> _loading = {};
  bool _enabled = true;
  double _level = 1;

  bool get enabled => _enabled;

  /// Ayarlardaki ses düzeyi (0-1).
  double get level => _level;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? true;
    _level = (prefs.getDouble(_levelKey) ?? 1).clamp(0.0, 1.0);
    // Sık çalan arayüz seslerini önceden hazırla ki ilk dokunuşta gecikmesin.
    for (final s in const [
      SfxSound.tiklama,
      SfxSound.sayfaGecis,
      SfxSound.kartSec,
    ]) {
      unawaited(_prepare(s));
    }
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  /// Ses düzeyini hazır çalıcılara uygular; [save] ise telefona yazar.
  Future<void> setLevel(double value, {bool save = true}) async {
    _level = value.clamp(0.0, 1.0);
    notifyListeners();
    for (final e in _players.entries) {
      unawaited(e.value.setVolume(_volumeOf(e.key)));
    }
    if (!save) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_levelKey, _level);
  }

  double _volumeOf(SfxSound s) => s.volume * _masterVolume * _level;

  /// Son çalma isteğinin sayacı; ortak tıklama sesi, öğe kendi sesini
  /// çaldıysa ikinci kez çalmamak için bakar (bkz. TapSounds).
  int get lastPlayed => _lastPlayed;
  int _lastPlayed = 0;

  /// [sound]'u çalar; ayar kapalıysa ya da ses yüklenemezse sessizce geçer.
  void play(SfxSound sound) {
    _lastPlayed++;
    if (!_enabled) return;
    unawaited(_play(sound));
  }

  /// [sounds]'u sırayla, aralarında [gap] bırakarak çalar.
  void playAll(
    Iterable<SfxSound> sounds, {
    Duration gap = const Duration(milliseconds: 140),
  }) {
    var delay = Duration.zero;
    for (final s in sounds) {
      if (delay == Duration.zero) {
        play(s);
      } else {
        Timer(delay, () => play(s));
      }
      delay += gap;
    }
  }

  Future<bool> _prepare(SfxSound sound) {
    return _loading[sound] ??= () async {
      final player = AudioPlayer();
      try {
        await player.setAsset(sound.asset);
        await player.setVolume(_volumeOf(sound));
        _players[sound] = player;
        return true;
      } catch (e) {
        debugPrint('Ses efekti yüklenemedi (${sound.asset}): $e');
        unawaited(player.dispose());
        return false;
      }
    }();
  }

  Future<void> _play(SfxSound sound) async {
    if (!await _prepare(sound)) return;
    final player = _players[sound]!;
    try {
      await player.seek(Duration.zero);
      // play() ses bitene dek tamamlanmaz; beklenmez. Tarayıcı ilk
      // dokunuştan önce reddedebilir, sorun değil.
      unawaited(
        player.play().catchError((Object e) {
          debugPrint('Ses efekti çalınamadı (${sound.file}): $e');
        }),
      );
    } catch (e) {
      debugPrint('Ses efekti çalınamadı (${sound.file}): $e');
    }
  }
}
