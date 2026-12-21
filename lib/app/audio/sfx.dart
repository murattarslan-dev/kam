import 'dart:async';

import 'package:flutter/foundation.dart';

import '../server/game_server.dart';
import 'sfx_backend.dart';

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
  bozkurtHirlama('bozkurt_hirlama'),

  // Savaş vuruşları ve etkileri (21 Ara, tool/sfx/savas.py).
  vurus('vurus'),
  vurusKritik('vurus_kritik'),
  kan('kan', 0.8),
  iska('iska'),
  olum('olum'),
  iyilesme('iyilesme'),
  zehir('zehir'),
  yanma('yanma'),
  guc('guc'),

  // Hikaye satır sesleri (YAML'da `sfx:` dosya adıyla).
  kalpAtisi('kalp_atisi'),
  yilanTislama('yilan_tislama'),
  kilicCekme('kilic_cekme'),
  baykus('baykus'),
  oksuruk('oksuruk'),

  // Birinci Sezon (tool/sfx/s1.py).
  akce('akce'),
  zincirKirilma('zincir_kirilma'),
  suDamlasi('su_damlasi'),
  deprem('deprem'),
  tasKapi('tas_kapi'),
  kanatCirpma('kanat_cirpma'),
  devBogurme('dev_bogurme'),
  ejderhaKukreme('ejderha_kukreme'),
  civcivCigligi('civciv_cigligi'),
  kamDavulu('kam_davulu'),
  kahkaha('kahkaha'),

  // İkinci Sezon (21 Ara, tool/sfx/s2.py).
  fisilti('fisilti'),
  albasti('albasti'),
  tasCatlama('tas_catlama'),
  budama('budama'),

  // Üçüncü Sezon (21 Ara, tool/sfx/s3.py).
  kervan('kervan'),
  atNali('at_nali'),
  kisneme('kisneme'),
  capa('capa'),
  koruk('koruk');

  const SfxSound(this.file, [this.volume = 1.0]);

  final String file;
  final double volume;

  String get asset => 'assets/audio/sfx/$file.mp3';

  /// Dosya adından ses (hikaye YAML'ı); bilinmiyorsa null.
  static SfxSound? byFile(String file) {
    for (final s in values) {
      if (s.file == file) return s;
    }
    return null;
  }
}

/// Ses efekti çalar. Her ses ilk çalışta hazırlanır (telefonda oynatıcı
/// havuzu, web'de çözülmüş Web Audio tamponu) ve her istekte baştan çalar;
/// aynı ses üst üste gelirse öncekini keser (Murat 17 Ara).
class Sfx extends ChangeNotifier {
  Sfx._();

  static final instance = Sfx._();

  static const _enabledKey = 'sfxEnabled';
  static const _levelKey = 'sfxLevel';

  /// Tüm efektlerin ortak yüksekliği (müzik 0,6 ile çalar). Dosyalar
  /// eşitlendi (17 Ara): savaş/yaratık sesleri ~-14 LUFS, arayüz sesleri
  /// (tıklama, sayfa, kart, parşömen, uyarı) ~-19 LUFS, tepe -1,5 dBTP.
  static const _masterVolume = 0.9;

  final SfxBackend _backend = SfxBackend();
  final Map<SfxSound, Future<bool>> _loading = {};
  bool _enabled = true;
  double _level = 1;

  bool get enabled => _enabled;

  /// Ayarlardaki ses düzeyi (0-1).
  double get level => _level;

  Future<void> load() async {
    // Sık çalan arayüz seslerini önceden hazırla ki ilk dokunuşta gecikmesin.
    for (final s in const [
      SfxSound.tiklama,
      SfxSound.sayfaGecis,
      SfxSound.kartSec,
    ]) {
      unawaited(_prepare(s));
    }
  }

  /// Sunucudaki oyuncu ayarlarını uygular (açılışta veri gelince).
  void applyServerSettings() {
    final s = GameServer.instance;
    _enabled = s.setting(_enabledKey) as bool? ?? true;
    _level = ((s.setting(_levelKey) as num?)?.toDouble() ?? 1).clamp(0.0, 1.0);
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    await GameServer.instance.saveSetting(_enabledKey, value);
  }

  /// Ses düzeyi sonraki çalışlardan itibaren geçerli; [save] ise telefona
  /// yazar.
  Future<void> setLevel(double value, {bool save = true}) async {
    _level = value.clamp(0.0, 1.0);
    notifyListeners();
    if (!save) return;
    await GameServer.instance.saveSetting(_levelKey, _level);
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
      try {
        return await _backend.prepare(sound.asset);
      } catch (e) {
        debugPrint('Ses efekti yüklenemedi (${sound.asset}): $e');
        return false;
      }
    }();
  }

  Future<void> _play(SfxSound sound) async {
    if (!await _prepare(sound)) return;
    try {
      await _backend.play(sound.asset, _volumeOf(sound));
    } catch (e) {
      debugPrint('Ses efekti çalınamadı (${sound.file}): $e');
    }
  }

  /// Tarayıcı ilk dokunuştan önce sesi açmaz; dokunuşta bağlamı açar.
  void unlock() => _backend.unlock();
}
