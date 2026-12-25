import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../server/game_server.dart';
import 'music_backend.dart';
import 'other_audio.dart';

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
  /// Ana menü: Murat'ın Gemini'de ürettiği parçadan 78,5 sn döngü
  /// (110 BPM, 36 ölçü; 21 Ara).
  mainMenu('ana_menu'),

  /// Sakin, mutlu, destansı: Murat'ın Gemini parçalarından döngüler (21 Ara).
  /// Sakin 94,5 sn ~122 BPM; destansı 33,3 sn 144 BPM (güçlü iki bölüm
  /// birleştirildi); mutlu 20 sn 144 BPM (destansı parçanın 1:42-2:02'si).
  calm('sakin'),
  happy('mutlu'),
  tense('gergin'),
  sad('kederli'),
  epic('destansi'),
  mystic('gizemli'),

  /// Birinci Sezon (Murat'ın Gemini'de ürettiği parçalardan döngü, 20 Ara):
  /// Tamag 108 BPM 40 ölçü, Erlik 123 BPM 48 ölçü.
  tamag('tamag'),
  erlik('erlik'),

  /// İkinci ve Üçüncü Sezon temaları (Murat'ın Gemini parçalarından tam ölçülü
  /// döngü, 21 Ara): Al Karısı 96 BPM, Ülgen 80, Ergenekon 110, Kayra 85, Veda 104.
  albasti('albasti'),
  ulgen('ulgen'),
  ergenekon('ergenekon'),
  kayra('kayra'),
  veda('veda'),

  /// Savaş içi: Er Turan tarzı epik, 140 BPM dombra + kös/kam davulu/at nalı.
  battle('savas');

  const MusicTrack(this.key);

  /// Dosya adı ve hikaye YAML'ındaki adı.
  final String key;

  /// Gergin sahneler Al Karısı döngüsünü çalar (Murat 21 Ara); YAML'daki
  /// `music: gergin` adı aynen kalır, ikinci kopya dosya tutulmaz.
  String get asset =>
      'assets/audio/music/${this == tense ? albasti.key : key}.ogg';

  /// Ana menüde çalan parçalar ([Music.playMenu]). Murat 21 Ara: tüm
  /// sekme ve ekranlarda, aksi belirtilmedikçe yalnız ana menü müziği.
  /// Birden çok parça yazılırsa sırayla rastgele döner.
  static const menu = [mainMenu];

  /// Savaş müzikleri sırayla döner: her yeni savaş bir sonrakini çalar
  /// (Murat 20 Ara kart). Hikayede boss savaşı kendi parçasını seçer.
  static const battleRotation = [battle, tamag, erlik];
  static int _battleTurn = 0;
  static MusicTrack nextBattle() =>
      battleRotation[_battleTurn++ % battleRotation.length];

  /// Savaş hazırlığı (takım seçimi): Tamag (Murat 20 Ara kart).
  static const prep = tamag;

  /// YAML adından parça; bilinmiyorsa null.
  static MusicTrack? byKey(String key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// Ne çaldığı: tek parça ya da ana menü listesi; [Music.restore] ile geri
/// getirilir (hikaye/savaş kapanınca önceki müzik dönsün diye).
class MusicState {
  const MusicState._(this.track, this.menu);

  final MusicTrack? track;
  final bool menu;
}

/// Tek müzik çalar: seçili parçayı döngüde çalar. Parça değişince eskisinden
/// yumuşak geçer ([_fade]).
///
/// Oyun müziğidir, medya çalar değil: sistem medya bildirimi, kilit ekranı
/// ya da denetim merkezi denetimi göstermez ([MusicBackend]).
///
/// Çalma koşulu: müzik ayarı açık, bir parça seçili, üstte müziği susturan
/// bir ekran yok ([suspend]/[resume]), uygulama ön planda ve telefonda başka
/// bir uygulama müzik çalmıyor ([OtherAudio]).
class Music extends ChangeNotifier with WidgetsBindingObserver {
  Music._();

  static final instance = Music._();

  static const _enabledKey = 'musicEnabled';
  static const _levelKey = 'musicLevel';

  /// Tam düzeydeki ses yüksekliği; ayarlardaki düzey bununla çarpılır.
  /// Parçalar -16 LUFS'a eşitlendi (17 Ara); bu çarpanla müzik ~-20 LUFS
  /// çalar, savaş efektleri (-14..-18 LUFS) onun üstünde duyulur.
  static const _volume = 0.6;

  /// Parça değişimindeki yumuşak geçiş süresi.
  static const _fade = Duration(milliseconds: 1500);

  /// Ana menü listesinde bir parçanın çalma süresi (~2 tur), sonra başkası.
  static const _menuTurn = Duration(seconds: 60);

  final MusicBackend _player = MusicBackend();
  bool _enabled = true;
  double _level = 1;
  MusicTrack? _track;
  int _suspended = 0;
  bool _foreground = true;
  bool _menu = false;
  Timer? _menuTimer;
  Duration _menuPlayed = Duration.zero;
  final _random = Random();

  bool get enabled => _enabled;

  /// Ayarlardaki ses düzeyi (0-1).
  double get level => _level;

  /// Seçili parça (null: sessiz).
  MusicTrack? get track => _track;

  /// Şu an ne çalıyor; [restore] ile geri getirilir.
  MusicState get state => MusicState._(_track, _menu);

  Future<void> restore(MusicState state) =>
      state.menu ? playMenu() : playOrSilence(state.track);

  Future<void> load() async {
    WidgetsBinding.instance.addObserver(this);
    OtherAudio.instance.addListener(_sync);
    await OtherAudio.instance.load();
    await _player.init(_volume * _level);
  }

  /// [track]'i seçer ve koşullar uygunsa çalar (ana menü listesi biter).
  Future<void> play(MusicTrack track) {
    _stopMenu();
    return _select(track);
  }

  /// Ana menü listesi: rastgele bir parça seçer, her [_menuTurn] çalma
  /// süresinden sonra başka bir parçaya yumuşakça geçer. Liste zaten
  /// çalıyorsa dokunmaz.
  Future<void> playMenu() {
    if (_menu) return Future.value();
    _menu = true;
    _menuPlayed = Duration.zero;
    _menuTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_player.playing) return;
      _menuPlayed += const Duration(seconds: 1);
      if (_menuPlayed >= _menuTurn) {
        _menuPlayed = Duration.zero;
        unawaited(_select(_nextMenuTrack()));
      }
    });
    return _select(_nextMenuTrack());
  }

  MusicTrack _nextMenuTrack() {
    final options = [
      for (final t in MusicTrack.menu)
        if (t != _track) t,
    ];
    if (options.isEmpty) return MusicTrack.menu.first;
    return options[_random.nextInt(options.length)];
  }

  void _stopMenu() {
    _menu = false;
    _menuTimer?.cancel();
    _menuTimer = null;
  }

  Future<void> _select(MusicTrack track) async {
    if (_track != track) {
      _track = track;
      try {
        await _player.setAsset(track.asset, fade: _fade);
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
    _stopMenu();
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

  /// Sunucudaki oyuncu ayarlarını uygular (açılışta veri gelince).
  void applyServerSettings() {
    final s = GameServer.instance;
    _enabled = s.setting(_enabledKey) as bool? ?? true;
    _level = ((s.setting(_levelKey) as num?)?.toDouble() ?? 1).clamp(0.0, 1.0);
    notifyListeners();
    _player.setVolume(_volume * _level);
    _sync();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    _sync();
    await GameServer.instance.saveSetting(_enabledKey, value);
  }

  /// Ses düzeyini anında uygular; [save] ise telefona yazar (kaydırırken
  /// her adımda yazmamak için bırakınca kaydedilir).
  Future<void> setLevel(double value, {bool save = true}) async {
    _level = value.clamp(0.0, 1.0);
    notifyListeners();
    _player.setVolume(_volume * _level);
    if (!save) return;
    await GameServer.instance.saveSetting(_levelKey, _level);
  }

  /// Tarayıcılar ilk dokunuştan önce sesi engeller; dokunuşta yeniden dener.
  void unlock() {
    _player.unlock();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) return _sync();
    // Arkadayken başka müzik açılmış olabilir; önce ona bakılır.
    unawaited(OtherAudio.instance.refresh().then((_) => _sync()));
  }

  void _sync() {
    final should =
        _enabled &&
        _track != null &&
        _suspended == 0 &&
        _foreground &&
        !OtherAudio.instance.playing;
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
