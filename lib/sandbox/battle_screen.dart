import 'dart:async';
import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/music.dart';
import '../app/audio/sfx.dart';
import '../app/chat/battle_chat.dart';
import '../app/events/tournament_links.dart' show SpectatorLink;
import '../app/pvp/pvp_link.dart';
import '../app/pvp/pvp_service.dart' show PvpMatch;
import '../app/pvp/watch_battle.dart';

import 'arena/arena_fx.dart';
import 'arena/arena_view.dart';
import 'arena/speech.dart';
import 'arena/stage/stage.dart';
import 'arena/sprites.dart';
import 'badges.dart';
import 'battle_hud.dart';
import 'battle_report.dart';
import '../app/heroes/hero_progress.dart';
import '../app/heroes/kam_level.dart';
import '../app/server/battle_room.dart';
import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/nine_slice.dart';
import '../app/widgets/parchment.dart';
import 'battle_chat_view.dart';
import 'battle_cue_layer.dart';
import 'crit_ring.dart';
import 'battle_cues.dart';
import 'status_info.dart';
import '../app/heroes/hero_catalog.dart' show isBurn;
import 'battle_tactics.dart';
import 'battle_tutorial.dart';
import 'heroes.dart';
import 'texts.dart';
import '../app/l10n/tx.dart';
import '../app/analytics/play_log.dart';

enum _Mode { none, attack, toz, miracle, swap }

/// Günlük parşömeninin sekmeleri.
enum _LogTab { chat, log, signs }

/// Hikaye savaşında öğretici: bir karakter (Ö1'de baba) ilgili işaret ilk
/// kez çıkınca genel "Yeni etki" balonu yerine kendi sözünü söyler.
class BattleCoach {
  const BattleCoach({
    required this.name,
    this.portrait,
    this.opening = const [],
    this.round2,
    this.statusLines = const {},
    this.ruleLines = const {},
    this.faceCenter = const Offset(0.5, 0.15),
    this.faceSize = 0.4,
    this.portraitAspect = 900 / 576,
    this.tutorial = const [],
  });

  /// Adım adım öğretici (Murat 18 Ara): savaşın her düğmesi sırayla
  /// gösterilir; her adım Devam ya da istenen hamleyle geçer.
  final List<TutStep> tutorial;

  /// Portrenin yükseklik/genişlik oranı.
  final double portraitAspect;

  /// Portrede yüzün merkezi (genişlik/yükseklik oranı) ve yüzün genişliğe
  /// oranı: balondaki yuvarlak yüze kırpmak için.
  final Offset faceCenter;
  final double faceSize;

  /// Konuşanın adı (balonun başlığı).
  final String name;

  /// Kesik portre yolu; balonda yüzü yuvarlak içinde görünür.
  final String? portrait;

  /// Savaş açılınca sırayla söylenenler.
  final List<String> opening;

  /// Oyuncunun 2. turu başlarken bir kez.
  final String? round2;

  /// Etki ilk kez çıkınca. Olumsuz etkiler düşmanda, olumlular kendi
  /// takımında çıkınca söylenir.
  final Map<StatusKind, String> statusLines;

  /// Kural o tarafta ilk kez işleyince bir kez (yan hikayelerde bölümün
  /// tanıttığı pasif, Murat 24 Ara).
  final Map<(BattleRule, Side), String> ruleLines;
}

class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.setup,
    required this.vsBot,
    this.bot = const BotPersonality(),
    this.botDifficulty = BotDifficulty.usta,
    this.botName = 'Kara Atlı',
    this.practice = false,
    this.story = false,
    this.music,
    this.coach,
    this.pvp,
    this.spectate = false,
    this.sideNames,
    this.room,
    this.debugChat,
  });

  /// Testte sunucusuz sohbet; oyunda ekran savaşınkini kendisi açar.
  @visibleForTesting
  final BattleChat? debugChat;

  /// Sunucudaki savaş (bot ve hikaye savaşları, Murat 20 Ara): hamleler
  /// sunucuya gider, bot sunucuda oynar; kurulum odanın kurulumudur.
  final BattleRoom? room;

  /// İzleyici (turnuva maçları, Murat 20 Ara; profilden, 28 Ara): hamle yapılamaz, hamleler
  /// yalnız bağlantıdan gelir, sonuç bildirilmez.
  final bool spectate;

  /// İzleyicide tarafların adları.
  final Map<Side, String>? sideNames;

  final BattleSetup setup;

  /// Çevrimiçi rakip (dostluk ya da meydan okuma). Verilince rakip bot ya
  /// da aynı cihazdaki ikinci oyuncu değil, bağlantıdan gelen hamlelerdir.
  final PvpLink? pvp;
  final bool vsBot;

  /// Bot rakibin kişiliği.
  final BotPersonality bot;

  /// Bot rakibin zorluğu.
  final BotDifficulty botDifficulty;

  /// Bot rakibin savaşta görünen adı.
  final String botName;

  /// Hazırlık maçı: XP, kam payı, uyum ve can yazılmaz; tekrar savaşta
  /// takımlar aynı kurulumla (tam canla) girer.
  final bool practice;

  /// Hikaye savaşı (practice ile birlikte verilir), rapor
  /// başlığında "Hazırlık maçı" yazmaz. Ekran kazanınca `true` ile kapanır.
  final bool story;

  /// Savaş müziği (hikayede boss savaşı kendi parçasını çalar).
  final MusicTrack? music;

  /// Öğretici sözler (hikaye savaşında).
  final BattleCoach? coach;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin {
  late Battle _battle;
  final _log = <String>[];
  late final ArenaFx _fx = ArenaFx(() => _battle.state);
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker;
  String? _selected;
  _Mode _mode = _Mode.none;

  /// Sıra süresi (PvP kararı: 60 sn; hikayede süre yok). Test savaşında da
  /// işler ki sayaç denenebilsin (Murat 17 Ara). Süre dolunca sıra rakibe
  /// geçer; üst üste 2 kaçıran çekilmiş sayılır (motor kuralı).
  static const _siraSeconds = 60;
  Timer? _siraTimer;
  int _siraLeft = _siraSeconds;
  final _stats = BattleStats();
  final _speech = SpeechDirector();
  int _siraOf = -1;
  int _tozIndex = 0;

  /// Güçlü vuruş açık: sıradaki saldırı 2 Kut'la daha sert iner.
  bool _power = false;
  MiracleId? _pendingMiracle;

  /// Seçilen düşman: saldırı/Töz/mucize onay butonuyla uygulanır.
  String? _target;

  /// Arena yerine 2D kart görünümü.
  bool _cardView = false;
  late final _bot = Bot(
    Side.b,
    personality: widget.bot,
    difficulty: widget.botDifficulty,
    // Hikaye savaşlarında bot hep önce Kalkana vurur (Murat 20 Ara).
    tankFirst: widget.story,
    seed: widget.setup.seed,
  );
  bool _botRunning = false;
  bool _endShown = false;

  /// Sunucudaki savaş: bot yerelde oynamaz, hamleleri odadan gelir.
  BattleRoom? _room;

  /// Sunucudan gelen, henüz ekrana yansımamış hamleler (numarayla).
  final Map<int, RoomMove> _roomPending = {};
  bool _roomDraining = false;

  /// Kendi uyguladığımız hamlelerin özetleri (sunucunun özetiyle
  /// karşılaştırılır).
  final Map<int, int> _hashAt = {};
  bool _resyncing = false;

  BattleState get _s => _battle.state;

  PvpLink? get _pvp => widget.pvp;

  /// Bu cihazdaki oyuncunun tarafı (PvP konuğu Side.b).
  Side get _me => _pvp?.me ?? Side.a;
  Side get _foe => _me.other;

  /// Gelişime dokunmayan maç: hazırlık ya da ganimetsiz PvP. Hikayede
  /// bölüm geçilene dek oyuncunun kendi kahramanları yenilse de gelişir
  /// (Murat 25 Ara); hesabı savaş biterken sunucu yapar.
  bool get _noRewards {
    final room = _room;
    if (room != null) {
      // Yalnız Üç Dünya'da yenilgi bir şey kazandırmaz.
      return !room.record.rewards ||
          (room.record.world != null && _s.outcome?.winner != _me);
    }
    return widget.practice || (_pvp != null && !_pvp!.rewards);
  }

  /// İzlenebilen savaşın sohbeti: izleyenler ve savaşanlar yazar (Murat
  /// 28 Ara). Hikaye, hazırlık ve tekrar oynatmada yok.
  BattleChat? _chat;

  String? get _chatBattle {
    final room = _room;
    return switch (_pvp) {
      PvpMatch(:final battleId) || SpectatorLink(:final battleId) => battleId,
      _
          when room != null &&
              WatchBattle.watchable(room.record.kind, room.record.meta) =>
        room.id,
      _ => null,
    };
  }

  void _openChat() {
    _chat?.close();
    final id = _chatBattle;
    _chat = widget.debugChat ?? (id == null ? null : BattleChat(id))
      ?..start();
  }

  /// İzlenen savaş sonuçlanmadan kapandı.
  Future<void> _onAbandoned() async {
    if (!mounted || _s.isOver || _desync) return;
    _desync = true;
    await showParchmentDialog<void>(
      context,
      title: tx('Savaş yarıda kaldı', 'Battle cut short'),
      message: tx(
        'Oyuncu savaştan ayrıldı, izlenecek hamle kalmadı.',
        'The player left the battle, there are no more moves to watch.',
      ),
    );
    if (mounted) Navigator.of(context).pop(false);
  }

  /// Günlükteki hamle sayısı (PvP).
  int _moves = 0;
  bool _desync = false;

  bool get _humanTurn => widget.spectate
      ? false
      : _pvp != null
      ? _s.current == _me
      : !widget.vsBot || _s.current == Side.a;

  @override
  void initState() {
    super.initState();
    SeenStatuses.load();
    arenaMe = _me;
    _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6)
      ..start();
    Music.instance.play(widget.music ?? MusicTrack.nextBattle());
    _fx.onIdle = () {
      if (mounted) setState(() {});
    };
    _fx.onCue = (e) {
      if (mounted) _offerCue(e);
    };
    SpriteBank.onLoaded = () {
      if (mounted) setState(() {});
    };
    _room = widget.room;
    _openChat();
    if (_pvp case final SpectatorLink link) {
      link.onAbandoned = _onAbandoned;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _snack(
          tx(
            'Tezahürat için sağ üstteki sohbeti aç',
            'Open the chat at the top right to cheer',
          ),
          seconds: 4,
        );
      });
    }
    _restart();
    _pvp?.onRejected = _resyncPvp;
    _pvp?.listen(_onRemote);
    _siraTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tickSira());
    HeroProgress.loadAll();
    ArenaRings.load().then((_) {
      if (mounted) setState(() {});
    });
    SpriteBank.init().then((_) {
      if (!mounted) return;
      setState(() {});
      SpriteBank.preload([
        for (final side in Side.values)
          for (final u in _s.sideOf(side).units)
            if (!ModelBank.has(u.def.id, u.tier)) (u.def.id, u.tier, u.side),
      ]);
    });
  }

  @override
  void dispose() {
    _siraTimer?.cancel();
    _fx.onCue = null;
    _cues.dispose();
    _chat?.close();
    _pvp?.close();
    _room?.close(quit: !_s.isOver);
    arenaMe = Side.a;
    _ticker.dispose();
    _clock.dispose();
    SpriteBank.onLoaded = null;
    _fx.dispose();
    ModelBank.clear();
    // Takım seçimine dönülür: hazırlık müziği.
    Music.instance.play(MusicTrack.prep);
    super.dispose();
  }

  /// "Aynı takımlarla tekrar": oyuncunun kahramanları güncel gelişimiyle
  /// (yeni seviye, uyum, savaştan kalan can) girer; sahip kademe aynı kalır.
  BattleSetup _freshSetup() {
    final st = widget.setup;
    if (widget.practice) {
      return BattleSetup(
        mode: st.mode,
        seed: st.seed + _restarts,
        firstSide: st.firstSide,
        gentleman: st.gentleman,
        scenario: st.scenario,
        tactics: st.tactics,
        heavySide: st.heavySide,
        a: st.a,
        b: st.b,
      );
    }
    UnitSetup fresh(UnitSetup u) {
      final p = HeroProgress.unitSetup(u.def);
      return UnitSetup(
        def: u.def,
        ownedTier: u.ownedTier,
        baseStats: p.baseStats,
        hpRatio: p.hpRatio,
        disobeyChance: p.disobeyChance,
        id: u.id,
      );
    }

    return BattleSetup(
      mode: st.mode,
      seed: st.seed + _restarts,
      firstSide: st.firstSide,
      gentleman: st.gentleman,
      scenario: st.scenario,
      tactics: st.tactics,
      heavySide: st.heavySide,
      b: st.b,
      a: SideSetup(
        field: [for (final u in st.a.field) fresh(u)],
        bench: [for (final u in st.a.bench) fresh(u)],
        miracles: st.a.miracles,
      ),
    );
  }

  int _restarts = 0;

  void _restart() {
    final room = _room;
    _battle = Battle.start(
      room != null
          ? room.setup
          : _restarts == 0
          ? widget.setup
          : _freshSetup(),
    );
    _restarts++;
    _crit = null;
    _moves = 0;
    _hashAt.clear();
    _roomPending.clear();
    _resyncing = false;

    _siraOf = -1;
    _siraLeft = _siraSeconds;
    _log.clear();
    _fx.reset();
    _selected = null;
    _target = null;
    _mode = _Mode.none;
    _endShown = false;
    _stats.reset();
    _speech.reset();
    _cues.reset();
    _record(_battle.openingEvents, sound: false);
    // Açılışta işleyen kurallar (besleme, haleler): yeniden bağlanılan
    // savaşta geçmişte kaldı, söylenmez.
    if ((_pvp?.history.isEmpty ?? true) &&
        (_room?.opening.isEmpty ?? true) &&
        (_room?.history.isEmpty ?? true)) {
      final opening = _battle.openingEvents;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final e in opening.whereType<RuleTriggered>()) {
          _offerCue(e, opening: true);
        }
      });
    }
    final pvp = _pvp;
    if (pvp != null && _restarts == 1) {
      // Yeniden bağlanma: günlükteki hamleler sessizce yeniden oynanır.
      for (final (a, h) in pvp.history) {
        final res = _battle.apply(a);
        if (!res.accepted || (h != 0 && h != _s.hash)) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _resyncPvp());
          break;
        }
        _moves++;
        _hashAt[_moves] = _s.hash;
        _stats.add(_s, res.events);
      }
      _fx.reset();
      pvp.waitingForRival = !_s.isOver && _s.current != _me;
    }
    final resumed = room != null && room.history.isNotEmpty;
    if (resumed) {
      // Yarım kalan savaş: oynanmış hamleler sessizce geçilir.
      for (final m in room.history) {
        final res = _battle.apply(m.action);
        if (!res.accepted) break;
        _moves++;
        _hashAt[_moves] = _s.hash;
        _stats.add(_s, res.events);
        for (final e in res.events) {
          if (eventText(_s, e) case final t?) _log.add(t);
        }
      }
      _fx.reset();
      // Öğretici ilk turları anlatır; ortasından başlayamaz.
      _tut = widget.coach?.tutorial.length ?? 0;
      _round2Said = true;
    }
    if (room != null) {
      room.listen(_offerRoom);
      for (final m in room.opening) {
        _offerRoom(m);
      }
    }
    final coach = widget.coach;
    if (coach != null && _restarts == 1 && !resumed) {
      _tips.addAll([for (final l in coach.opening) BattleTip(null, l)]);
    }
    // Kut hamleleri ilk kez açılınca anlatılır (yarıdan dönende de).
    if (_battle.tactics && SeenStatuses.markSeenKey('kutHamleleri')) {
      _tips.addAll(tacticTips());
    }
    if (_tip == null && _tips.isNotEmpty) _nextTip();
    _maybeRunBot();
  }

  /// Olayları günlüğe yazar ve savaş alanında oynatır.
  void _record(List<BattleEvent> events, {bool sound = true}) {
    if (sound) {
      _fx.play(events);
      _speech.onEvents(
        _s,
        events,
        now: _fx.now,
        languageCode: Localizations.localeOf(context).languageCode,
      );
    }
    _stats.add(_s, events);
    for (final e in events) {
      final t = eventText(_s, e);
      if (t != null) _log.add(t);
      // Boss uyarısı ve senaryo sözü arenanın ortasında da yazılır.
      if (sound && t != null && (e is BossTelegraph || e is ScenarioFired)) {
        _snack(t, warn: e is BossTelegraph, seconds: 3);
      }
      if (sound &&
          e is HeavyPrepared &&
          SeenStatuses.markSeenKey('agirDarbe')) {
        _tips.add(heavyTip());
      }
      if (sound && e is StatusApplied && _tutStep != null) {
        // Öğretici sürerken işaretleri öğretici anlatır.
        SeenStatuses.markSeen(e.kind, source: e.source);
        _coachSaid.add(e.kind);
      } else if (sound && e is StatusApplied) {
        final said = _coachStatus(e);
        if (said != null) {
          SeenStatuses.markSeen(e.kind, source: e.source);
          _tips.add(BattleTip(e.kind, said));
        } else if (e.source != Battle.guardSource &&
            // Siper'i oyuncu kendi yapar, düğmesi zaten anlatır.
            SeenStatuses.markSeen(e.kind, source: e.source)) {
          _tips.add(BattleTip.status(e.kind, e.source));
        }
      }
    }
    final coach = widget.coach;
    if (coach?.round2 != null &&
        !_round2Said &&
        _s.round >= 2 &&
        _s.current == Side.a) {
      _round2Said = true;
      _tips.add(BattleTip(null, coach!.round2));
    }
    if (_tips.isNotEmpty && _tip == null) _nextTip();
  }

  final _coachSaid = <StatusKind>{};
  final _coachRules = <(BattleRule, Side)>{};
  bool _round2Said = false;

  /// Öğreticinin bu etki için sözü (bir kez); yoksa null.
  String? _coachStatus(StatusApplied e) {
    // Zehir sözü yanık için söylenmez.
    if (isBurn(e.kind, e.source)) return null;
    final line = widget.coach?.statusLines[e.kind];
    if (line == null || _coachSaid.contains(e.kind)) return null;
    final side = _s.unitById(e.unitId)?.side;
    if (side != (statusIsBad(e.kind) ? Side.b : Side.a)) return null;
    _coachSaid.add(e.kind);
    return line;
  }

  // İlk görüş ipucu (Murat 18 Ara): bir etki oyuncunun karşısına ilk kez
  // çıkınca arenanın üstünde adı ve anlamı. Dokununca ya da hamle yapınca
  // kapanır.
  final _tips = <BattleTip>[];
  BattleTip? _tip;

  // Kutu kendiliğinden kapanmaz (Murat 18 Ara): oyuncu dokununca ya da bir
  // hamle yapınca sıradakine geçer.
  void _nextTip() {
    _tip = _tips.isEmpty ? null : _tips.removeAt(0);
  }

  // Kural bildirimleri (Murat 22 Ara): savaşta olan her şey söylenir.
  late final _cues = CueQueue(
    onLabel: (c) {
      if (c.unitId case final id?) {
        _fx.label(id, c.title, c.mine ? Hud.gold : const Color(0xFFFF8A6A));
      }
    },
  );

  void _offerCue(BattleEvent e, {bool opening = false}) {
    if (e is RuleTriggered && !e.ended) {
      final key = (e.rule, e.side);
      final line = widget.coach?.ruleLines[key];
      if (line != null && _coachRules.add(key)) {
        setState(() {
          _tips.add(BattleTip(null, line));
          if (_tip == null) _nextTip();
        });
      }
    }
    final cue = cueFor(_s, e);
    if (cue == null) return;
    _cues.offer(cue, importantOnly: _tutStep != null, opening: opening);
  }

  /// Ağır darbe uyarısı: önceki sıranın görüntüsü bitince belirir, darbe
  /// inene dek oyuncunun sırası boyunca durur.
  bool _heavyShown = false;

  bool get _showHeavy {
    if (_s.heavy == null || _s.isOver) return _heavyShown = false;
    if (!_fx.busy) _heavyShown = true;
    return _heavyShown;
  }

  double get _arenaHeight {
    final box = _tutKeys[TutAnchor.arena]!.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : double.infinity;
  }

  /// Arena bu yükseklikten alçaksa üstte şeride yer yoktur: rakibi örter.
  static const _shortArena = 340.0;

  /// Bildirim ve ipuçları ağır darbe şeridinin altından başlar.
  double _overlayTop(double arenaHeight) =>
      _showHeavy && arenaHeight >= _shortArena ? 52 + HeavyBar.height : 50;

  Widget _heavyLayer() {
    if (!_showHeavy) return const SizedBox.shrink();
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, area) {
          final short = area.maxHeight < _shortArena;
          return Stack(
            children: [
              if (!_cardView && !_s.heavy!.broken)
                if (_battle.heavyPreview?.target case final t?)
                  HeavyMark(fx: _fx, clock: _clock, unitId: t.id),
              // Alçak arenada altta durur, hedef şeridi açılınca çekilir.
              if (!short || _targetUnit == null)
                Positioned(
                  top: short ? null : 48,
                  bottom: short ? 4 : null,
                  left: 8,
                  right: 8,
                  child: Center(child: HeavyBar(_battle)),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Dokunmayı kesmez; ipucu kutusu açıkken arenanın altına iner.
  Widget _cueLayer() => ListenableBuilder(
    listenable: _cues,
    builder: (context, _) {
      final cue = _cues.current;
      final low = _tip != null;
      return Positioned(
        top: low ? null : _overlayTop(_arenaHeight),
        bottom: low ? 84 : null,
        left: 8,
        right: 8,
        child: IgnorePointer(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: cue == null
                ? const SizedBox.shrink()
                : Center(
                    key: ValueKey('${cue.key}/${cue.body}'),
                    child: CueBanner(
                      cue,
                      unit: cue.unitId == null
                          ? null
                          : _s.unitById(cue.unitId!),
                    ),
                  ),
          ),
        ),
      );
    },
  );

  /// İzleyici sohbeti sol alt köşeden yukarı dizilir: burada kahraman da
  /// kural bildirimi de yok. Hedef şeridi açılınca üstüne çıkar.
  Widget _chatLayer(BattleChat chat) => Positioned.fill(
    child: LayoutBuilder(
      builder: (context, area) {
        final stripOpen =
            _targetUnit != null || (_showHeavy && area.maxHeight < _shortArena);
        return Padding(
          padding: EdgeInsets.only(bottom: stripOpen ? 96 : 8),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: min(area.maxWidth * 0.62, 280),
              ),
              child: BattleChatPops(
                chat,
                max: area.maxHeight < _shortArena ? 2 : 3,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _tipLayer() {
    final tip = _tip;
    if (tip == null) return const SizedBox.shrink();
    final coach = widget.coach;
    final k = tip.kind;
    // Kutu kendiliğinden kapanmaz: TAMAM'a (ya da kutuya) dokununca ya da
    // hamle yapınca kapanır (Murat 18 Ara). Hikayedeki parşömen kutu.
    final Widget box = tip.coach != null && coach != null
        ? CoachSpeech(
            key: ValueKey('coach-${tip.coach.hashCode}'),
            speaker: coach.name,
            face: coach.portrait == null
                ? const Icon(Icons.person, color: Hud.boneDim)
                : _CoachFace(coach),
            text: tip.coach!,
            leading: k == null ? null : statusGlyph(k, size: 18),
            onNext: () => setState(_nextTip),
            nextLabel: tx('TAMAM', 'OK'),
          )
        : tip.title != null
        ? CoachSpeech(
            key: ValueKey('tip-${tip.title}'),
            speaker: tip.title!,
            face: Center(child: Icon(tip.icon, size: 30, color: Hud.gold)),
            text: tip.text!,
            onNext: () => setState(_nextTip),
            nextLabel: tx('TAMAM', 'OK'),
          )
        : CoachSpeech(
            key: ValueKey('tip-${k!.name}-${tip.source}'),
            speaker: tx(
              'Yeni etki · ${statusName(k, source: tip.source)}',
              'New effect · ${statusName(k, source: tip.source)}',
            ),
            face: Center(child: statusGlyph(k, size: 32, source: tip.source)),
            text: statusDesc(k, source: tip.source),
            onNext: () => setState(_nextTip),
            nextLabel: tx('TAMAM', 'OK'),
          );
    return Positioned.fill(
      child: LayoutBuilder(
        // Alçak arenada kutu üst düğmelerin üstüne çıkar: TAMAM hep görünsün.
        builder: (context, area) => Padding(
          padding: EdgeInsets.fromLTRB(
            8,
            area.maxHeight < _shortArena ? 4 : _overlayTop(area.maxHeight),
            8,
            0,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: min(area.maxWidth - 16, 440), child: box),
            ),
          ),
        ),
      ),
    );
  }

  bool _apply(
    BattleAction action, {
    bool fromBot = false,
    bool remote = false,
  }) {
    // Savaş sunucudan yeniden kurulurken yapılan hamle kaybolurdu.
    if (_resyncing) return false;
    if (_crit != null) return false;
    if (!fromBot && !remote && _openCritRing(action)) return true;
    // Hamle yapan oyuncu açık ipucunu okumuş sayılır.
    if (!fromBot && _tip != null) setState(_nextTip);
    final res = _battle.apply(action);
    if (!res.accepted) {
      if (!fromBot) {
        _showRejection(res.rejection!);
        // Reddedilen mucize/Töz hedef seçiminde takılı kalmasın: seçim
        // modundan çık (Murat 17 Ara, Kut yetmezken döngü).
        if (_mode == _Mode.miracle || _mode == _Mode.toz) {
          setState(() {
            _mode = _selected == null ? _Mode.none : _Mode.attack;
            _pendingMiracle = null;
            _target = null;
          });
        }
      }
      return false;
    }
    _moves++;
    _hashAt[_moves] = _s.hash;
    _rivalWait = 0;
    final room = _room;
    if (room != null && !remote) _sendToRoom(room, action, _moves);
    final pvp = _pvp;
    if (pvp != null) {
      if (!remote) pvp.send(action, _moves, _s.hash);
      pvp.waitingForRival = !_s.isOver && _s.current != _me;
    }
    setState(() {
      _record(res.events);
      // Her hamle (saldırı, Töz, evrim, takas, mucize) sıra sayacını başa
      // sarar: oyuncuya sonraki hamle için düşünme süresi (Murat 17 Ara).
      _siraLeft = _siraSeconds;
      if (!fromBot) {
        _power = false;
        _target = null;
        _mode = _Mode.none;
        _pendingMiracle = null;
        final sel = _selected == null ? null : _s.unitById(_selected!);
        if (sel == null || !sel.onField || sel.side != _s.current) {
          _selected = null;
        } else {
          _mode = _Mode.attack;
        }
        _tutOnAction(action);
      }
    });
    _checkEnd();
    _maybeRunBot();
    return true;
  }

  /// Zamanlama halkası açık: kritik vuracak hamle ve hedefi (Murat 30 Ara).
  /// Hamle halka bitince uygulanır; o ana dek başka hamle yapılamaz.
  ({BattleAction action, String targetId})? _crit;

  /// [action] kritik vuracaksa halkayı açar.
  bool _openCritRing(BattleAction action) {
    final done = switch (action) {
      Attack(:final critPercent) ||
      UseToz(:final critPercent) => critPercent != null,
      _ => true,
    };
    if (done) return false;
    final target = _battle.critTargetOf(action);
    if (target == null) return false;
    setState(() => _crit = (action: action, targetId: target));
    return true;
  }

  void _onCritRing(int percent) {
    final crit = _crit;
    if (!mounted || crit == null) return;
    setState(() => _crit = null);
    _apply(withCritPercent(crit.action, percent));
  }

  /// Halka bütün ekranı kaplar: nereye dokunulsa sayılır, başka düğmeye
  /// basılamaz. Kart görünümünde alanın ortasında açılır.
  Widget _critLayer(String targetId) {
    final root = _tutStackKey.currentContext?.findRenderObject();
    final box = _tutKeys[TutAnchor.arena]!.currentContext?.findRenderObject();
    var center = MediaQuery.sizeOf(context).center(Offset.zero);
    var radius = 80.0;
    if (root is RenderBox && box is RenderBox && root.hasSize && box.hasSize) {
      final area = box.localToGlobal(Offset.zero, ancestor: root) & box.size;
      center = area.center;
      final r = _cardView ? null : arenaUnitBounds(_fx, area.size, targetId);
      if (r != null) {
        // Sınırın üstündeki can çubuğu payı gövdeye sayılmaz.
        center =
            area.topLeft + Offset(r.center.dx, (r.top + 32 + r.bottom) / 2);
        radius = (r.width * 0.8).clamp(64.0, 120.0);
      }
    }
    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: CritRing(
          key: ObjectKey(_crit),
          center: center,
          radius: radius,
          onDone: _onCritRing,
        ),
      ),
    );
  }

  /// Rakibin hamlesi geldi (PvP). Özet uyuşmazsa savaş günlükten kurulur.
  void _onRemote(BattleAction action, int hash, int moveNo) {
    if (!mounted || _desync || _resyncing) return;
    if (moveNo <= _moves) {
      final mine = _hashAt[moveNo];
      if (mine != null && hash != 0 && mine != hash) _resyncPvp();
      return;
    }
    final ok = _apply(action, fromBot: true, remote: true);
    if (!ok || (hash != 0 && hash != _s.hash)) {
      _resyncPvp();
      return;
    }
    if (!widget.spectate &&
        action is Retreat &&
        action.side == _foe &&
        _s.pendingRetreat != null) {
      _askRetreatAnswer(_me);
    }
  }

  Future<void> _onDesync() async {
    if (_desync) return;
    _desync = true;
    await showParchmentDialog<void>(
      context,
      barrierDismissible: false,
      title: tx('Bağlantı bozuldu', 'Connection broken'),
      message: tx(
        'Savaş sunucuyla uyuşmuyor. Oyunu güncelleyip yeniden gir.',
        'The battle does not match the server. Update the game and come back.',
      ),
      actions: [ParchmentAction(tx('Çık', 'Exit'), null, primary: true)],
    );
    if (mounted) Navigator.of(context).pop(false);
  }

  /// Rakibin sırasında geçen süre (PvP): rakibin cihazı süre aşımını
  /// yollayamazsa (bağlantı koptu) bu cihaz yollar.
  int _rivalWait = 0;

  void _tickRival() {
    if (_pvp == null || _desync || _fx.busy || _s.pendingRetreat != null) {
      return;
    }
    if (++_rivalWait < _siraSeconds + 15) return;
    _rivalWait = 0;
    _apply(SiraTimeout(_foe), fromBot: true);
  }

  void _tickSira() {
    // Hikayede sıra süresi yok (PvP kararı yalnız PvP ve testler için).
    if (!mounted || widget.story || widget.spectate || _s.isOver) return;
    if (!_humanTurn) {
      _tickRival();
      return;
    }
    if (_s.sira != _siraOf) {
      setState(() {
        _siraOf = _s.sira;
        _siraLeft = _siraSeconds;
      });
      return;
    }
    // Vuruşlar oynarken, kritik halkasında ve çekilme sorusunda süre durur.
    if (_fx.busy || _crit != null || _s.pendingRetreat != null) return;
    setState(() => _siraLeft -= 1);
    if (_siraLeft == 10) HapticFeedback.selectionClick();
    if (_siraLeft > 0) return;
    final side = _s.current;
    setState(() {
      _selected = null;
      _target = null;
      _mode = _Mode.none;
      _pendingMiracle = null;
    });
    if (_apply(SiraTimeout(side), fromBot: true) && !_s.isOver) {
      _snack(
        tx(
          'Süre doldu, sıra rakibe geçti.',
          'Time is up, the turn passed to the rival.',
        ),
        warn: true,
      );
    }
  }

  /// Sıra sayacı: Murat'ın bronz halkası, içinde kalan saniye; son 10
  /// saniyede kızarır.
  Widget _siraRing() {
    final k = (_siraLeft / _siraSeconds).clamp(0.0, 1.0);
    final urgent = _siraLeft <= 10;
    return SizedBox.square(
      dimension: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: CircularProgressIndicator(
                value: k,
                strokeWidth: 4,
                backgroundColor: const Color(0xAA150D08),
                color: urgent ? Hud.red : Hud.gold,
              ),
            ),
          ),
          Positioned.fill(
            child:
                uiImage(UiAsset.timerRing, cacheWidth: 120) ??
                const SizedBox.shrink(),
          ),
          Text(
            '$_siraLeft',
            style: TextStyle(
              fontFamily: 'Cinzel',
              fontWeight: FontWeight.w900,
              fontSize: 13,
              color: urgent ? const Color(0xFFFF8A70) : Hud.bone,
              shadows: const [Shadow(blurRadius: 3)],
            ),
          ),
        ],
      ),
    );
  }

  void _showRejection(Rejection r) {
    Sfx.instance.play(SfxSound.uyari);
    if (r.code == RejectionCode.locked) {
      HapticFeedback.heavyImpact();
      HapticFeedback.vibrate();
    } else {
      HapticFeedback.selectionClick();
    }
    _snack(rejectionText(r), warn: r.code == RejectionCode.locked);
  }

  // ---------------------------------------------------------------------
  // Savaştan çekilme

  /// Çekilme isteği: önce yanlışlıkla çıkmaya karşı uyarı, sonra motorun
  /// kuralı. Hikayede doğrudan yenilgi; insan rakipte rakibe sorulur.
  Future<void> _askRetreat() async {
    if (_s.isOver || widget.spectate) {
      Navigator.of(context).pop(_s.outcome?.winner == _me);
      return;
    }
    if (_s.pendingRetreat != null || _crit != null) return;
    if (!_humanTurn || _fx.busy) {
      _snack(
        tx('Çekilmek için sıranı bekle.', 'Wait for your turn to retreat.'),
      );
      return;
    }
    final left = Rules.maxRounds - _s.round + 1;
    final sure = await showParchmentDialog<bool>(
      context,
      title: tx('Korkaklık yapma!', 'Don\'t be a coward!'),
      message: tx(
        'Sadece $left tur kaldı. Savaştan çekilirsen yenilmiş sayılırsın.',
        'Only $left rounds left. If you retreat, you are counted as defeated.',
      ),
      actions: [
        ParchmentAction(tx('Yine de çekil', 'Retreat anyway'), true),
        ParchmentAction(
          tx('Savaşa dön', 'Back to battle'),
          false,
          primary: true,
        ),
      ],
    );
    if (sure != true || !mounted) return;
    final side = _s.current;
    setState(() {
      _selected = null;
      _mode = _Mode.none;
      _pendingMiracle = null;
    });
    if (!_apply(Retreat(side))) return;
    if (_s.pendingRetreat == null) return;
    if (_room != null) {
      // Bot sunucuda töreye uyar; cevabı odadan gelir.
    } else if (widget.vsBot) {
      // Bot töreye uyar: çekilmeye izin verir.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted)
        _apply(RetreatAnswer(side.other, allow: true), fromBot: true);
    } else if (_pvp != null) {
      _snack(
        tx(
          'Rakibine soruldu: çekilmene izin verecek mi?',
          'Your rival was asked: will they let you retreat?',
        ),
      );
    } else {
      await _askRetreatAnswer(side.other);
    }
  }

  /// Tek cihazda iki oyuncu: telefon rakibe verilir, rakip cevaplar.
  /// Ceza da ihtimali de gizlidir, metinde ima bile edilmez (Murat 30 Ara).
  Future<void> _askRetreatAnswer(Side answerer) async {
    final allow = await showParchmentDialog<bool>(
      context,
      barrierDismissible: false,
      title: tx('Rakibiniz kılıcını indirdi', 'Your rival lowered the sword'),
      message: tx(
        'Töre saldırmana müsaade etmez.\n\n'
            'İzin verirsen savaşı sen kazanırsın. Yine de saldırırsan '
            'töreyi çiğnemiş olursun.',
        'The töre does not allow you to attack.\n\n'
            'If you let them go, you win the battle. If you attack anyway, '
            'you break the töre.',
      ),
      actions: [
        ParchmentAction(tx('Yine de saldır', 'Attack anyway'), false),
        ParchmentAction(tx('Töreye uy', 'Honor the töre'), true, primary: true),
      ],
    );
    if (!mounted) return;
    final before = _log.length;
    _apply(RetreatAnswer(answerer, allow: allow ?? true), fromBot: true);
    // Töre cezalandırdı mı, göz mü yumdu: sonucu parşömenle göster.
    if (allow == false && mounted && _log.length > before) {
      _snack(_log.last, warn: true, seconds: 3.5);
    }
  }

  void _checkEnd() {
    final o = _s.outcome;
    if (o == null || _endShown) return;
    _endShown = true;
    _room?.finished = true;
    final pvp = _pvp;
    final san = pvp == null || _desync
        ? (_room?.ranked == true ? _room!.earnedSan() : Future<int?>.value())
        : pvp.finish(o.winner, _s.hash, _moves);
    _fx.idle().then((_) => san).then((sanDelta) async {
      if (!mounted || _desync) return;
      // Hazırlık maçı yalnız strateji içindir: gelişime dokunmaz.
      // Gelişim ve ganimeti sunucu hesaplar (Murat 20 Ara).
      final rewards = _noRewards ? null : await _awardRewards();
      if (!mounted) return;
      final xp = rewards?.xp ?? const <String, XpResult>{};
      final loot = rewards?.loot;
      final kind = widget.spectate
          ? tx(' · İzleyici', ' · Spectator')
          : _room?.ranked == true
          ? tx(
              ' · Sıralama${sanDelta == null ? '' : ' · Şan ${sanDelta >= 0 ? '+' : ''}$sanDelta'}',
              ' · Ranked${sanDelta == null ? '' : ' · Glory ${sanDelta >= 0 ? '+' : ''}$sanDelta'}',
            )
          : pvp == null
          ? (widget.practice && !widget.story
                ? tx(' · Hazırlık maçı', ' · Practice match')
                : '')
          : pvp.rewards
          ? tx(
              ' · Meydan okuma${sanDelta == null ? '' : ' · Şan ${sanDelta >= 0 ? '+' : ''}$sanDelta'}',
              ' · Challenge${sanDelta == null ? '' : ' · Glory ${sanDelta >= 0 ? '+' : ''}$sanDelta'}',
            )
          : tx(' · Dostluk maçı', ' · Friendly match');
      showBattleReport(
        context,
        state: _s,
        stats: _stats,
        xp: xp,
        loot: loot,
        kam: rewards?.kam,
        title: '${outcomeText(o)}$kind',
        sideNames: widget.sideNames != null
            ? widget.sideNames!
            : pvp != null
            ? {_me: tx('Senin takımın', 'Your team'), _foe: pvp.rivalName}
            : {
                Side.a: widget.vsBot
                    ? tx('Senin takımın', 'Your team')
                    : tx('1. oyuncu', 'Player 1'),
                Side.b: widget.vsBot
                    ? widget.botName
                    : tx('2. oyuncu', 'Player 2'),
              },
      ).then((again) {
        if (!mounted) return;
        if (again == true && pvp == null) {
          _again();
        } else {
          Navigator.of(context).pop(_s.outcome?.winner == _me);
        }
      });
    });
  }

  /// Maç sonu (Murat 20 Ara: hesaplar sunucuda): sunucu savaşı günlükten
  /// kendisi bitirir; XP, kam payı, uyum, çıkış canı ve ganimeti (rastgele
  /// parça, akçe, yenilen rakiplerin elementinden cevher) hesaplayıp yazar.
  /// Rapor sunucunun yazdığı sonuçtan çizilir.
  Future<({Map<String, XpResult> xp, LootResult? loot, KamResult? kam})?>
  _awardRewards() async {
    final pvp = _pvp;
    final res = pvp is PvpMatch ? pvp.earned : await _room?.earned();
    if (!mounted) return null;
    if (res == null) {
      _snack(
        tx(
          'Sonuç sunucudan okunamadı',
          'The result could not be read from the server',
        ),
        warn: true,
        seconds: 3.5,
      );
      return null;
    }
    final names = {
      for (final h in sandboxHeroes) h.def.id: heroDisplayName(h.def.id),
    };
    return (
      xp: {
        for (final e in res.heroes.entries)
          e.key: XpResult(
            gain: e.value.gain,
            levelBefore: e.value.levelBefore,
            levelAfter: e.value.levelAfter,
            tierBefore: e.value.tierBefore,
            tierAfter: e.value.tierAfter,
            bondBefore: e.value.bondBefore,
            bondAfter: e.value.bondAfter,
          ),
      },
      loot: res.loot.isEmpty
          ? null
          : LootResult(
              shards: {
                for (final e in res.loot.shards.entries)
                  names[e.key] ?? e.key: e.value,
              },
              akce: res.loot.akce,
              ore: {
                for (final e in res.loot.ore.entries)
                  elementName(e.key): e.value,
              },
              opened: [for (final id in res.opened) names[id] ?? id],
              ready: [
                for (final id in res.loot.shards.keys)
                  if (HeroProgress.canOpen(id)) names[id] ?? id,
              ],
            ),
      kam: KamResult(
        gain: res.kamGain,
        levelBefore: res.kamBefore,
        levelAfter: res.kamAfter,
        mertebe: mertebeFor(res.kamAfter).name,
        newMertebe: mertebeFor(res.kamBefore) != mertebeFor(res.kamAfter),
      ),
    );
  }

  /// "Tekrar": sunucu savaşında yeni oda açılır.
  Future<void> _again() async {
    final room = _room;
    if (room == null) {
      setState(_restart);
      return;
    }
    room.close();
    final next = await room.again();
    if (!mounted) return;
    if (next == null) {
      _snack(
        tx(
          'Savaş sunucuda açılamadı',
          'Could not open the battle on the server',
        ),
        warn: true,
        seconds: 3.5,
      );
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _room = next;
      _openChat();
      _restart();
    });
  }

  /// Oyuncunun hamlesi sunucuya gider; cevapta botun hamleleri gelir.
  void _sendToRoom(BattleRoom room, BattleAction action, int n) {
    room.send(action, n, onRetry: _connectionNote).then((r) {
      if (!mounted || room != _room) return;
      if (!r.ok) {
        debugPrint('battle_move $n: ${r.error}');
        _resync(room);
        return;
      }
      for (final m in r.moves) {
        _offerRoom(m);
      }
    });
  }

  /// Odadan (REST cevabı ya da yayın) gelen hamle. Kendi hamlemizse özet
  /// karşılaştırılır; botunkiyse sırayla oynatılır.
  void _offerRoom(RoomMove m) {
    if (!mounted) return;
    if (_resyncing) {
      // Günlük okunurken gelen hamle, savaş kurulunca sırasıyla oynanır.
      _roomPending[m.n] = m;
      return;
    }
    if (m.n <= _moves) {
      final mine = _hashAt[m.n];
      if (mine != null && m.hash != 0 && mine != m.hash) _resync(_room!);
      return;
    }
    _roomPending[m.n] = m;
    _drainRoom();
  }

  Future<void> _drainRoom() async {
    if (_roomDraining) return;
    _roomDraining = true;
    while (mounted && _roomPending.containsKey(_moves + 1) && !_resyncing) {
      await _fx.idle();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted || _resyncing) break;
      final m = _roomPending.remove(_moves + 1);
      if (m == null) break;
      final ok = _apply(m.action, fromBot: true, remote: true);
      if (!ok || (m.hash != 0 && m.hash != _s.hash)) {
        _roomDraining = false;
        _resync(_room!);
        return;
      }
    }
    _roomDraining = false;
  }

  void _connectionNote() {
    if (!mounted) return;
    _snack(
      tx(
        'Bağlantı koptu, yeniden bağlanılıyor',
        'Connection lost, reconnecting',
      ),
      warn: true,
      seconds: 3.5,
    );
  }

  /// Sunucudaki günlük; bağlantı yoksa gelene dek denenir. Kaybolan bir
  /// cevapta rakibin hamleleri olabilir, okunmazsa sıra onda takılı kalır.
  /// Ekran kapandıysa ya da yeni savaşa geçildiyse null.
  Future<List<T>?> _loadLog<T>(
    Future<List<T>?> Function() fetch,
    Battle of,
  ) async {
    for (var wait = 1; ; wait = min(wait * 2, 8)) {
      final log = await fetch();
      if (!mounted || of != _battle) return null;
      if (log != null) return log;
      _connectionNote();
      await Future<void>.delayed(Duration(seconds: wait));
      if (!mounted || of != _battle) return null;
    }
  }

  /// Savaşı günlükten baştan kurar (sessizce); ekran kaldığı yerden sürer.
  /// false: günlük bu uygulamanın kurallarıyla oynatılamadı.
  bool _rebuild(BattleSetup setup, List<(BattleAction, int)> log) {
    final battle = Battle.start(setup);
    _stats.reset();
    _stats.add(battle.state, battle.openingEvents);
    _hashAt.clear();
    var ok = true;
    for (final (i, (action, hash)) in log.indexed) {
      final r = battle.apply(action);
      if (!r.accepted) {
        ok = false;
        break;
      }
      _stats.add(battle.state, r.events);
      _hashAt[i + 1] = battle.state.hash;
      if (hash != 0 && hash != battle.state.hash) ok = false;
    }
    setState(() {
      _battle = battle;
      _crit = null;
      _moves = _hashAt.length;
      _rivalWait = 0;
      _roomPending.removeWhere((n, _) => n <= _moves);
      _fx.reset();
      // Seçili kahraman hâlâ oynayabiliyorsa seçimi düşürme.
      final sel = _selected == null ? null : _s.unitById(_selected!);
      final keep = sel != null && sel.onField && sel.side == _s.current;
      if (!keep) _selected = null;
      _target = null;
      _pendingMiracle = null;
      _mode = keep ? _Mode.attack : _Mode.none;
    });
    return ok;
  }

  /// Ekran sunucudan ayrıştı ya da bir hamlenin cevabı yolda kayboldu (ör.
  /// telefon mobil veriden Wi-Fi'ye geçti): savaş sunucudaki günlükten
  /// yeniden kurulur.
  Future<void> _resync(BattleRoom room) async {
    if (_resyncing) return;
    _resyncing = true;
    final log = await _loadLog(room.fetchLog, _battle);
    if (!mounted || log == null) return;
    _resyncing = false;
    _rebuild(room.setup, [for (final m in log) (m.action, m.hash)]);
    if (_moves < log.length) {
      // Uygulama sunucudan eski: kuralları tutmuyor, savaş sürdürülemez.
      _snack(
        tx(
          'Savaş sunucuyla uyuşmuyor. Oyunu güncelleyip yeniden başlat',
          'The battle does not match the server. Update the game and restart',
        ),
        warn: true,
        seconds: 5,
      );
    }
    _checkEnd();
    _drainRoom();
  }

  /// [_resync]'in PvP ve izleyici karşılığı. Günlük yine tutmuyorsa
  /// uygulama sunucudan eskidir ([_onDesync]).
  Future<void> _resyncPvp() async {
    final pvp = _pvp;
    if (pvp == null || _resyncing || _desync) return;
    _resyncing = true;
    final log = await _loadLog(pvp.fetchLog, _battle);
    if (!mounted || log == null) return;
    _resyncing = false;
    if (!_rebuild(widget.setup, log)) {
      _onDesync();
      return;
    }
    pvp.waitingForRival = !_s.isOver && _s.current != _me;
    _checkEnd();
  }

  Future<void> _maybeRunBot() async {
    if (!widget.vsBot || _botRunning || _room != null) return;
    if (_s.isOver || _s.current != Side.b) return;
    _botRunning = true;
    final tried = <String>{};
    final sira = _s.sira;
    var guard = 0;
    while (mounted && !_s.isOver && _s.current == Side.b && _s.sira == sira) {
      await _fx.idle();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) break;
      final action = guard++ > 40 ? Pass(Side.b) : _bot.next(_battle, tried);
      final res = _battle.apply(action);
      if (res.accepted) {
        setState(() => _record(res.events));
        _checkEnd();
      } else if (action is Pass) {
        break;
      }
    }
    _botRunning = false;
    if (mounted && !_s.isOver && _s.current == Side.b) _maybeRunBot();
  }

  // ---------------------------------------------------------------------
  // Dokunuşlar

  void _tapUnit(Unit u) {
    if (!_humanTurn || _s.isOver || _fx.busy) return;
    final me = _s.current;
    if (u.side == me) {
      if (_mode == _Mode.miracle &&
          miracleDefs[_pendingMiracle]!.target == MiracleTarget.ownUnit &&
          u.onField) {
        _apply(CastMiracle(me, miracle: _pendingMiracle!, targetId: u.id));
        return;
      }
      if (_mode == _Mode.swap && u.deployable) {
        _apply(Swap(me, fieldUnitId: _selected!, benchUnitId: u.id));
        return;
      }
      if (u.deployable) {
        final slot = _firstEmptySlot(me);
        if (slot == null) {
          _snack(
            tx(
              'Önce sahadan birini seçip "Takas" de.',
              'First pick someone on the field and tap "Swap".',
            ),
          );
        } else {
          _apply(Deploy(me, benchUnitId: u.id, slot: slot));
        }
        return;
      }
      if (u.onField) {
        setState(() {
          _target = null;
          if (_selected == u.id) {
            _selected = null;
            _mode = _Mode.none;
          } else {
            _selected = u.id;
            _mode = _Mode.attack;
            Sfx.instance.play(SfxSound.kartSec);
          }
        });
      }
      return;
    }
    // Düşman: hemen uygulanmaz, hedef seçilir; hedef şeridindeki butonla
    // onaylanır (Murat 17 Ara).
    if (!u.onField) return;
    final aims =
        (_mode == _Mode.attack || _mode == _Mode.toz) && _selected != null ||
        (_mode == _Mode.miracle &&
            miracleDefs[_pendingMiracle]!.target == MiracleTarget.enemyUnit);
    if (aims) {
      setState(() => _target = _target == u.id ? null : u.id);
      if (_target != null) Sfx.instance.play(SfxSound.kartSec);
    } else {
      Sfx.instance.play(SfxSound.uyari);
      _snack(tx('Önce kendi kahramanını seç.', 'Pick your own hero first.'));
    }
  }

  int? _firstEmptySlot(Side side) {
    for (var i = 0; i < Rules.fieldSlots; i++) {
      if (_s.sideOf(side).atSlot(i) == null) return i;
    }
    return null;
  }

  // Toast yerine (Murat 17 Ara): arenanın ortasında yükselip solan yazı,
  // tıpkı hasar sayıları gibi.
  final _notes = <_Note>[];
  int _noteSeq = 0;

  void _snack(String text, {bool warn = false, double seconds = 1.8}) {
    final n = _Note(
      _noteSeq++,
      text,
      warn ? const Color(0xFFFF8A6A) : Hud.bone,
      seconds,
    );
    setState(() => _notes.add(n));
    Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()), () {
      if (mounted) setState(() => _notes.remove(n));
    });
  }

  Widget _noteLayer() => IgnorePointer(
    child: Align(
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in _notes)
              TweenAnimationBuilder<double>(
                key: ValueKey(n.id),
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: (n.seconds * 1000).round()),
                builder: (context, k, child) => Transform.translate(
                  offset: Offset(0, -46 * k),
                  child: Opacity(
                    opacity: k < 0.12
                        ? k / 0.12
                        : (k > 0.7 ? (1 - (k - 0.7) / 0.3) : 1.0),
                    child: child,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    n.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      height: 1.2,
                      color: n.color,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 6),
                        Shadow(color: Colors.black, blurRadius: 2),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  void _useToz(Unit u, int index) {
    final toz = u.tozAt(index);
    if (toz == null) return;
    if (toz.target == TozTarget.enemy) {
      setState(() {
        _mode = _Mode.toz;
        _tozIndex = index;
        _target = null;
      });
      _snack(
        tx(
          '${tozName(toz.id)}: hedef düşmanı seç.',
          '${tozName(toz.id)}: pick the target enemy.',
        ),
      );
    } else if (toz.target == TozTarget.ally ||
        toz.target == TozTarget.enemyResting) {
      _pickTozTarget(u, index, toz);
    } else {
      _apply(UseToz(_s.current, unitId: u.id, index: index));
    }
  }

  /// Dost ya da kenardaki düşman hedefli Töz: aday listesi parşömende.
  Future<void> _pickTozTarget(Unit u, int index, TozDef toz) async {
    final candidates = toz.target == TozTarget.ally
        ? _s.sideOf(u.side).field.toList()
        : _s
              .sideOf(u.side.other)
              .units
              .where(
                (x) =>
                    x.location == UnitLocation.withdrawn &&
                    !x.banished &&
                    x.isAlive,
              )
              .toList();
    if (candidates.isEmpty) {
      _snack(
        tx(
          '${tozName(toz.id)}: uygun hedef yok.',
          '${tozName(toz.id)}: no valid target.',
        ),
      );
      return;
    }
    final picked = await showParchmentSheet<String>(
      context,
      title: tozName(toz.id).toUpperCase(),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          for (final c in candidates)
            ParchmentRow(
              title: unitName(_s, c.id),
              subtitle: tx(
                '${kamNum(c.hp)}/${kamNum(c.maxHp)} can',
                '${kamNum(c.hp)}/${kamNum(c.maxHp)} health',
              ),
              onTap: () => Navigator.of(ctx).pop(c.id),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    _apply(UseToz(_s.current, unitId: u.id, index: index, targetId: picked));
  }

  Future<void> _openMiracles() async {
    final picked = await showParchmentSheet<MiracleId>(
      context,
      title: tx('MUCİZELER', 'MIRACLES'),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          // Yalnız açılmış mucizeler listelenir; açılmamış tengri başlığı
          // da görünmez (Murat 20 Ara).
          for (final t in Tengri.values)
            if (_s
                .sideOf(_s.current)
                .availableMiracles
                .any((m) => miracleDefs[m]!.tengri == t)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
                child: Text(
                  tengriName(t).toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Cinzel',
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    letterSpacing: 1,
                    color: KamColors.kilimRed,
                  ),
                ),
              ),
              for (final m in miracleDefs.values.where(
                (d) =>
                    d.tengri == t &&
                    _s.sideOf(_s.current).availableMiracles.contains(d.id),
              ))
                () {
                  // Kut'u yetmeyen, kullanılmış ya da şu an uygulanamayan
                  // mucize seçilemez; nedeni altında yazar (Murat 17 Ara).
                  final block = _battle.miracleBlocker(m.id);
                  return ParchmentRow(
                    enabled: block == null,
                    leading: uiImage(
                      block == null
                          ? UiAsset.miracleReady
                          : UiAsset.miracleCharging,
                      cacheWidth: 120,
                    ),
                    title: '${miracleName(m.id)} · ${m.kutCost} Kut',
                    subtitle: block == null
                        ? miracleDesc(m.id)
                        : block.code == RejectionCode.miracleLocked
                        // Etki grupları 5/10/15. tur sonrası açılır.
                        ? tx(
                            '${_battle.miracleOpensAtRound(m.id)}. turda açılır. '
                                '${miracleDesc(m.id)}',
                            'Opens in round ${_battle.miracleOpensAtRound(m.id)}. '
                                '${miracleDesc(m.id)}',
                          )
                        : '${rejectionText(block)} ${miracleDesc(m.id)}',
                    onTap: () => Navigator.of(ctx).pop(m.id),
                  );
                }(),
            ],
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final def = miracleDefs[picked]!;
    if (def.target == MiracleTarget.none) {
      _apply(CastMiracle(_s.current, miracle: picked));
    } else {
      setState(() {
        _mode = _Mode.miracle;
        _pendingMiracle = picked;
        _target = null;
      });
      _snack(
        def.target == MiracleTarget.enemyUnit
            ? tx(
                '${miracleName(picked)}: düşman seç.',
                '${miracleName(picked)}: pick an enemy.',
              )
            : tx(
                '${miracleName(picked)}: kurban edilecek kendi kahramanını seç.',
                '${miracleName(picked)}: pick your own hero to sacrifice.',
              ),
      );
    }
  }

  // ---------------------------------------------------------------------
  // Çizim (A düzeni: rakip şeridi, arena ya da kart görünümü, hedef şeridi,
  // alt panel). Parçalar battle_hud.dart'ta.

  Unit? get _targetUnit {
    final t = _target == null ? null : _s.unitById(_target!);
    return t != null && t.onField ? t : null;
  }

  /// Alt paneldeki yedekler ve Kut kimin: sırası gelen insan oyuncu, bot
  /// oynarken biz.
  Side get _panelSide => _humanTurn ? _s.current : _me;

  @override
  Widget build(BuildContext context) {
    _tutOnUi();
    final sel = _selected == null ? null : _s.unitById(_selected!);
    return PopScope(
      canPop: _s.isOver,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askRetreat();
      },
      child: Stack(
        key: _tutStackKey,
        children: [
          _scaffold(sel),
          if (widget.coach?.tutorial.isNotEmpty ?? false) _tutLayer(),
          if (_crit case final c?) _critLayer(c.targetId),
        ],
      ),
    );
  }

  Widget _scaffold(Unit? sel) => Scaffold(
    backgroundColor: Hud.leatherDeep,
    // Klavye yalnız sohbet sayfasında açılır; arkadaki arena sıkışmasın.
    resizeToAvoidBottomInset: false,
    body: SafeArea(
      child: Column(
        children: [
          _narrow(
            _tutMark(TutAnchor.opponentBar, _opponentBar(_panelSide.other)),
          ),
          Expanded(
            child: Stack(
              key: _tutKeys[TutAnchor.arena],
              fit: StackFit.expand,
              children: [
                _arena(),
                _heavyLayer(),
                if (_chat case final chat?) _chatLayer(chat),
                _noteLayer(),
                _cueLayer(),
                _tipLayer(),
              ],
            ),
          ),
          _narrow(_actionPanel(sel)),
        ],
      ),
    ),
  );

  // ---------------------------------------------------------------------
  // Adım adım öğretici

  final _tutKeys = {for (final a in TutAnchor.values) a: GlobalKey()};
  final _tutStackKey = GlobalKey();
  int _tut = 0;

  Widget _tutMark(TutAnchor a, Widget child) =>
      KeyedSubtree(key: _tutKeys[a], child: child);

  /// Sıradaki öğretici adımı; durumu tutmayan adımlar atlanır. Yalnız ilk
  /// savaşta (yeniden başlatınca öğretici yok).
  TutStep? get _tutStep {
    final steps = widget.coach?.tutorial ?? const <TutStep>[];
    if (_restarts != 1) return null;
    while (_tut < steps.length && (steps[_tut].skipIf?.call(_s) ?? false)) {
      _tut++;
    }
    if (steps.isNotEmpty) PlayLog.instance.tutorialAt(_tut);
    return _tut < steps.length ? steps[_tut] : null;
  }

  void _tutOnAction(BattleAction a) {
    if (_tutStep?.wait case TutAction(:final test) when test(a)) {
      _tut++;
    }
  }

  /// Öğretici bir kahramanla hamle beklerken seçim düşmüşse geri getirir:
  /// yalnız aydınlanan yere dokunulabildiği için oyuncu kendisi seçemez.
  void _tutKeepSelection() {
    final step = _tutStep;
    if (step == null || step.wait is TutSelect || _selected != null) return;
    if (!_humanTurn || _s.isOver || _mode != _Mode.none) return;
    for (final st in widget.coach!.tutorial.take(_tut).toList().reversed) {
      if (st.wait case TutSelect(:final unitId)) {
        final u = _s.unitById(unitId);
        if (u != null && u.onField && u.side == _s.current) {
          _selected = unitId;
          _mode = _Mode.attack;
        }
        return;
      }
    }
  }

  /// Seçim/hedef adımları: durum istenene geldiyse geçer.
  void _tutOnUi() {
    _tutKeepSelection();
    switch (_tutStep?.wait) {
      case TutSelect(:final unitId) when _selected == unitId:
        _tut++;
      case TutTarget() when _target != null:
        _tut++;
      default:
    }
  }

  Rect? _tutHole(TutStep st) {
    final root = _tutStackKey.currentContext?.findRenderObject();
    if (root is! RenderBox || !root.hasSize) return null;
    Rect? of(TutAnchor a) {
      final b = _tutKeys[a]!.currentContext?.findRenderObject();
      if (b is! RenderBox || !b.attached || !b.hasSize) return null;
      return b.localToGlobal(Offset.zero, ancestor: root) & b.size;
    }

    if (st.unitId case final id? when !_cardView) {
      final area = of(TutAnchor.arena);
      final r = area == null ? null : arenaUnitBounds(_fx, area.size, id);
      if (r != null) return r.shift(area!.topLeft);
    }
    final a = st.anchor ?? (st.unitId != null ? TutAnchor.arena : null);
    if (a == null) return null;
    // Düğme ekranda yoksa (ör. hedef kalkınca şerit kaybolur) hamle için
    // arena açık kalır ki oyuncu yeniden seçebilsin.
    return of(a) ?? (st.wait is TutNext ? null : of(TutAnchor.arena));
  }

  Widget _tutLayer() {
    final coach = widget.coach!;
    return ValueListenableBuilder<double>(
      valueListenable: _clock,
      builder: (context, t, _) {
        final st = _tutStep;
        if (st == null ||
            !_humanTurn ||
            _fx.busy ||
            _crit != null ||
            _s.isOver) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: TutorialOverlay(
              step: st,
              hole: _tutHole(st),
              speaker: coach.name,
              face: coach.portrait == null
                  ? const Icon(Icons.person, color: Hud.boneDim)
                  : _CoachFace(coach),
              onNext: () => setState(() => _tut++),
              pulse: (t % 1.4) / 1.4,
            ),
          ),
        );
      },
    );
  }

  /// Üst şerit: rakibin avatarı, adı, sahadaki toplam can, yedekleri, Kut'u.
  Widget _opponentBar(Side side) {
    final st = _s.sideOf(side);
    final f = st.field.toList();
    // Sahada düşmüşler 0 canla sayılır: ölüm oranı yükseltmez (Murat 20 Ara).
    final hpSet = st.fieldWithFallen.toList();
    final maxHp = hpSet.fold<int>(0, (a, u) => a + u.maxHp);
    final hp = hpSet.fold<int>(0, (a, u) => a + u.hp);
    final ratio = maxHp == 0 ? 0.0 : hp / maxHp;
    final lead = f.isNotEmpty
        ? f.first
        : (st.units.isEmpty ? null : st.units.first);
    final lost = st.units.where((u) => u.location == UnitLocation.dead).length;
    final name = widget.sideNames?[side] != null
        ? kamUpper(context, widget.sideNames![side]!)
        : _pvp != null
        ? (side == _me ? tx('SEN', 'YOU') : kamUpper(context, _pvp!.rivalName))
        : widget.vsBot
        ? kamUpper(context, widget.botName)
        : (side == Side.a
              ? tx('1. OYUNCU', 'PLAYER 1')
              : tx('2. OYUNCU', 'PLAYER 2'));
    final row = Row(
      children: [
        RoundFace(lead, size: 46),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: Hud.bone,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    percentText((ratio * 100).round()),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 11,
                      color: Hud.boneDim,
                    ),
                  ),
                  if (lost > 0) ...[
                    const SizedBox(width: 8),
                    const BalbalIcon(size: 13),
                    const SizedBox(width: 2),
                    Text(
                      '$lost',
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontSize: 11,
                        color: Hud.boneDim,
                      ),
                    ),
                  ],
                  ..._sideEffects(st),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 130,
                child: HpBar(ratio, color: Hud.red, height: 7),
              ),
            ],
          ),
        ),
        Flexible(child: _benchRow(side, size: 34)),
        const SizedBox(width: 6),
        KutOrb(
          st.kut,
          size: 36,
          onTap: () => showKutNote(context, _battle, side),
        ),
      ],
    );
    // Murat'ın savaş üst şeridi: deri, altta kilim ve perçinli bronz şerit.
    if (UiAssets.instance.has(UiAsset.battleTopBar)) {
      return SizedBox(
        height: 76,
        child: NineSlice(
          UiAsset.battleTopBar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 5, 16, 25),
            child: row,
          ),
        ),
      );
    }
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Hud.leather, Color(0xFF1B120C)],
        ),
        border: Border(bottom: BorderSide(color: Hud.bronze, width: 2)),
      ),
      child: row,
    );
  }

  List<Widget> _sideEffects(SideState st) => [
    for (final e in st.effects)
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: HudMark(
          e.kind == SideEffectKind.tozLock ? Icons.lock : Icons.block,
          tooltip: '${sourceName(e.source)} (${e.ticksLeft})',
        ),
      ),
    if (st.passivesSuppressed)
      Padding(
        padding: EdgeInsets.only(left: 4),
        child: HudMark(
          Icons.nightlight,
          tooltip: tx(
            'Kargaşa bedeli: pasifler söndü',
            'Price of Chaos: passives went dark',
          ),
          color: Color(0xFFB58BD6),
        ),
      ),
  ];

  /// Geniş ekranda (katlanabilir açık, tablet) şerit ve panel telefon
  /// genişliğinde ortalanır; arena tüm genişliği kullanır.
  Widget _narrow(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: child,
    ),
  );

  /// Yedek yuvaları; sığmazsa yana kayar.
  Widget _benchRow(Side side, {required double size}) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: _benchSlots(side, size: size),
    ),
  );

  /// Yedektekiler ve dinlenenler (kalan sırayla).
  List<Widget> _benchSlots(Side side, {required double size}) {
    final st = _s.sideOf(side);
    final out = <Widget>[];
    for (final u in st.deployable) {
      out.add(
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: BenchSlot(
            unit: u,
            size: size,
            highlight: _mode == _Mode.swap && side == _s.current,
            onTap: () => _tapUnit(u),
          ),
        ),
      );
    }
    for (final u in st.units) {
      if (u.location != UnitLocation.withdrawn || u.deployable) continue;
      out.add(
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: BenchSlot(
            unit: u,
            size: size,
            resting: u.banished
                ? 0
                : (Rules.restSiraToReturn - u.restedSira).clamp(0, 99),
          ),
        ),
      );
    }
    return out;
  }

  Set<Side> get _targetable {
    final targetable = <Side>{};
    final enemy = _s.current.other;
    if (_mode == _Mode.attack ||
        _mode == _Mode.toz ||
        (_mode == _Mode.miracle &&
            miracleDefs[_pendingMiracle]!.target == MiracleTarget.enemyUnit)) {
      targetable.add(enemy);
    }
    if (_mode == _Mode.miracle &&
        miracleDefs[_pendingMiracle]!.target == MiracleTarget.ownUnit) {
      targetable.add(_s.current);
    }
    return targetable;
  }

  /// İzleyicide sıradaki oyuncunun adı ("X OYNUYOR").
  String? get _spectatedTurn {
    final names = widget.sideNames;
    final name = names == null ? null : names[_s.current];
    if (!widget.spectate || name == null) return null;
    final n = kamUpper(context, name);
    return tx('$n OYNUYOR', '$n\'S TURN');
  }

  Widget _arena() {
    final targetable = _targetable;
    if (!_fx.busy) _fx.sync();
    final interactive = _humanTurn && !_fx.busy;
    final ready = <String>{
      if (interactive)
        for (final u in _s.sideOf(_s.current).field)
          if (_battle.canAttackVisible(u.id)) u.id,
    };
    final myTurn = _humanTurn && !_s.isOver;
    final turnText = _s.isOver
        ? tx('SAVAŞ BİTTİ', 'BATTLE OVER')
        : (myTurn
              ? tx('SIRA SENDE', 'YOUR TURN')
              : _spectatedTurn ?? tx('RAKİP OYNUYOR', 'RIVAL\'S TURN'));
    Widget pill(String text, {bool strong = false}) {
      final label = Text(
        text,
        style: TextStyle(
          fontFamily: 'Cinzel',
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: strong ? Hud.gold : Hud.bone,
          shadows: const [Shadow(blurRadius: 3)],
        ),
      );
      // Murat'ın Töz butonu çerçevesi: sıra bizdeyse parıltılı.
      final frame = strong ? UiAsset.tozButtonGlow : UiAsset.tozButtonNormal;
      if (UiAssets.instance.has(frame)) {
        return SizedBox(
          height: 38,
          child: NineSlice(
            frame,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(widthFactor: 1, child: label),
            ),
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: strong ? const Color(0xFFC8892E) : const Color(0xCC150D08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Hud.bronze),
        ),
        child: label,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_cardView)
          LayoutBuilder(
            // Ağır darbe şeridi üstteki kartları örtmesin (alçak alanda
            // şerit zaten alttadır).
            builder: (context, area) => Padding(
              padding: EdgeInsets.only(
                top: _showHeavy && area.maxHeight >= _shortArena
                    ? HeavyBar.height
                    : 0,
              ),
              child: CardBoard(
                state: _s,
                top: _panelSide.other,
                selectedId: _selected,
                targetId: _targetUnit?.id,
                targetable: interactive ? targetable : const {},
                ready: ready,
                onTap: _tapUnit,
              ),
            ),
          )
        else
          _arenaView(targetable, ready),
        Positioned(
          top: 8,
          left: 10,
          right: 10,
          child: Row(
            children: [
              _tutMark(
                TutAnchor.retreat,
                HudSquare(
                  tooltip: widget.spectate
                      ? tx('İzlemeyi bırak', 'Stop watching')
                      : tx('Savaştan çekil', 'Retreat from battle'),
                  onTap: _askRetreat,
                  child: _hudIcon(UiAsset.battleIconRetreat, Icons.flag),
                ),
              ),
              const SizedBox(width: 6),
              _tutMark(
                TutAnchor.viewToggle,
                HudSquare(
                  tooltip: _cardView
                      ? tx('Arena görünümü', 'Arena view')
                      : tx('Kart görünümü', 'Card view'),
                  onTap: () => setState(() => _cardView = !_cardView),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 20,
                        child:
                            uiImage(
                              _cardView
                                  ? UiAsset.battleIconArena
                                  : UiAsset.battleIconCards,
                              cacheWidth: 80,
                            ) ??
                            Icon(
                              _cardView ? Icons.landscape : Icons.style,
                              size: 15,
                              color: Hud.bone,
                            ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _cardView ? 'ARENA' : tx('KART', 'CARDS'),
                        style: const TextStyle(
                          fontFamily: 'Cinzel',
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                          color: Hud.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: IgnorePointer(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        pill(
                          tx(
                            'TUR ${_s.round} / ${Rules.maxRounds}',
                            'ROUND ${_s.round} / ${Rules.maxRounds}',
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Yalçuk sahadaysa ay evresi görünür (Dolunay pasifi).
                        if ([
                          ..._s.sideOf(Side.a).field,
                          ..._s.sideOf(Side.b).field,
                        ].any(
                          (u) =>
                              u.def.passive?.kind == PassiveKind.fullMoonGuard,
                        )) ...[
                          pill(
                            _battle.isFullMoon
                                ? tx('DOLUNAY', 'FULL MOON')
                                : tx(
                                    'DOLUNAYA ${Rules.moonCycle - _s.round % Rules.moonCycle}',
                                    'FULL MOON IN ${Rules.moonCycle - _s.round % Rules.moonCycle}',
                                  ),
                            strong: _battle.isFullMoon,
                          ),
                          const SizedBox(width: 6),
                        ],
                        pill(turnText, strong: myTurn),
                        if (_humanTurn && !_s.isOver && !widget.story) ...[
                          const SizedBox(width: 6),
                          _siraRing(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _tutMark(
                TutAnchor.log,
                HudSquare(
                  tooltip: _chat == null
                      ? tx('Günlük', 'Log')
                      : tx('Sohbet ve günlük', 'Chat and log'),
                  onTap: _openLog,
                  child: _hudIcon(UiAsset.battleIconLog, Icons.menu_book),
                ),
              ),
            ],
          ),
        ),
        if (_targetUnit case final t?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _tutMark(TutAnchor.targetStrip, _targetStrip(t)),
          ),
      ],
    );
  }

  Widget _hudIcon(UiAsset a, IconData fallback) => SizedBox.square(
    dimension: 30,
    child:
        uiImage(a, cacheWidth: 120) ??
        Icon(fallback, size: 18, color: Hud.gold),
  );

  /// Hedef şeridi: seçilen düşman, takım/element üstünlüğü, tahmini hasar ve
  /// onay butonu (saldırı, Töz ya da mucize).
  Widget _targetStrip(Unit t) {
    final me = _selected == null ? null : _s.unitById(_selected!);
    final enabled = _humanTurn && !_s.isOver && !_fx.busy;
    String label;
    String? info;
    // Saldırıda öz çarpanı ve tahmini hasar ayrı hücrelerde (Murat 18 Ara:
    // tek satırda noktayla kesiliyordu).
    double? mult;
    String? dmg;
    VoidCallback? go;
    switch (_mode) {
      case _Mode.attack when me != null:
        final power = _powerOn;
        label = power ? tx('GÜÇLÜ VUR', 'POWER HIT') : tx('SALDIR', 'ATTACK');
        mult = Battle.elementMultiplier(me.def.element, t.def.element);
        dmg = kamNum(attackPreview(_battle, me, t, power: power).damage);
        // Saldırı hakkı bitmişse buton pasif; uyarı göstermeye gerek yok.
        go = _battle.canAttackVisible(me.id)
            ? () => _apply(
                Attack(
                  _s.current,
                  attackerId: me.id,
                  targetId: t.id,
                  power: power,
                ),
              )
            : null;
      case _Mode.toz when me != null:
        final toz = me.tozAt(_tozIndex);
        label = 'TÖZ';
        info = toz == null ? null : tozName(toz.id);
        go = () => _apply(
          UseToz(_s.current, unitId: me.id, index: _tozIndex, targetId: t.id),
        );
      case _Mode.miracle when _pendingMiracle != null:
        label = tx('MUCİZE', 'MIRACLE');
        info = miracleName(_pendingMiracle!);
        go = () => _apply(
          CastMiracle(_s.current, miracle: _pendingMiracle!, targetId: t.id),
        );
      default:
        return const SizedBox.shrink();
    }
    final ratio = t.maxHp == 0 ? 0.0 : t.hp / t.maxHp;
    return _stripShell(
      Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Hud.leather,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Hud.red, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: HeroFace(t),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        heroName(t).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Cinzel',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: Color(0xFFF08A6A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    ElementBadge(t.def.element, size: 16),
                    const SizedBox(width: 3),
                    RoleBadge(t.def.role, size: 16),
                    const SizedBox(width: 3),
                    Expanded(child: HeroBadges(_battle, t, size: 18)),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _statCell(
                        Icons.favorite,
                        KamColors.kilimRed,
                        percentText((ratio * 100).round()),
                      ),
                    ),
                    if (mult != null && mult != 1) ...[
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 3,
                        child: _statCell(
                          mult > 1 ? Icons.arrow_upward : Icons.arrow_downward,
                          mult > 1
                              ? const Color(0xFF7FD06A)
                              : const Color(0xFFE0704A),
                          '${elementName(me!.def.element)} ×${_fmt(mult)}',
                        ),
                      ),
                    ],
                    if (dmg != null) ...[
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 3,
                        child: Semantics(
                          button: true,
                          label: tx('Hasar dökümü', 'Damage breakdown'),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => showDamageSheet(
                              context,
                              _battle,
                              me!,
                              t,
                              power: _powerOn,
                            ),
                            // Bilgi simgesi: dokununca hasarın dökümü açılır.
                            child: _statCell(Icons.info_outline, Hud.gold, dmg),
                          ),
                        ),
                      ),
                    ],
                    if (info != null) ...[
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 4,
                        child: _statCell(Icons.auto_awesome, Hud.gold, info),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          HudButton(
            onPressed: enabled ? go : null,
            title: label,
            width: 100,
            height: 46,
            fill: const [Color(0xFFD9472B), Color(0xFF7A1F12)],
            accent: const Color(0xFFF0A070),
            textColor: Colors.white,
            frames: HudFrames.attack,
          ),
        ],
      ),
    );
  }

  /// Hedef şeridinin zemini: Murat'ın deri şeridi (9-slice) ya da degrade.
  Widget _stripShell(Widget child) {
    final fade = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0x00150D08), Color(0xEE150D08)],
        stops: [0, UiAssets.instance.has(UiAsset.targetStrip) ? 0.6 : 0.35],
      ),
    );
    if (!UiAssets.instance.has(UiAsset.targetStrip)) {
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
        decoration: fade,
        child: child,
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      decoration: fade,
      child: NineSlice(
        UiAsset.targetStrip,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(30, 9, 26, 9),
          child: child,
        ),
      ),
    );
  }

  static String _fmt(double v) => v
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0$'), '')
      .replaceAll('.', appIsTurkish ? ',' : '.');

  Widget _arenaView(Set<Side> targetable, Set<String> ready) {
    return ArenaView(
      fx: _fx,
      clock: _clock,
      battle: _battle,
      selectedId: _selected,
      targetable: _humanTurn && !_fx.busy ? targetable : const {},
      targetId: _targetUnit?.id,
      ready: ready,
      onTap: (id) {
        final u = _s.unitById(id);
        if (u != null) _tapUnit(u);
      },
      speech: _speech.current,
    );
  }

  /// Günlük, İşaretler sözlüğü ve varsa savaşın sohbeti aynı parşömende,
  /// üstte sekmeler. İzleyicide sohbet açılır.
  void _openLog() {
    final chat = _chat;
    var page = chat != null && widget.spectate ? _LogTab.chat : _LogTab.log;
    showParchmentSheet<void>(
      context,
      maxHeightFactor: 0.7,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget tab(String t, _LogTab p) {
            final on = page == p;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => set(() => page = p),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: on ? KamColors.kilimRed : Colors.black26,
                        width: on ? 2.5 : 1,
                      ),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t,
                      style: TextStyle(
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: on ? KamColors.kilimRed : KamColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (chat != null) tab(tx('SOHBET', 'CHAT'), _LogTab.chat),
                  tab(tx('GÜNLÜK', 'LOG'), _LogTab.log),
                  tab(tx('İŞARETLER', 'SIGNS'), _LogTab.signs),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: switch (page) {
                  _LogTab.chat => BattleChatView(chat!),
                  _LogTab.log => _logView(),
                  _LogTab.signs => const GlossaryView(),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _logView() {
    return ListView.builder(
      shrinkWrap: true,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: _log.length,
      itemBuilder: (_, i) {
        final line = _log[_log.length - 1 - i];
        final header = line.startsWith('—');
        return Text(
          line,
          style: TextStyle(
            fontSize: header ? 13 : 12.5,
            height: header ? 2 : 1.35,
            color: header ? KamColors.kilimRed : KamColors.ink,
            fontWeight: header ? FontWeight.w800 : FontWeight.normal,
          ),
        );
      },
    );
  }

  /// Güçlü vuruş yalnız Kut yetiyorsa açık sayılır.
  bool get _powerOn =>
      _power &&
      _battle.tactics &&
      _s.sideOf(_s.current).kut >= Rules.powerStrikeCost;

  /// Ortak Kut hamleleri olan savaşta, takımda kullanılabilecek hiçbir Töz ya
  /// da evrim yoksa boş düğme satırı gösterilmez.
  bool get _hasSkills =>
      !_battle.tactics ||
      _s
          .sideOf(_panelSide)
          .units
          .any(
            (u) =>
                u.ownedTier > 1 ||
                u.gear.manual != null ||
                u.tozUnlocked(1) ||
                u.tozUnlocked(2),
          );

  Widget _actionPanel(Unit? sel) {
    final enabled = _humanTurn && !_s.isOver && !_fx.busy;
    final mine = sel != null && sel.side == _s.current && sel.onField;
    final side = _s.sideOf(_panelSide);
    String hint;
    if (!enabled) {
      hint = _s.isOver
          ? tx('Savaş bitti', 'Battle over')
          : widget.spectate
          ? tx('İzliyorsun', 'You are watching')
          : (_humanTurn ? '…' : tx('Rakip oynuyor…', 'Rival is playing…'));
    } else if (_mode == _Mode.swap) {
      hint = tx('Yerine geçecek yedeği seç.', 'Pick the reserve to bring in.');
    } else if (_mode == _Mode.toz) {
      hint = tx(
        'Töz hedefi: düşmana dokun, sonra Töz.',
        'Töz target: tap an enemy, then Töz.',
      );
    } else if (_mode == _Mode.miracle) {
      hint = tx('Mucize hedefini seç.', 'Pick the miracle target.');
    } else if (_s
        .sideOf(_s.current)
        .field
        .every((u) => !_battle.canAttackVisible(u.id))) {
      hint = tx(
        'Saldıracak kimse kalmadı: Töz, evrim, mucize ya da sırayı bitir.',
        'Nobody left to attack: use Töz, evolve, cast a miracle or end the turn.',
      );
    } else if (mine && _powerOn) {
      hint = tx(
        'Güçlü vuruş hazır: hedefe dokun, sonra Güçlü Vur',
        'Power strike ready: tap a target, then Power Hit',
      );
    } else if (mine) {
      hint = tx('Hedefe dokun, sonra Saldır', 'Tap a target, then Attack');
    } else {
      hint = tx(
        'Kendi kahramanını seç · yedeğe dokun: boş yuvaya sür',
        'Pick your hero · tap a reserve: deploy to an empty slot',
      );
    }
    final kut = _s.sideOf(_s.current).kut;
    final cancel = _mode != _Mode.none && _mode != _Mode.attack;
    return HudPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 74,
            child: Row(
              children: [
                Expanded(
                  child: _tutMark(
                    TutAnchor.selectedCard,
                    _selectedCard(mine ? sel : null),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  children: [
                    Expanded(
                      child: _tutMark(
                        TutAnchor.swap,
                        _swapButton(mine, enabled, cancel),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: _tutMark(
                        TutAnchor.withdraw,
                        HudButton(
                          onPressed: enabled && mine && !cancel
                              ? () =>
                                    _apply(Withdraw(_s.current, unitId: sel.id))
                              : null,
                          title: tx('Çek', 'Withdraw'),
                          width: 70,
                          height: double.infinity,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_battle.tactics) ...[
            SizedBox(
              height: 56,
              child: TacticRow(
                battle: _battle,
                unit: mine ? sel : null,
                enabled: enabled && !cancel,
                power: _powerOn,
                onPower: () => setState(() => _power = !_power),
                onGuard: () => _apply(Guard(_s.current, unitId: sel!.id)),
              ),
            ),
            if (_hasSkills) const SizedBox(height: 8),
          ],
          if (_hasSkills)
            SizedBox(
              height: 56,
              child: Row(
                children:
                    [
                        for (final i in [1, 2])
                          Expanded(
                            child: _tutMark(
                              i == 1 ? TutAnchor.toz1 : TutAnchor.toz2,
                              _tozButton(mine ? sel : null, i, enabled, kut),
                            ),
                          ),
                        // Takılı takım Töz'ü (Murat 19 Ara) yalnız varsa.
                        if (mine && sel.gear.manual != null)
                          Expanded(child: _tozButton(sel, 3, enabled, kut)),
                        Expanded(
                          child: _tutMark(
                            TutAnchor.evolve,
                            _evolveButton(mine ? sel : null, enabled, kut),
                          ),
                        ),
                      ].expand((w) => [w, const SizedBox(width: 8)]).toList()
                      ..removeLast(),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _benchRow(_panelSide, size: 44),
                  ),
                ),
                const SizedBox(width: 8),
                _tutMark(
                  TutAnchor.kut,
                  KutOrb(
                    side.kut,
                    onTap: () => showKutNote(context, _battle, _panelSide),
                  ),
                ),
                const SizedBox(width: 8),
                // Hiç mucizesi açılmamış oyuncuya düğme hiç görünmez
                // (Murat 20 Ara: spoiler olmasın).
                if (side.availableMiracles.isNotEmpty) ...[
                  _tutMark(TutAnchor.miracle, _miracleButton(enabled)),
                  const SizedBox(width: 6),
                ],
                _tutMark(
                  TutAnchor.endTurn,
                  HudButton(
                    onPressed: enabled
                        ? () {
                            setState(() {
                              _selected = null;
                              _target = null;
                              _mode = _Mode.none;
                            });
                            _apply(Pass(_s.current));
                          }
                        : null,
                    title: tx('SIRAYI BİTİR', 'END TURN'),
                    width: 108,
                    height: 52,
                    fill: const [Color(0xFFC8892E), Color(0xFF8A5420)],
                    accent: Hud.gold,
                    textColor: Hud.gold,
                    frames: HudFrames.toz,
                    // Saldıracak kimse kalmayınca sırayı bitirmeye çağırır.
                    glow: _s
                        .sideOf(_s.current)
                        .field
                        .every((u) => !_battle.canAttackVisible(u.id)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          _tutMark(
            TutAnchor.hint,
            Text(
              hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontSize: 10.5,
                color: Hud.boneDim,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mucize düğmesi: Murat'ın kemik pençeli küresi (hazır / beklemede).
  Widget _miracleButton(bool enabled) {
    final art = uiImage(
      enabled ? UiAsset.miracleReady : UiAsset.miracleCharging,
      cacheWidth: 200,
    );
    if (art == null) {
      return HudButton(
        onPressed: enabled ? _openMiracles : null,
        title: tx('Mucize', 'Miracle'),
        icon: Icons.auto_awesome,
        accent: Hud.sky,
        subtitleColor: const Color(0xFFBCDCF0),
        width: 56,
        height: 48,
      );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: tx('Mucize', 'Miracle'),
      child: GestureDetector(
        onTap: enabled ? _openMiracles : null,
        child: SizedBox(
          width: 58,
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: art),
              Positioned(
                bottom: 1,
                child: Text(
                  tx('Mucize', 'Miracle'),
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: enabled ? Hud.bone : Hud.boneDim,
                    shadows: const [
                      Shadow(blurRadius: 3),
                      Shadow(blurRadius: 3),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _swapButton(bool mine, bool enabled, bool cancel) => HudButton(
    onPressed: cancel
        ? () => setState(() {
            _mode = _selected == null ? _Mode.none : _Mode.attack;
            _pendingMiracle = null;
            _target = null;
          })
        : (enabled && mine && _s.sideOf(_s.current).deployable.isNotEmpty
              ? () => setState(() {
                  _mode = _Mode.swap;
                  _target = null;
                })
              : null),
    title: cancel ? tx('Vazgeç', 'Cancel') : tx('Takas', 'Swap'),
    width: 70,
    height: double.infinity,
    glow: cancel,
  );

  Widget _selectedCard(Unit? u) {
    if (u == null) {
      final hint = Text(
        tx('Sahadan bir kahraman seç', 'Pick a hero on the field'),
        textAlign: TextAlign.center,
        style: TextStyle(color: Hud.boneDim, fontSize: 12),
      );
      return UiAssets.instance.has(UiAsset.tozButtonLocked)
          ? Opacity(
              opacity: 0.7,
              child: NineSlice(
                UiAsset.tozButtonLocked,
                child: Center(child: hint),
              ),
            )
          : Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Hud.bronze.withValues(alpha: 0.4)),
              ),
              child: hint,
            );
    }
    final ratio = u.maxHp == 0 ? 0.0 : u.hp / u.maxHp;
    return Row(
      children: [
        if (uiImage(UiAsset.portraitFrame, fit: BoxFit.fill, cacheWidth: 320)
            case final frame?)
          SizedBox.square(
            dimension: 78,
            child: FramedFace(u, frame: frame, inset: 0.15, cache: 220),
          )
        else
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: Hud.leather,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Hud.gold, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: HeroFace(u, cache: 220),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      heroName(u).toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: Hud.gold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElementBadge(u.def.element, size: 20),
                  const SizedBox(width: 4),
                  RoleBadge(u.def.role, size: 20),
                  const SizedBox(width: 4),
                  TierBadge(u.tier, size: 20),
                ],
              ),
              const SizedBox(height: 5),
              HpBar(ratio),
              const SizedBox(height: 4),
              // Can, saldırı, savunma simgeli ve kendi alanında küçülerek
              // sığar; hiçbiri noktayla kesilmez (Murat 18 Ara).
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: _statCell(
                      Icons.favorite,
                      KamColors.kilimRed,
                      '${kamNum(u.hp)} / ${kamNum(u.maxHp)}',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: _statCell(
                      Icons.colorize,
                      KamColors.ember,
                      kamNum(_battle.effectiveAttack(u)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: _statCell(
                      Icons.shield,
                      Hud.bone,
                      '${u.stats.defense}',
                    ),
                  ),
                ],
              ),
              HeroBadges(_battle, u, size: 16),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCell(IconData icon, Color color, String value) => Row(
    children: [
      Icon(icon, size: 13, color: color),
      const SizedBox(width: 3),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Hud.bone,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _tozButton(Unit? u, int i, bool enabled, int kut) {
    final t = u?.tozAt(i);
    if (u == null || t == null) {
      return HudButton(
        onPressed: null,
        title: 'Töz $i',
        subtitle: '—',
        frames: HudFrames.toz,
        height: 56,
      );
    }
    // Töz sahip olunan kademeyle açılır (motor kuralı, Murat 18 Ara).
    final unlocked = u.tozUnlocked(i);
    final cd = u.tozCooldowns[i - 1];
    final cost = _battle.tozCost(u, i) ?? t.kutCost;
    // Mucizedeki gibi: Kut yetmiyor ya da bekliyorsa baştan pasif
    // (rakibin gizli kilitleri hariç, onlar denenince fark edilir).
    final ready = _battle.tozBlocker(u, i) == null;
    final active = _mode == _Mode.toz && _tozIndex == i;
    return HudButton(
      onPressed: enabled && ready ? () => _useToz(u, i) : null,
      title: tozName(t.id),
      subtitle: !unlocked
          ? tx('🔒 ${tierRoman[i]}. kademe', '🔒 tier ${tierRoman[i]}')
          : (cd > 0
                ? (i == 3
                      ? tx('kullanıldı', 'used')
                      : tx('⏳ $cd sıra', '⏳ $cd turns'))
                : '$cost Kut'),
      glow: active || ready,
      accent: active ? Hud.gold : Hud.bronze,
      frames: HudFrames.toz,
      height: 56,
    );
  }

  Widget _evolveButton(Unit? u, bool enabled, int kut) {
    if (u == null) {
      return HudButton(
        onPressed: null,
        title: tx('Evrim', 'Evolve'),
        subtitle: '—',
        frames: HudFrames.toz,
        height: 56,
      );
    }
    final can = u.tier < u.ownedTier;
    final cost = can ? Rules.evolveCost(u.tier + 1) : 0;
    return HudButton(
      // Kut yetmiyorsa baştan pasif (Töz ve mucizeyle aynı kural).
      onPressed: enabled && can && kut >= cost
          ? () => _apply(Evolve(_s.current, unitId: u.id))
          : null,
      title: can
          ? tx('Evrim: ${tierRoman[u.tier]}', 'Evolve: ${tierRoman[u.tier]}')
          : tx('Evrim', 'Evolve'),
      subtitle: can ? '$cost Kut' : tx('en üst kademe', 'top tier'),
      glow: can && kut >= cost,
      frames: HudFrames.toz,
      height: 56,
    );
  }
}

/// Yükselip solan bildirim yazısı.
class _Note {
  _Note(this.id, this.text, this.color, this.seconds);

  final int id;
  final String text;
  final Color color;
  final double seconds;
}

/// Kesik portreden yüzü 52 noktalık yuvarlağa kırpar.
class _CoachFace extends StatelessWidget {
  const _CoachFace(this.coach);

  final BattleCoach coach;

  @override
  Widget build(BuildContext context) {
    const d = 52.0;
    final w = d / coach.faceSize;
    return LayoutBuilder(
      builder: (context, _) => Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: d / 2 - coach.faceCenter.dx * w,
            top: d / 2 - coach.faceCenter.dy * w * coach.portraitAspect,
            width: w,
            child: Image.asset(
              coach.portrait!,
              fit: BoxFit.fitWidth,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.person, color: Hud.boneDim),
            ),
          ),
        ],
      ),
    );
  }
}
