import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart'
    show ChapterReward, StoryTeam, storyBattleDefs, storyTeam, storyTeamKey;

import '../ads/ads.dart';
import '../ads/watch_ad.dart';
import '../audio/ambience.dart';
import '../audio/music.dart';
import '../audio/sfx.dart';
import '../audio/tap_sound.dart';
import '../heroes/hero_catalog.dart';
import '../l10n/gen/app_localizations.dart';
import '../profile/story_avatars.dart';
import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../widgets/kam_dialog.dart';
import '../widgets/kam_widgets.dart';
import '../l10n/tx.dart';
import '../widgets/parchment.dart';
import '../widgets/reward_tile.dart';
import '../../sandbox/battle_screen.dart';
import '../../sandbox/setup_screen.dart';
import 'bond_ritual.dart';
import 'chapter_script.dart';
import 'story_battles.dart';
import '../analytics/play_log.dart';

/// Oynatıcı nasıl kapandı.
enum StoryEnd {
  /// Bölüm bitmeden çıkıldı.
  closed,

  /// Bölüm bitti, haritaya dönülüyor.
  finished,

  /// Bölüm bitti, "Sonraki bölüm"e dokunuldu (Murat 20 Ara).
  next,
}

/// Bölümün bitişini sunucuya yazar; ilk bitirişte ganimeti döndürür.
typedef ChapterFinisher = Future<({bool ok, ChapterReward? reward})> Function();

/// Hikaye oynatıcı: arka plan + konuşanın portresi + alttan diyalog kutusu,
/// üstte Geç ve Otomatik. Bölüm sonunda [hasNext] ise "Sonraki bölüm"
/// düğmesi çıkar.
class StoryPlayer extends StatefulWidget {
  const StoryPlayer({
    super.key,
    required this.script,
    this.hasNext = false,
    this.closable = true,
    this.onSignIn,
    this.onFinished,
    this.onDouble,
    this.resume,
  });

  final ChapterScript script;

  /// Bölümün yarım kalmış savaşı: verilirse önceki sahneler geçilir, bölüm
  /// bu savaşın kaldığı yerinden açılır.
  final BattleRoom? resume;

  /// Sıradaki bölüm oynanabilir mi (bölüm sonu düğmesi için).
  final bool hasNext;

  /// false: bölüm bitip yazılana dek çıkılamaz (oyunun ilk açılışı, Murat
  /// 24 Ara). Savaş yenilgiyle ya da çekilerek bitse de yeniden başlar.
  final bool closable;

  /// "Hesabım var" düğmesi (ilk açılış); null ise düğme yok.
  final Future<void> Function(BuildContext context)? onSignIn;

  /// Bölüm bitince bir kez çağrılır; dönen ganimet bölüm sonunda görünür.
  /// Yeniden oynanan bölümde null.
  final ChapterFinisher? onFinished;

  /// Reklam izlenince ganimeti bir kez daha verir; olmazsa null.
  final Future<ChapterReward?> Function()? onDouble;

  static Future<StoryEnd> open(
    BuildContext context,
    ChapterScript script, {
    bool hasNext = false,
    bool closable = true,
    Future<void> Function(BuildContext context)? onSignIn,
    ChapterFinisher? onFinished,
    Future<ChapterReward?> Function()? onDouble,
    BattleRoom? resume,
  }) async {
    // Hikayede sahneler kendi müziğini seçer (YAML'da `music:`); ilk sahne
    // seçmediyse sessiz başlar. Hikaye kapanınca önceki parça geri gelir.
    final music = Music.instance;
    final before = music.state;
    unawaited(music.playOrSilence(null));
    final StoryEnd? end;
    try {
      end = await Navigator.of(context).push<StoryEnd>(
        PageRouteBuilder<StoryEnd>(
          settings: const Seen('bolum'),
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, _, _) => StoryPlayer(
            script: script,
            hasNext: hasNext,
            closable: closable,
            onSignIn: onSignIn,
            onFinished: onFinished,
            onDouble: onDouble,
            resume: resume,
          ),
          transitionsBuilder: (_, a, _, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      );
    } finally {
      unawaited(music.restore(before));
      unawaited(Ambience.instance.play(null));
    }
    return end ?? StoryEnd.closed;
  }

  @override
  State<StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends State<StoryPlayer>
    with TickerProviderStateMixin {
  int _scene = 0;
  int _line = 0;
  bool _auto = false;
  bool _finished = false;

  /// Bölüm bitişi sunucuya yazılıyor / yazılamadı / gelen ganimet.
  bool _saving = false;
  bool _saveFailed = false;
  ChapterReward? _reward;

  /// Reklamla ikiye katlama: sürüyor / reklam izlendi ama ödül henüz
  /// yazılamadı (yeniden izletilmez) / verildi.
  bool _doubling = false;
  bool _adWatched = false;
  bool _doubled = false;

  /// Daktilo: gösterilen karakter sayısı.
  int _shown = 0;
  Timer? _typer;
  Timer? _autoTimer;

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  /// Sahnedeki karakterler: solda ve sağda en son görünen; yeni sahnede
  /// boşalır. İfadeler de sahne boyunca kalır.
  final Map<bool, String> _stage = {};
  final Map<String, int> _faces = {};
  int _stageScene = -1;

  void _updateStage() {
    if (_stageScene != _scene) {
      _stageScene = _scene;
      if (_sceneData.setsMusic) {
        unawaited(Music.instance.playOrSilence(_sceneData.music));
      }
      if (_sceneData.setsAmbience) {
        unawaited(Ambience.instance.play(_sceneData.ambience));
      }
      _stage.clear();
      _faces.clear();
    }
    final id = _lineData.portraitOf;
    if (id == null) return;
    final member = _script.cast[id]!;
    // Görünmeyen ses (portresi yok): sahnede kimse belirmez, adı kutudadır.
    if (member.portrait == null) return;
    _stage[member.left] = id;
    StoryAvatar.markSeen(member.portraitFor(1));
    if (_lineData.face != null) _faces[id] = _lineData.face!;
  }

  /// Satır metin değil: bağ dersi ya da savaş.
  bool get _interactive => _lineData.ritual != null || _lineData.battle != null;

  bool _inBattle = false;

  late final ChapterPlay _play;

  /// Henüz açılmamış yarım savaş (bir kez kullanılır).
  late BattleRoom? _resume = widget.resume;

  @override
  void initState() {
    super.initState();
    _play = PlayLog.instance.chapterStart(
      widget.script.id,
      replay: widget.onFinished == null,
    );
    if (_resume case final room?) _jumpTo(room.record.story);
  }

  /// [battle] savaşının satırına geçer; sahne o ana kadar oynanmış gibi
  /// kurulur (müzik, ortam sesi, karakterler).
  void _jumpTo(String? battle) {
    for (final (s, scene) in _script.scenes.indexed) {
      final at = scene.lines.indexWhere((l) => l.battle == battle);
      if (at < 0) continue;
      final before = _script.scenes.take(s).toList().reversed;
      if (!scene.setsMusic) {
        final m = before.where((x) => x.setsMusic).firstOrNull;
        if (m != null) unawaited(Music.instance.playOrSilence(m.music));
      }
      if (!scene.setsAmbience) {
        final a = before.where((x) => x.setsAmbience).firstOrNull;
        if (a != null) unawaited(Ambience.instance.play(a.ambience));
      }
      _scene = s;
      for (_line = 0; _line < at; _line++) {
        _updateStage();
      }
      return;
    }
    _resume = null;
  }

  /// Hikaye savaşı: kazanılınca sıradaki satıra geçer. Oyuncu kazanmadan
  /// çıkarsa bölüm yarıda kalır (ilerleme yazılmaz); senaryo gereği
  /// yenilgide ([StoryBattle.scriptedLoss]) sonuç ne olursa olsun sürer.
  Future<void> _runBattle(String id) async {
    if (_inBattle || !mounted) return;
    final def = storyBattles[id];
    if (def == null) {
      _next();
      return;
    }
    _inBattle = true;
    // Savaş sunucuda açılır ve oynanır (Murat 20 Ara); kadroyu bölüm kurar.
    // Yarım kalmışsa kaldığı yerden sürer (Murat 23 Ara).
    final paused = _resume?.record.story == id ? _resume : null;
    _resume = null;
    List<String>? team;
    if (paused == null) {
      final roles = storyTeam(GameServer.instance.data, storyBattleDefs[id]!);
      if (roles.hasChoice) {
        team = await _pickTeam(roles);
        if (!mounted) return;
        if (team == null) {
          // Takım kurmadan geri döndü: bölüm yarıda kalır.
          _inBattle = false;
          Navigator.of(context).pop(StoryEnd.closed);
          return;
        }
      }
    }
    final room =
        paused ??
        await BattleRoom.start({'kind': 'story', 'story': id, 'team': ?team});
    if (!mounted) return;
    if (room == null) {
      _inBattle = false;
      if (!widget.closable) {
        return _retryBattle(
          id,
          title: tx('Bağlantı kurulamadı', 'Could not connect'),
          message: tx(
            'Savaş açılamadı. İnternetini kontrol edip yeniden dene.',
            'The battle could not start. Check your connection and try again.',
          ),
        );
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          parchmentSnack(
            tx(
              'Savaş sunucuda açılamadı',
              'Could not open the battle on the server',
            ),
          ),
        );
      return;
    }
    Ambience.instance.suspend();
    final won = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        settings: const Seen('savas'),
        builder: (_) => BattleScreen(
          setup: room.setup,
          room: room,
          vsBot: true,
          botDifficulty: def.difficulty,
          botName: def.botName,
          practice: true,
          story: true,
          coach: def.coach,
          music: def.music,
        ),
      ),
    );
    _inBattle = false;
    Ambience.instance.resume();
    if (!mounted) return;
    unawaited(Music.instance.playOrSilence(_sceneData.music));
    if (won == true || def.scriptedLoss) {
      _next();
    } else if (!widget.closable) {
      await _retryBattle(
        id,
        title: tx('Bağı bırakma', 'Hold on to the bond'),
        message: tx(
          'Bu savaşı kazanmadan hikaye ilerlemez. Yeniden dene.',
          'The story goes on once you win this battle. Try again.',
        ),
      );
    } else {
      // Yarıda çıkmadıysa (savaş bittiyse) gelişim önerisi.
      if (won == false && room.finished) {
        final l = L.of(context);
        final t = def.target;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            parchmentSnack(
              t.stars == 0
                  ? l.storyBattleLost(t.level)
                  : l.storyBattleLostStars(t.level, t.stars),
            ),
          );
      }
      Navigator.of(context).pop(StoryEnd.closed);
    }
  }

  /// Kilitli olmayan yerleri oyuncu doldurur (Murat 26 Ara); seçim sonraki
  /// savaşta hatırlanır. Geri dönerse null.
  Future<List<String>?> _pickTeam(StoryTeam roles) async {
    final server = GameServer.instance;
    final last = server.data.teams[storyTeamKey] ?? const <String>[];
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        settings: const Seen('takim_secimi'),
        builder: (_) => SetupScreen(
          pvp: PvpPick.story,
          story: roles,
          initial: roles.suggest(last),
        ),
      ),
    );
    if (ids == null) return null;
    final team = [
      for (final id in roles.slots(ids).nonNulls)
        if (server.data.owns(id)) id,
    ];
    if (!listEquals(team, last)) {
      unawaited(
        server.call('set_team', {'kind': storyTeamKey, 'heroes': team}),
      );
    }
    return ids;
  }

  /// Çıkılamayan bölümde savaş açılamadı ya da kazanılamadı: baştan açılır.
  Future<void> _retryBattle(
    String id, {
    required String title,
    required String message,
  }) async {
    await showParchmentDialog<void>(
      context,
      barrierDismissible: false,
      title: title,
      message: message,
      actions: [
        ParchmentAction(tx('Yeniden dene', 'Try again'), null, primary: true),
      ],
    );
    if (mounted) await _runBattle(id);
  }

  bool _signingIn = false;

  /// "Hesabım var": giriş sürerken hikaye bekler.
  Future<void> _signIn() async {
    _autoTimer?.cancel();
    setState(() {
      _auto = false;
      _signingIn = true;
    });
    try {
      await widget.onSignIn!(context);
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  bool get _canClose =>
      widget.closable || (_finished && !_saving && !_saveFailed);

  ChapterScript get _script => widget.script;
  StoryScene get _sceneData => _script.scenes[_scene];
  StoryLine get _lineData => _sceneData.lines[_line];

  String get _lang => Localizations.localeOf(context).languageCode;

  String get _text => _lineData.text?.of(_lang) ?? '';

  bool get _typing => _shown < _text.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_typer == null && !_finished) _startLine();
  }

  @override
  void dispose() {
    _typer?.cancel();
    _autoTimer?.cancel();
    // Bitmişse kaydı _finish kapatmıştır.
    if (!_finished) PlayLog.instance.chapterEnd(_play, finished: false);
    _shake.dispose();
    _flash.dispose();
    super.dispose();
  }

  void _startLine() {
    _typer?.cancel();
    _autoTimer?.cancel();
    _shown = 0;
    PlayLog.instance.chapterAt(_scene, _line);
    _updateStage();
    if (_lineData.sfx != null) Sfx.instance.play(_lineData.sfx!);
    switch (_lineData.fx) {
      case LineFx.shake:
        _shake.forward(from: 0);
      case LineFx.flash:
        _flash.forward(from: 0);
      case LineFx.none:
        break;
    }
    if (_lineData.ritual != null) {
      setState(() {});
      return;
    }
    if (_lineData.battle != null) {
      setState(() {});
      final id = _lineData.battle!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _runBattle(id));
      return;
    }
    _typer = Timer.periodic(const Duration(milliseconds: 24), (t) {
      if (!mounted) return;
      setState(() => _shown = math.min(_shown + 1, _text.length));
      if (!_typing) {
        t.cancel();
        _scheduleAuto();
      }
    });
  }

  void _scheduleAuto() {
    _autoTimer?.cancel();
    if (!_auto || _typing || _interactive || _finished) return;
    _autoTimer = Timer(Duration(milliseconds: 1400 + _text.length * 35), _next);
  }

  void _onTap() {
    if (_finished) {
      if (_saving || _saveFailed || _doubling) return;
      Navigator.of(context).pop(StoryEnd.finished);
      return;
    }
    if (_interactive) return;
    if (_typing) {
      _typer?.cancel();
      setState(() => _shown = _text.length);
      _scheduleAuto();
      return;
    }
    _next();
  }

  void _next() {
    if (!mounted || _finished) return;
    setState(() {
      if (_line + 1 < _sceneData.lines.length) {
        _line++;
      } else if (_scene + 1 < _script.scenes.length) {
        _scene++;
        _line = 0;
      } else {
        _finish();
        return;
      }
    });
    _startLine();
  }

  /// Geç: sahnenin sonuna atlar (son sahnede bölümü bitirir).
  void _skipScene() {
    if (_finished) return;
    PlayLog.instance.chapterSkip(_scene);
    // Öğretici atlanmaz: sahnede ileride savaş ya da bağ dersi varsa Geç
    // oraya kadar gelir.
    final lines = _sceneData.lines;
    for (var i = _line + 1; i < lines.length; i++) {
      if (lines[i].ritual != null || lines[i].battle != null) {
        setState(() => _line = i);
        _startLine();
        return;
      }
    }
    setState(() {
      if (_scene + 1 < _script.scenes.length) {
        _scene++;
        _line = 0;
      } else {
        _finish();
        return;
      }
    });
    _startLine();
  }

  void _finish() {
    _typer?.cancel();
    _autoTimer?.cancel();
    _finished = true;
    PlayLog.instance.chapterEnd(_play, finished: true);
    unawaited(_save());
  }

  /// Bitişi yazar, ganimeti gösterir. Yazılamazsa "Tekrar dene" çıkar.
  Future<void> _save() async {
    final finish = widget.onFinished;
    if (finish == null) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final r = await finish();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = !r.ok;
      _reward = r.reward;
    });
    if (r.reward != null) Sfx.instance.play(SfxSound.akce);
  }

  /// "Reklam izle, ödülü ikiye katla" (Murat 22 Ara).
  Future<void> _double() async {
    if (_doubling || _doubled) return;
    setState(() => _doubling = true);
    _adWatched = _adWatched || await watchRewardedAd(context);
    final r = _adWatched ? await widget.onDouble!() : null;
    if (!mounted) return;
    setState(() {
      _doubling = false;
      if (r == null) return;
      _doubled = true;
      _reward = ChapterReward(
        loot: r.loot,
        opened: {..._reward!.opened, ...r.opened},
      );
    });
    if (r != null) {
      Sfx.instance.play(SfxSound.akce);
    } else if (_adWatched) {
      showParchmentNote(
        context,
        tx(
          'Ödül verilemedi. Yeniden dokun, reklamı tekrar izlemezsin.',
          'The reward could not be added. Tap again; no need to rewatch.',
        ),
        warn: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final line = _lineData;
    final speaker = line.who == null ? null : _script.cast[line.who];
    final ritual = line.ritual != null && !_finished;
    final battle = line.battle != null && !_finished;
    // Küçük telefonda bitiş paneli sıkışır: ganimet üç sütun kalsın, "Sonraki
    // bölüm" kaydırmadan görünsün.
    final narrow = MediaQuery.sizeOf(context).width < 360;

    return PopScope(
      canPop: _canClose,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            final t = _shake.value;
            final dx = t == 0 || t == 1
                ? 0.0
                : math.sin(t * math.pi * 8) * 8 * (1 - t);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          // Satır geçmek için ekrana dokunmak ses vermez; içindeki düğmeler
          // (Geç, Otomatik, seçenekler) verir.
          child: AbsorbPointer(
            absorbing: _signingIn,
            child: QuietTap(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _onTap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 700),
                      child: _SceneBackground(
                        key: ValueKey(
                          _sceneData.backgrounds.isEmpty
                              ? _sceneData.id
                              : _sceneData.backgrounds.join(),
                        ),
                        scene: _sceneData,
                      ),
                    ),
                    // Sahne başlığı: sahnenin ilk satırında görünür.
                    if (_line == 0 && _sceneData.title != null && !_finished)
                      Positioned(
                        top: MediaQuery.paddingOf(context).top + 64,
                        left: 0,
                        right: 0,
                        child: _SceneTitle(
                          key: ValueKey(_sceneData.id),
                          text: _sceneData.title!.of(_lang),
                        ),
                      ),
                    if (ritual)
                      Positioned.fill(
                        child: BondRitual(
                          key: ValueKey('$_scene-$_line'),
                          creature: _script.cast[line.who],
                          lang: _lang,
                          onDone: _next,
                        ),
                      ),
                    if (!ritual && !battle && !_finished)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: MediaQuery.paddingOf(context).bottom + 14,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Sahnedeki karakterler kutunun üst kenarında durur;
                            // konuşan öne çıkar, susan kararır.
                            Transform.translate(
                              offset: const Offset(0, _StageFigure.tuck),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (final left in const [true, false]) ...[
                                    if (!left) const Spacer(),
                                    if (_stage[left] != null)
                                      _StageFigure(
                                        key: ValueKey('side-$left'),
                                        member: _script.cast[_stage[left]]!,
                                        face: _faces[_stage[left]] ?? 1,
                                        active: line.portraitOf == _stage[left],
                                        lang: _lang,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                            _DialogBox(
                              name: speaker?.name.of(_lang),
                              text: _text,
                              shown: _shown,
                              waiting: !_typing,
                            ),
                          ],
                        ),
                      ),
                    if (_finished)
                      // Kalabalık ganimet küçük ekranda kayar.
                      Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            narrow ? 8 : 12,
                            MediaQuery.paddingOf(context).top + 56,
                            narrow ? 8 : 12,
                            MediaQuery.paddingOf(context).bottom + 16,
                          ),
                          // Yazılar görselin üstünde değil koyu deri panelde
                          // durur (testçi, 28 Ara: karlı zeminde okunmuyordu).
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: KamDialogBox(
                              padding: narrow
                                  ? const EdgeInsets.fromLTRB(10, 14, 10, 10)
                                  : const EdgeInsets.fromLTRB(18, 22, 18, 16),
                              child: SizedBox(
                                width: double.infinity,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      l.chapterComplete,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: KamFonts.title,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 24,
                                        color: KamColors.gold,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    if (_saving)
                                      const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox.square(
                                          dimension: 28,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            color: KamColors.gold,
                                          ),
                                        ),
                                      ),
                                    if (_reward case final r?) ...[
                                      _ChapterLoot(
                                        reward: r,
                                        factor: _doubled ? 2 : 1,
                                      ),
                                      const SizedBox(height: 16),
                                      if (widget.onDouble != null &&
                                          !_doubled &&
                                          Ads.instance.ready) ...[
                                        KamButton(
                                          label: tx(
                                            'Reklam izle, ikiye katla',
                                            'Watch ad, double it',
                                          ),
                                          icon: Icons.ondemand_video,
                                          onPressed: _doubling ? null : _double,
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                    ],
                                    if (_saveFailed) ...[
                                      Text(
                                        l.chapterLootFailed,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: KamColors.bone,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      KamButton(
                                        label: l.chapterLootRetry,
                                        icon: Icons.refresh_rounded,
                                        onPressed: _save,
                                      ),
                                    ],
                                    if (widget.hasNext &&
                                        !_saving &&
                                        !_saveFailed) ...[
                                      KamButton(
                                        label: l.storyNextChapter,
                                        icon: Icons.arrow_forward_rounded,
                                        onPressed: () => Navigator.of(
                                          context,
                                        ).pop(StoryEnd.next),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    if (!_saving && !_saveFailed)
                                      Text(
                                        widget.hasNext
                                            ? l.storyBackToMap
                                            : l.storyTapHint,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: KamColors.boneDim,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    IgnorePointer(
                      child: FadeTransition(
                        opacity: ReverseAnimation(_flash),
                        child: _flash.isAnimating
                            ? const ColoredBox(color: Color(0xCCFFFFFF))
                            : const SizedBox.shrink(),
                      ),
                    ),
                    // Üst çubuk.
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 12,
                      right: 12,
                      child: Row(
                        children: [
                          if (_canClose)
                            KamCloseButton(
                              tooltip: l.storyClose,
                              onPressed: () => Navigator.of(context).pop(
                                _finished ? StoryEnd.finished : StoryEnd.closed,
                              ),
                            ),
                          Expanded(
                            child: widget.onSignIn == null || _finished
                                ? const SizedBox.shrink()
                                // Dar ekranda küçülür.
                                : Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: _TopChip(
                                        label: tx('Hesabım var', 'Sign in'),
                                        icon: Icons.login_rounded,
                                        onTap: _signIn,
                                      ),
                                    ),
                                  ),
                          ),
                          if (!_finished) ...[
                            _TopChip(
                              label: l.storyAuto,
                              icon: _auto
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              active: _auto,
                              onTap: () {
                                setState(() => _auto = !_auto);
                                if (_auto) {
                                  _scheduleAuto();
                                } else {
                                  _autoTimer?.cancel();
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                            _TopChip(
                              label: l.storySkip,
                              icon: Icons.fast_forward_rounded,
                              onTap: _skipScene,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bölüm sonunda ganimet: karolar ve varsa açılan kahraman.
class _ChapterLoot extends StatelessWidget {
  const _ChapterLoot({required this.reward, this.factor = 1});

  final ChapterReward reward;
  final int factor;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final note = heroUnlockNote(
      l,
      opened: reward.opened,
      gained: reward.loot.shards.keys,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          factor > 1
              ? '${kamUpper(context, l.chapterLoot)} ×$factor'
              : kamUpper(context, l.chapterLoot),
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 1.5,
            color: KamColors.bone,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (item, n) in lootItems(reward.loot))
              RewardTile(item: item, amount: n * factor),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 10),
          Text(
            note,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: KamColors.gold,
            ),
          ),
        ],
      ],
    );
  }
}

class _SceneBackground extends StatelessWidget {
  const _SceneBackground({super.key, required this.scene});

  final StoryScene scene;

  @override
  Widget build(BuildContext context) {
    Widget image(int i) {
      if (i >= scene.backgrounds.length) {
        return CustomPaint(painter: _TintPainter(scene.tint));
      }
      return Image.asset(
        scene.backgrounds[i],
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => image(i + 1),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        image(0),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x990A0705),
                Color(0x000A0705),
                Color(0x000A0705),
                Color(0xF00A0705),
              ],
              stops: [0, 0.18, 0.55, 1],
            ),
          ),
        ),
      ],
    );
  }
}

/// Görsel gelene kadar sahnenin renginde sade bir yer tutucu: ufuk çizgisi
/// ve silik kar taneleri.
class _TintPainter extends CustomPainter {
  _TintPainter(this.tint);

  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(tint, Colors.black, 0.55)!,
            tint,
            Color.lerp(tint, Colors.black, 0.75)!,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
    final hill = Path()..moveTo(0, size.height * 0.58);
    for (var i = 1; i <= 6; i++) {
      final x = size.width * i / 6;
      final y = size.height * (0.55 + 0.04 * math.sin(i * 1.7));
      hill.lineTo(x, y);
    }
    hill
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      hill,
      Paint()..color = Color.lerp(tint, Colors.black, 0.6)!,
    );
    final snow = Paint()..color = Colors.white.withValues(alpha: 0.18);
    final rnd = math.Random(tint.toARGB32());
    for (var i = 0; i < 60; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        rnd.nextDouble() * 1.8 + 0.4,
        snow,
      );
    }
  }

  @override
  bool shouldRepaint(_TintPainter old) => old.tint != tint;
}

/// Sahnedeki bir karakter. Kesik portre (ifadeli) ya da çerçeveli portre.
class _StageFigure extends StatelessWidget {
  const _StageFigure({
    super.key,
    required this.member,
    required this.face,
    required this.active,
    required this.lang,
  });

  /// Portrenin diyalog kutusunun arkasında kalan alt payı.
  static const double tuck = 16;

  /// Diyalog kutusunun üçte biri (Murat 22 Ara): iki karakter yan yana sığar.
  static double widthOf(BuildContext context) =>
      (MediaQuery.sizeOf(context).width - 24) / 3;

  final CastMember member;
  final int face;
  final bool active;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final w = widthOf(context) * member.size;
    final maxH = MediaQuery.sizeOf(context).height * 0.4 * member.size;
    const dur = Duration(milliseconds: 280);

    if (!member.cutout) {
      return AnimatedOpacity(
        duration: dur,
        opacity: active ? 1 : 0.55,
        child: _Portrait(member: member, lang: lang),
      );
    }

    final path = member.portraitFor(face)!;
    return SizedBox(
      width: w,
      child: AnimatedScale(
        duration: dur,
        scale: active ? 1 : 0.93,
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          duration: dur,
          tween: Tween(end: active ? 0 : 0.45),
          builder: (_, dim, child) => ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: dim),
              BlendMode.srcATop,
            ),
            child: child,
          ),
          child: AnimatedSwitcher(
            duration: dur,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.bottomCenter,
              // Hızlı geçilince (A, B, yine A) aynı portre hem solarken hem
              // yeniden belirirken iki kez durmasın.
              children: {
                for (final w in [...previous, ?current]) w.key: w,
              }.values.toList(),
            ),
            child: ConstrainedBox(
              key: ValueKey(path),
              constraints: BoxConstraints(maxHeight: maxH),
              child: Image.asset(
                path,
                width: w,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    _Portrait(member: member, lang: lang),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.member, required this.lang});

  final CastMember member;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final w = math.min(_StageFigure.widthOf(context), 180.0);
    final placeholder = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [KamColors.leatherLight, KamColors.leatherDeep],
        ),
      ),
      child: Center(
        child: Text(
          member.name.of(lang).characters.first,
          style: TextStyle(
            fontFamily: KamFonts.title,
            fontSize: w * 0.4,
            color: KamColors.bronze,
          ),
        ),
      ),
    );
    return Container(
      width: w,
      height: w * 1.2,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KamColors.bronze, width: 2.5),
        boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 16)],
      ),
      clipBehavior: Clip.antiAlias,
      child: member.portrait == null
          ? placeholder
          : Image.asset(
              member.portrait!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class _SceneTitle extends StatefulWidget {
  const _SceneTitle({super.key, required this.text});

  final String text;

  @override
  State<_SceneTitle> createState() => _SceneTitleState();
}

class _SceneTitleState extends State<_SceneTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FadeTransition(
        opacity: TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 25),
          TweenSequenceItem(tween: ConstantTween(1), weight: 50),
          TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 25),
        ]).animate(_c),
        child: Text(
          widget.text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 22,
            letterSpacing: 1.5,
            color: KamColors.gold,
            shadows: [Shadow(color: Colors.black, blurRadius: 10)],
          ),
        ),
      ),
    );
  }
}

class _DialogBox extends StatelessWidget {
  const _DialogBox({
    required this.name,
    required this.text,
    required this.shown,
    required this.waiting,
  });

  final String? name;
  final String text;

  /// Yazılmış harf sayısı; kalanı saydam durur ki kutu (ve üstündeki
  /// karakterler) yazı ilerledikçe zıplamasın.
  final int shown;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final narrator = name == null;
    // Koyu deri kutu (Murat 19 Ara).
    final textColor = narrator ? KamColors.boneDim : KamColors.bone;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 150),
          child: KamDialogBox(
            child: SizedBox(
              width: double.infinity,
              child: Text.rich(
                TextSpan(
                  text: text.substring(0, shown),
                  children: [
                    TextSpan(
                      text: text.substring(shown),
                      style: const TextStyle(color: Colors.transparent),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontFamily: KamFonts.body,
                  fontSize: 16.5,
                  height: 1.45,
                  fontStyle: narrator ? FontStyle.italic : FontStyle.normal,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
        if (!narrator)
          Positioned(
            left: 16,
            top: -18,
            child: KamNamePlate(
              child: Text(
                name!,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: KamColors.gold,
                ),
              ),
            ),
          ),
        if (waiting)
          Positioned(
            right: 30,
            bottom: 20,
            child: _NextMarker(color: KamColors.gold),
          ),
      ],
    );
  }
}

class _NextMarker extends StatefulWidget {
  const _NextMarker({required this.color});

  final Color color;

  @override
  State<_NextMarker> createState() => _NextMarkerState();
}

class _NextMarkerState extends State<_NextMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Transform.translate(
        offset: Offset(0, _c.value * 4),
        child: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: widget.color,
          size: 22,
        ),
      ),
    );
  }
}

class _TopChip extends StatelessWidget {
  const _TopChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active ? KamColors.emberDark : const Color(0xCC120D09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: KamColors.bronze, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: KamColors.bone),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  color: KamColors.bone,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
