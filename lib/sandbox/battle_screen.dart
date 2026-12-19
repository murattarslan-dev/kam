import 'dart:async';
import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/music.dart';
import '../app/audio/sfx.dart';
import '../app/pvp/pvp_link.dart';

import 'arena/arena_fx.dart';
import 'arena/arena_view.dart';
import 'arena/speech.dart';
import 'arena/sprites.dart';
import 'badges.dart';
import 'battle_hud.dart';
import 'battle_report.dart';
import '../app/economy/loot.dart';
import '../app/economy/wallet.dart';
import '../app/heroes/hero_bond.dart';
import '../app/heroes/hero_shards.dart';
import '../app/heroes/hero_health.dart';
import '../app/heroes/hero_progress.dart';
import '../app/heroes/hero_xp.dart';
import '../app/heroes/kam_level.dart';
import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/nine_slice.dart';
import '../app/widgets/parchment.dart';
import 'calc.dart';
import 'editor.dart';
import 'status_info.dart';
import 'battle_tutorial.dart';
import 'heroes.dart';
import 'texts.dart';

enum _Mode { none, attack, toz, miracle, swap }

/// Hikaye savaşında öğretici: bir karakter (Ö1'de baba) ilgili işaret ilk
/// kez çıkınca genel "Yeni etki" balonu yerine kendi sözünü söyler.
class BattleCoach {
  const BattleCoach({
    required this.name,
    this.portrait,
    this.opening = const [],
    this.round2,
    this.statusLines = const {},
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
    this.coach,
    this.pvp,
  });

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

  /// Hikaye savaşı: gelişime dokunmaz (practice ile birlikte verilir), rapor
  /// başlığında "Hazırlık maçı" yazmaz. Ekran kazanınca `true` ile kapanır.
  final bool story;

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
  MiracleId? _pendingMiracle;

  /// Seçilen düşman: saldırı/Töz/mucize onay butonuyla uygulanır.
  String? _target;

  /// Arena yerine 2D kart görünümü.
  bool _cardView = false;
  late final _bot = Bot(
    Side.b,
    personality: widget.bot,
    difficulty: widget.botDifficulty,
    seed: widget.setup.seed,
  );
  bool _botRunning = false;
  bool _endShown = false;

  BattleState get _s => _battle.state;

  PvpLink? get _pvp => widget.pvp;

  /// Bu cihazdaki oyuncunun tarafı (PvP konuğu Side.b).
  Side get _me => _pvp?.me ?? Side.a;
  Side get _foe => _me.other;

  /// Hazırlık gibi gelişime dokunmayan maç: hazırlık ya da ganimetsiz PvP.
  bool get _noRewards => widget.practice || (_pvp != null && !_pvp!.rewards);

  /// Günlükteki hamle sayısı (PvP).
  int _moves = 0;
  bool _desync = false;

  bool get _humanTurn =>
      _pvp != null ? _s.current == _me : !widget.vsBot || _s.current == Side.a;

  @override
  void initState() {
    super.initState();
    SeenStatuses.load();
    arenaMe = _me;
    _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6)
      ..start();
    Music.instance.play(MusicTrack.battle);
    _fx.onIdle = () {
      if (mounted) setState(() {});
    };
    SpriteBank.onLoaded = () {
      if (mounted) setState(() {});
    };
    _restart();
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
          for (final u in _s.sideOf(side).units) (u.def.id, u.tier, u.side),
      ]);
    });
  }

  @override
  void dispose() {
    _siraTimer?.cancel();
    _pvp?.close();
    arenaMe = Side.a;
    _ticker.dispose();
    _clock.dispose();
    SpriteBank.onLoaded = null;
    // Takım seçimine dönülür: hazırlık müziği.
    Music.instance.play(MusicTrack.battlePrep);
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
    _battle = Battle.start(_restarts++ == 0 ? widget.setup : _freshSetup());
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
    _record(_battle.openingEvents, sound: false);
    final pvp = _pvp;
    if (pvp != null && _restarts == 1) {
      // Yeniden bağlanma: günlükteki hamleler sessizce yeniden oynanır.
      for (final (a, h) in pvp.history) {
        final res = _battle.apply(a);
        _moves++;
        if (!res.accepted || (h != 0 && h != _s.hash)) _desync = true;
        if (res.accepted) _stats.add(_s, res.events);
      }
      _fx.reset();
      pvp.waitingForRival = !_s.isOver && _s.current != _me;
    }
    final coach = widget.coach;
    if (coach != null && _restarts == 1) {
      _tips.addAll([for (final l in coach.opening) _Tip(null, l)]);
      if (_tip == null && _tips.isNotEmpty) _nextTip();
    }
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
      if (sound && e is StatusApplied && _tutStep != null) {
        // Öğretici sürerken işaretleri öğretici anlatır.
        SeenStatuses.markSeen(e.kind);
        _coachSaid.add(e.kind);
      } else if (sound && e is StatusApplied) {
        final said = _coachStatus(e);
        if (said != null) {
          SeenStatuses.markSeen(e.kind);
          _tips.add(_Tip(e.kind, said));
        } else if (SeenStatuses.markSeen(e.kind)) {
          _tips.add(_Tip(e.kind));
        }
      }
    }
    final coach = widget.coach;
    if (coach?.round2 != null &&
        !_round2Said &&
        _s.round >= 2 &&
        _s.current == Side.a) {
      _round2Said = true;
      _tips.add(_Tip(null, coach!.round2));
    }
    if (_tips.isNotEmpty && _tip == null) _nextTip();
  }

  final _coachSaid = <StatusKind>{};
  bool _round2Said = false;

  /// Öğreticinin bu etki için sözü (bir kez); yoksa null.
  String? _coachStatus(StatusApplied e) {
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
  final _tips = <_Tip>[];
  _Tip? _tip;

  // Kutu kendiliğinden kapanmaz (Murat 18 Ara): oyuncu dokununca ya da bir
  // hamle yapınca sıradakine geçer.
  void _nextTip() {
    _tip = _tips.isEmpty ? null : _tips.removeAt(0);
  }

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
            nextLabel: 'TAMAM',
          )
        : CoachSpeech(
            key: ValueKey('tip-${k!.name}'),
            speaker: 'Yeni etki · ${statusName(k)}',
            face: Center(child: statusGlyph(k, size: 32)),
            text: statusDesc(k),
            onNext: () => setState(_nextTip),
            nextLabel: 'TAMAM',
          );
    return Positioned(top: 50, left: 8, right: 8, child: Center(child: box));
  }

  bool _apply(
    BattleAction action, {
    bool fromBot = false,
    bool remote = false,
  }) {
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
    _rivalWait = 0;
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

  /// Rakibin hamlesi geldi (PvP). Özet uyuşmazsa savaş bozulmuştur.
  void _onRemote(BattleAction action, int hash, int moveNo) {
    if (!mounted || _desync || moveNo <= _moves) return;
    final ok = _apply(action, fromBot: true, remote: true);
    if (!ok || (hash != 0 && hash != _s.hash)) {
      _onDesync();
      return;
    }
    if (action is Retreat && action.side == _foe && _s.pendingRetreat != null) {
      _askRetreatAnswer(_me);
    }
  }

  Future<void> _onDesync() async {
    if (_desync) return;
    _desync = true;
    await showParchmentDialog<void>(
      context,
      barrierDismissible: false,
      title: 'Bağlantı bozuldu',
      message:
          'İki cihaz savaşı farklı hesapladı. Bu savaş sayılmayacak; '
          'kimse kazanmadı, kimse kaybetmedi.',
      actions: const [ParchmentAction('Çık', null, primary: true)],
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
    if (!mounted || widget.story || _s.isOver) return;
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
    // Vuruşlar oynarken ve çekilme sorusu beklerken süre durur.
    if (_fx.busy || _s.pendingRetreat != null) return;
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
      _snack('Süre doldu, sıra rakibe geçti.', warn: true);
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
    if (_s.isOver) {
      Navigator.of(context).pop(_s.outcome?.winner == _me);
      return;
    }
    if (_s.pendingRetreat != null) return;
    if (!_humanTurn || _fx.busy) {
      _snack('Çekilmek için sıranı bekle.');
      return;
    }
    final left = Rules.maxRounds - _s.round + 1;
    final sure = await showParchmentDialog<bool>(
      context,
      title: 'Korkaklık yapma!',
      message:
          'Sadece $left tur kaldı. Savaştan çekilirsen yenilmiş sayılırsın.',
      actions: const [
        ParchmentAction('Yine de çekil', true),
        ParchmentAction('Savaşa dön', false, primary: true),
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
    if (widget.vsBot) {
      // Bot töreye uyar: çekilmeye izin verir.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted)
        _apply(RetreatAnswer(side.other, allow: true), fromBot: true);
    } else if (_pvp != null) {
      _snack('Rakibine soruldu: çekilmene izin verecek mi?');
    } else {
      await _askRetreatAnswer(side.other);
    }
  }

  /// Tek cihazda iki oyuncu: telefon rakibe verilir, rakip cevaplar.
  Future<void> _askRetreatAnswer(Side answerer) async {
    final allow = await showParchmentDialog<bool>(
      context,
      barrierDismissible: false,
      title: 'Rakibiniz kılıcını indirdi',
      message:
          'Töre saldırmana müsaade etmez.\n\n'
          'İzin verirsen savaşı sen kazanırsın. Yine de saldırırsan '
          'töre seni %35 ihtimalle cezalandırır: yalnız en canlı '
          'kahramanınla, %3 canla kalırsın.',
      actions: const [
        ParchmentAction('Yine de saldır', false),
        ParchmentAction('Töreye uy', true, primary: true),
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
    final pvp = _pvp;
    final san = pvp == null || _desync
        ? Future<int?>.value()
        : pvp.finish(o.winner, _s.hash, _moves);
    _fx.idle().then((_) => san).then((sanDelta) {
      if (!mounted || _desync) return;
      // Hazırlık maçı yalnız strateji içindir: gelişime dokunmaz.
      final kamBefore = KamProgress.instance.level;
      final xp = _noRewards ? const <String, XpResult>{} : _awardXp();
      final kamAfter = KamProgress.instance.level;
      final loot = _noRewards ? null : _awardLoot();
      final kind = pvp == null
          ? (widget.practice && !widget.story ? ' · Hazırlık maçı' : '')
          : pvp.rewards
          ? ' · Meydan okuma${sanDelta == null ? '' : ' · Şan ${sanDelta >= 0 ? '+' : ''}$sanDelta'}'
          : ' · Dostluk maçı';
      showBattleReport(
        context,
        state: _s,
        stats: _stats,
        xp: xp,
        loot: loot,
        kam: _noRewards
            ? null
            : KamResult(
                gain: _lastKamGain,
                levelBefore: kamBefore,
                levelAfter: kamAfter,
                mertebe: KamProgress.instance.mertebe.name,
                newMertebe: mertebeFor(kamBefore) != mertebeFor(kamAfter),
              ),
        title: '${outcomeText(o)}$kind',
        sideNames: pvp != null
            ? {_me: 'Senin takımın', _foe: pvp.rivalName}
            : {
                Side.a: widget.vsBot ? 'Senin takımın' : '1. oyuncu',
                Side.b: widget.vsBot ? widget.botName : '2. oyuncu',
              },
      ).then((again) {
        if (!mounted) return;
        if (again == true && pvp == null) {
          setState(_restart);
        } else {
          Navigator.of(context).pop(_s.outcome?.winner == _me);
        }
      });
    });
  }

  int _lastKamGain = 0;

  /// Ganimet (Murat 19 Ara): her savaş rastgele kahraman parçası (role göre
  /// olasılık, bütün kahramanlardan), akçe ve yenilen rakiplerin
  /// elementinden cevher verir. 10 parçası biriken kahraman açılır.
  LootResult _awardLoot() {
    final loot = rollLoot(
      rng: Random(),
      won: _s.outcome?.winner == _me,
      pool: [for (final h in sandboxHeroes) h.def],
      pvp: _pvp != null,
      defeated: [
        for (final u in _s.sideOf(_foe).units)
          if (!u.isAlive) u.def.element,
      ],
    );
    final names = {for (final h in sandboxHeroes) h.def.id: h.name};
    final opened = HeroShards.instance.add(
      loot.shards,
      owned: HeroProgress.owns,
    );
    Wallet.instance.addAkce(loot.akce);
    Wallet.instance.addOre(loot.ore);
    return LootResult(
      shards: {
        for (final e in loot.shards.entries) names[e.key] ?? e.key: e.value,
      },
      akce: loot.akce,
      ore: {for (final e in loot.ore.entries) elementName(e.key): e.value},
      opened: [for (final id in opened) names[id] ?? id],
    );
  }

  /// Maç sonu: yalnız oyuncunun takımı (Side.a). Kahraman XP'si, kamın
  /// payı, uyum ve savaştan çıkış canı yazılır; seviye/kademe/uyum
  /// öncesi-sonrası raporda gösterilir.
  Map<String, XpResult> _awardXp() {
    final store = HeroXp.instance;
    final team = _s.sideOf(_me).units;
    final scores = [for (final u in team) _stats.of(u.id).score];
    final gains = allocateXp([
      for (final u in team)
        XpEntrant(
          heroId: u.def.id,
          score: _stats.of(u.id).score,
          level: store.levelOf(u.def.id),
        ),
    ]);
    final before = {for (final u in team) u.def.id: store.levelOf(u.def.id)};
    final tierBefore = {
      for (final u in team) u.def.id: HeroProgress.ownedTier(u.def.id),
    };
    store.add(gains);

    // Kam: takım havuzunun beşte biri.
    _lastKamGain = kamGainFromPool(teamXpPool(scores));
    KamProgress.instance.add(_lastKamGain);

    // Uyum: sahaya çıkan (yedekte hiç girmemiş olmayan) +2, kazanınca +1.
    final won = _s.outcome?.winner == _me;
    final bond = HeroBond.instance.afterBattle(
      team: team.map((u) => u.def.id),
      fought: {
        for (final u in team)
          if (u.location != UnitLocation.bench) u.def.id,
      },
      won: won,
    );

    // Can: kalan oranla çıkılır (yeni seviyenin canına aynı oranla);
    // kurban edilen 1 canla, ölen 1 sn sonra 25 canla döner.
    HeroHealth.instance.afterBattle({
      for (final u in team)
        u.def.id: (
          ratio: u.sacrificed
              ? 1 / HeroProgress.maxHp(u.def)
              : (u.isAlive ? u.hpRatio : 0.0),
          maxHp: HeroProgress.maxHp(u.def),
        ),
    });

    return {
      for (final e in gains.entries)
        e.key: XpResult(
          gain: e.value,
          levelBefore: before[e.key]!,
          levelAfter: levelForXp(store.xpOf(e.key)),
          tierBefore: tierBefore[e.key]!,
          tierAfter: HeroProgress.ownedTier(e.key),
          bondBefore: bond[e.key]?.$1,
          bondAfter: bond[e.key]?.$2,
        ),
    };
  }

  Future<void> _maybeRunBot() async {
    if (!widget.vsBot || _botRunning) return;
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
          _snack('Önce sahadan birini seçip "Takas" de.');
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
      _snack('Önce kendi kahramanını seç.');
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
      _snack('${tozName(toz.id)}: hedef düşmanı seç.');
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
      _snack('${tozName(toz.id)}: uygun hedef yok.');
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
              subtitle: '${kamNum(c.hp)}/${kamNum(c.maxHp)} can',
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
      title: 'MUCİZELER',
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          for (final t in Tengri.values) ...[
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
            for (final m in miracleDefs.values.where((d) => d.tengri == t))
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
                      ? '${_battle.miracleOpensAtRound(m.id)}. turda açılır. '
                            '${miracleDesc(m.id)}'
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
            ? '${miracleName(picked)}: düşman seç.'
            : '${miracleName(picked)}: kurban edilecek kendi kahramanını seç.',
      );
    }
  }

  Future<void> _editUnit(Unit u) async {
    final note = await editUnit(context, _s, u);
    if (note == null || !mounted) return;
    setState(() {
      _log.add(note);
      if (_selected == u.id && !(_s.unitById(u.id)?.onField ?? false)) {
        _selected = null;
        _mode = _Mode.none;
      }
    });
  }

  Future<void> _editSide(Side side) async {
    final note = await editSide(context, _s, side);
    if (note == null || !mounted) return;
    setState(() => _log.add(note));
  }

  /// Test araçları (birim detayı/düzenleme, Kut düzenleme, hesaplar,
  /// yeniden başlat) hazırlık maçında kapalı.
  bool get _debugTools => !widget.practice && _pvp == null;

  void _showDetails(Unit u) {
    if (!_debugTools) return;
    final h = heroById[u.def.id];
    showParchmentSheet<void>(
      context,
      builder: (ctx) => SingleChildScrollView(
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 13.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ElementBadge(u.def.element, size: 26),
                  const SizedBox(width: 4),
                  RoleBadge(u.def.role, size: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      (h?.name ?? u.def.id).toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: KamColors.ink,
                      ),
                    ),
                  ),
                  TierBadge(u.tier, size: 26),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: KamColors.kilimRed,
                      textStyle: const TextStyle(
                        fontFamily: 'NotoSans',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Düzenle'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _editUnit(u);
                    },
                  ),
                ],
              ),
              Text(
                '${teamName(u.def.team)} · ${elementName(u.def.element)} · '
                '${roleName(u.def.role)} · ${tierRoman[u.tier - 1]}. kademe '
                '(sahip: ${tierRoman[u.ownedTier - 1]})'
                '${h?.placeholder ?? false ? ' · rol/stat/Töz geçici' : ''}',
              ),
              const SizedBox(height: 8),
              Text(
                'Can ${kamNum(u.hp)}/${kamNum(u.maxHp)} · Saldırı ${kamNum(_battle.effectiveAttack(u))} '
                '(temel ${kamNum(u.stats.attack)}) · Savunma ${u.stats.defense}',
              ),
              if (u.def.passive != null)
                Text(
                  'Pasif: ${tozName(u.def.passive!.id)} — '
                  '${u.def.passive!.valuesFor(u.tier).map((v) => v <= 1 ? '%${(v * 100).round()}' : '$v').join(' / ')}',
                ),
              if (u.gear.manual case final g?)
                Text(
                  'Takılı Töz: ${tozName(g.id)} — ${g.kutCost} Kut, savaşta '
                  'bir kez. ${tozDesc(g)}',
                ),
              for (final (i, t) in [u.def.toz1, u.def.toz2].indexed)
                if (t != null)
                  Text(
                    'Töz ${i + 1} (${i + 2}. kademe): ${tozName(t.id)} — '
                    '${t.kutCost} Kut, ${t.cooldown} sıra bekleme. ${tozDesc(t)}'
                    '${u.tozCooldowns[i] > 0 ? ' · bekliyor: ${u.tozCooldowns[i]}' : ''}',
                  ),
              for (final st in u.statuses)
                Text(
                  'Etki: ${switch (st.kind) {
                    StatusKind.attackBuff => 'saldırı +%${(st.value * 100).round()}',
                    StatusKind.damageReduction => 'hasar −%${(st.value * 100).round()}',
                    StatusKind.rooted => 'köke bağlı',
                    StatusKind.taunt => 'üstüne çekiyor (düşman yalnız onu hedefler)',
                    StatusKind.reflect => 'hasar yansıtma %${(st.value * 100).round()}',
                    StatusKind.cover => 'dostlara gelen hasarın %${(st.value * 100).round()}\'ini üstleniyor',
                    StatusKind.defenseBuff => 'savunma +%${(st.value * 100).round()}',
                    StatusKind.untargetable => 'göğe yükseldi: hedef alınamaz',
                    StatusKind.empowered => 'sıradaki ilk saldırı +%${(st.value * 100).round()}',
                    StatusKind.deathWard => 'ölümcül vuruşu 1 canla atlatır',
                    StatusKind.curseAura => 'kırk gün: vuran lanetlenir',
                    StatusKind.cursed => 'lanetli: saldırı −%${(st.value * 100).round()}',
                    StatusKind.shadowed => 'devlet gölgesi: kritik +%${(st.value * 100).round()}',
                    StatusKind.sureCrit => 'sonraki ${st.value.round()} vuruş kesin kritik',
                    StatusKind.defenseDown => 'savunma −%${(st.value * 100).round()}',
                    StatusKind.regen => 'ay ışığı: sıra başı %${(st.value * 100).round()} şifa',
                    StatusKind.held => 'diş geçirildi: çekilemez, takas edilemez',
                    StatusKind.lassoed => 'kuruk: yalnız Kambar\'ı hedefleyebilir',
                    StatusKind.counter => 'yedi ağız: dostu vurana karşılık verir',
                    StatusKind.blinded => 'tutulma: saldırılar %${(st.value * 100).round()} ıskalar',
                    StatusKind.marked => 'av izi: dostlar ona +%${(st.value * 100).round()} vurur',
                    StatusKind.confused => 'yolunu şaşırdı: ilk saldırısı bir dostuna gider',
                    StatusKind.poison => 'zehir: her sıra canın %${(st.value * 100).round()}\'i',
                  }} (${sourceName(st.source)}, ${st.ticksLeft} sıra)',
                ),
              const SizedBox(height: 6),
              Text(
                'Takım: ${switch (u.def.team) {
                  Team.yeralti => 'Gözü kara (can <%50 saldırı +%25) / Öfke körlüğü (can <%50 iken %10 dosta vurur)',
                  Team.yer => 'Tevazu (alınan hasar −%15) / Ağırkanlı (sürüldüğü sıra saldıramaz)',
                  Team.gok => 'Bilgelik (Töz 1 Kut ucuz) / Kibir (canı düşük düşman vurunca savunma −%25)',
                }}',
                style: const TextStyle(fontSize: 12, color: KamColors.inkDim),
              ),
            ],
          ),
        ),
      ),
    );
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
        ],
      ),
    );
  }

  Widget _scaffold(Unit? sel) => Scaffold(
    backgroundColor: Hud.leatherDeep,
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
              children: [_arena(), _noteLayer(), _tipLayer()],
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
    return _tut < steps.length ? steps[_tut] : null;
  }

  void _tutOnAction(BattleAction a) {
    if (_tutStep?.wait case TutAction(:final test) when test(a)) _tut++;
  }

  /// Seçim/hedef adımları: durum istenene geldiyse geçer.
  void _tutOnUi() {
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
        if (st == null || !_humanTurn || _fx.busy || _s.isOver) {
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
    final maxHp = f.fold<int>(0, (a, u) => a + u.maxHp);
    final hp = f.fold<int>(0, (a, u) => a + u.hp);
    final ratio = maxHp == 0 ? 0.0 : hp / maxHp;
    final lead = f.isNotEmpty
        ? f.first
        : (st.units.isEmpty ? null : st.units.first);
    final lost = st.units.where((u) => u.location == UnitLocation.dead).length;
    final name = _pvp != null
        ? (side == _me ? 'SEN' : kamUpper(context, _pvp!.rivalName))
        : widget.vsBot
        ? kamUpper(context, widget.botName)
        : (side == Side.a ? '1. OYUNCU' : '2. OYUNCU');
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
                    '%${(ratio * 100).round()}',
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
          onTap: _debugTools ? () => _editSide(side) : null,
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
      const Padding(
        padding: EdgeInsets.only(left: 4),
        child: HudMark(
          Icons.nightlight,
          tooltip: 'Kargaşa bedeli: pasifler söndü',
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
            onLongPress: () => _showDetails(u),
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
            onLongPress: () => _showDetails(u),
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
        ? 'SAVAŞ BİTTİ'
        : (myTurn ? 'SIRA SENDE' : 'RAKİP OYNUYOR');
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
          CardBoard(
            state: _s,
            top: _panelSide.other,
            selectedId: _selected,
            targetId: _targetUnit?.id,
            targetable: interactive ? targetable : const {},
            ready: ready,
            onTap: _tapUnit,
            onLongPress: _showDetails,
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
                  tooltip: 'Savaştan çekil',
                  onTap: _askRetreat,
                  child: _hudIcon(UiAsset.battleIconRetreat, Icons.flag),
                ),
              ),
              const SizedBox(width: 6),
              _tutMark(
                TutAnchor.viewToggle,
                HudSquare(
                  tooltip: _cardView ? 'Arena görünümü' : 'Kart görünümü',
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
                        _cardView ? 'ARENA' : 'KART',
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
                        pill('TUR ${_s.round} / ${Rules.maxRounds}'),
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
                                ? 'DOLUNAY'
                                : 'DOLUNAYA ${Rules.moonCycle - _s.round % Rules.moonCycle}',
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
                  tooltip: 'Günlük',
                  onTap: _openLog,
                  child: _hudIcon(UiAsset.battleIconLog, Icons.menu_book),
                ),
              ),
              if (_debugTools) ...[
                const SizedBox(width: 6),
                HudSquare(
                  tooltip: 'Test araçları',
                  onTap: _openMenu,
                  child: const Icon(Icons.build, size: 18, color: Hud.gold),
                ),
              ],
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

  /// Test araçları (yalnız test savaşında): hesaplar ve yeniden başlat.
  /// Günlük ve çekilme üst şeritte.
  Future<void> _openMenu() async {
    final v = await showParchmentSheet<String>(
      context,
      title: 'TEST',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ParchmentRow(
            leading: const Icon(Icons.calculate, color: KamColors.ink),
            title: 'Hesaplar',
            subtitle: 'Hasar ve çarpanlar',
            onTap: () => Navigator.of(ctx).pop('calc'),
          ),
          ParchmentRow(
            leading: const Icon(Icons.replay, color: KamColors.ink),
            title: 'Yeniden başlat',
            subtitle: 'Aynı takımlarla baştan',
            onTap: () => Navigator.of(ctx).pop('restart'),
          ),
        ],
      ),
    );
    if (!mounted || v == null) return;
    switch (v) {
      case 'calc':
        showCalc(context, _battle);
      case 'restart':
        setState(_restart);
    }
  }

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
        label = 'SALDIR';
        mult = Battle.elementMultiplier(me.def.element, t.def.element);
        dmg = kamNum(_battle.damageOf(me, t));
        // Saldırı hakkı bitmişse buton pasif; uyarı göstermeye gerek yok.
        go = _battle.canAttackVisible(me.id)
            ? () =>
                  _apply(Attack(_s.current, attackerId: me.id, targetId: t.id))
            : null;
      case _Mode.toz when me != null:
        final toz = me.tozAt(_tozIndex);
        label = 'TÖZ';
        info = toz == null ? null : tozName(toz.id);
        go = () => _apply(
          UseToz(_s.current, unitId: me.id, index: _tozIndex, targetId: t.id),
        );
      case _Mode.miracle when _pendingMiracle != null:
        label = 'MUCİZE';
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
          GestureDetector(
            onLongPress: () => _showDetails(t),
            child: Container(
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
                    for (final st in t.statuses.take(4))
                      StatusChip(st, size: 18),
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
                        '%${(ratio * 100).round()}',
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
                        child: _statCell(Icons.colorize, KamColors.ember, dmg),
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

  static String _fmt(double v) =>
      v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '').replaceAll('.', ',');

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
      onLongPress: (id) {
        final u = _s.unitById(id);
        if (u != null) _showDetails(u);
      },
      speech: _speech.current,
    );
  }

  /// Günlük ve İşaretler sözlüğü aynı parşömende, üstte iki sekme.
  void _openLog({bool glossary = false}) {
    var showGlossary = glossary;
    showParchmentSheet<void>(
      context,
      maxHeightFactor: 0.7,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget tab(String t, bool on, VoidCallback go) => Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: go,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: on ? KamColors.kilimRed : Colors.black26,
                      width: on ? 2.5 : 1,
                    ),
                  ),
                ),
                child: Text(
                  t,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cinzel',
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: on ? KamColors.kilimRed : KamColors.ink,
                  ),
                ),
              ),
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  tab(
                    'GÜNLÜK',
                    !showGlossary,
                    () => set(() => showGlossary = false),
                  ),
                  tab(
                    'İŞARETLER',
                    showGlossary,
                    () => set(() => showGlossary = true),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(child: showGlossary ? const GlossaryView() : _logView()),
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

  Widget _actionPanel(Unit? sel) {
    final enabled = _humanTurn && !_s.isOver && !_fx.busy;
    final mine = sel != null && sel.side == _s.current && sel.onField;
    final side = _s.sideOf(_panelSide);
    String hint;
    if (!enabled) {
      hint = _s.isOver ? 'Savaş bitti' : (_humanTurn ? '…' : 'Rakip oynuyor…');
    } else if (_mode == _Mode.swap) {
      hint = 'Yerine geçecek yedeği seç.';
    } else if (_mode == _Mode.toz) {
      hint = 'Töz hedefi: düşmana dokun, sonra Töz.';
    } else if (_mode == _Mode.miracle) {
      hint = 'Mucize hedefini seç.';
    } else if (_s
        .sideOf(_s.current)
        .field
        .every((u) => !_battle.canAttackVisible(u.id))) {
      hint = 'Saldıracak kimse kalmadı: Töz, evrim, mucize ya da sırayı bitir.';
    } else if (mine) {
      hint = _debugTools
          ? 'Hedefe dokun, sonra Saldır · uzun bas: ayrıntı'
          : 'Hedefe dokun, sonra Saldır';
    } else {
      hint = 'Kendi kahramanını seç · yedeğe dokun: boş yuvaya sür';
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
                          title: 'Çek',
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
                    onTap: _debugTools ? () => _editSide(_panelSide) : null,
                  ),
                ),
                const SizedBox(width: 8),
                _tutMark(TutAnchor.miracle, _miracleButton(enabled)),
                const SizedBox(width: 6),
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
                    title: 'SIRAYI BİTİR',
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
        title: 'Mucize',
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
      label: 'Mucize',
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
                  'Mucize',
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
    title: cancel ? 'Vazgeç' : 'Takas',
    width: 70,
    height: double.infinity,
    glow: cancel,
  );

  Widget _selectedCard(Unit? u) {
    if (u == null) {
      const hint = Text(
        'Sahadan bir kahraman seç',
        textAlign: TextAlign.center,
        style: TextStyle(color: Hud.boneDim, fontSize: 12),
      );
      return UiAssets.instance.has(UiAsset.tozButtonLocked)
          ? Opacity(
              opacity: 0.7,
              child: NineSlice(
                UiAsset.tozButtonLocked,
                child: const Center(child: hint),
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
    return GestureDetector(
      onLongPress: () => _showDetails(u),
      child: Row(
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
                if (u.statuses.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final st in u.statuses) StatusChip(st, size: 16),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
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
          ? '🔒 ${tierRoman[i]}. kademe'
          : (cd > 0 ? (i == 3 ? 'kullanıldı' : '⏳ $cd sıra') : '$cost Kut'),
      glow: active || ready,
      accent: active ? Hud.gold : Hud.bronze,
      frames: HudFrames.toz,
      height: 56,
    );
  }

  Widget _evolveButton(Unit? u, bool enabled, int kut) {
    if (u == null) {
      return const HudButton(
        onPressed: null,
        title: 'Evrim',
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
      title: can ? 'Evrim: ${tierRoman[u.tier]}' : 'Evrim',
      subtitle: can ? '$cost Kut' : 'en üst kademe',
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

/// Kuyruktaki ipucu: genel etki balonu ya da öğreticinin sözü.
class _Tip {
  const _Tip(this.kind, [this.coach]);

  final StatusKind? kind;
  final String? coach;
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
