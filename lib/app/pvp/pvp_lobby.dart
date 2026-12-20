import 'dart:async';

import '../ui_assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../../sandbox/battle_screen.dart';
import '../../sandbox/heroes.dart';
import '../../sandbox/setup_screen.dart';
import '../heroes/hero_progress.dart';
import '../story/miracle_unlocks.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'pvp_service.dart';

/// PvP akışları (Murat 19 Ara): Dostluk odası (davet kodu, ganimetsiz),
/// profilden meydan okuma (ganimetli; rakip çevrimdışıysa ya da reddederse
/// dijital kopyasıyla ganimetsiz savaş), gelen meydan okuma penceresi ve
/// yarım kalan savaşa dönüş.
class PvpLobby {
  PvpLobby._();

  static const _teamKey = 'pvp_team_ids';

  /// Seçilen kimliklerden kurulum. Ganimetli maçta kalan canla, ganimetsiz
  /// maçta herkes tam canla.
  static SideSetup buildSide(List<String> ids, {required bool rewards}) {
    UnitSetup unit(String id) {
      final def = PvpService.heroById(id)!;
      final u = HeroProgress.unitSetup(def);
      if (rewards) return u;
      return UnitSetup(
        def: def,
        ownedTier: u.ownedTier,
        bonusStars: u.bonusStars,
        baseStats: u.baseStats,
        disobeyChance: u.disobeyChance,
        gear: u.gear,
      );
    }

    return SideSetup(
      field: [for (final id in ids.take(3)) unit(id)],
      bench: [for (final id in ids.skip(3)) unit(id)],
      miracles: unlockedMiracles(),
    );
  }

  /// Takım seçimi; seçilen takım saklanır (kopya takımı ve hızlı kabul).
  static Future<List<String>?> _pickTeam(
    BuildContext context,
    PvpPick mode,
  ) async {
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => SetupScreen(pvp: mode)),
    );
    if (ids == null || ids.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_teamKey, ids);
    unawaited(PvpService.saveTeam(buildSide(ids, rewards: false)));
    return ids;
  }

  static Future<List<String>?> _savedTeam() async {
    await HeroProgress.loadAll();
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_teamKey) ?? const [])
        .where((id) => heroById.containsKey(id) && HeroProgress.owns(id))
        .toList();
    return ids.isEmpty ? null : ids;
  }

  static void _snack(BuildContext context, String text, {bool warn = false}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(parchmentSnack(text, warn: warn));

  // --------------------------------------------------------------- dostluk

  static Future<void> openFriendly(BuildContext context) async {
    final choice = await showParchmentDialog<String>(
      context,
      title: 'Dostluk maçı',
      message:
          'Bir oda aç ve kodu arkadaşına söyle, ya da arkadaşının kodunu '
          'gir. Ganimet yok, herkes tam canla girer, Şan değişmez.',
      actions: const [
        ParchmentAction('Koda katıl', 'join'),
        ParchmentAction('Oda aç', 'host', primary: true),
      ],
    );
    if (choice == null || !context.mounted) return;
    String? code;
    if (choice == 'join') {
      code = await _askCode(context);
      if (code == null || !context.mounted) return;
    }
    final ids = await _pickTeam(context, PvpPick.friendly);
    if (ids == null || !context.mounted) return;
    final side = buildSide(ids, rewards: false);
    try {
      if (code != null) {
        final id = await PvpService.joinRoom(code, side);
        if (context.mounted) await ready(context, id);
      } else {
        final (id, c) = await PvpService.createRoom(side);
        if (!context.mounted) return;
        final joined = await _waitRoom(context, id, c);
        if (joined && context.mounted) await ready(context, id);
      }
    } on PvpError catch (e) {
      if (!context.mounted) return;
      _snack(context, switch (e.code) {
        'notFound' => 'Bu kodla açık oda yok.',
        'own' => 'Kendi odana katılamazsın.',
        'version' => 'Arkadaşının oyunu farklı sürümde. İkiniz de güncelleyin.',
        _ => 'Bağlantı kurulamadı.',
      }, warn: true);
    } catch (e) {
      if (context.mounted) _snack(context, 'Bağlantı kurulamadı.', warn: true);
    }
  }

  static Future<String?> _askCode(BuildContext context) {
    final ctrl = TextEditingController();
    return showParchmentDialog<String>(
      context,
      title: 'Oda kodu',
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 26, letterSpacing: 8),
        decoration: const InputDecoration(counterText: '', hintText: '000000'),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: const [
        ParchmentAction('Vazgeç', null),
        ParchmentAction('Katıl', '__ok', primary: true),
      ],
    ).then((v) {
      final c = v == '__ok' ? ctrl.text : v;
      return c != null && c.length == 6 ? c : null;
    });
  }

  /// Oda açık, kod gösterilir; rakip katılınca true.
  static Future<bool> _waitRoom(
    BuildContext context,
    String battleId,
    String code,
  ) async {
    final r = await showParchmentDialog<bool>(
      context,
      barrierDismissible: false,
      title: 'Oda açıldı',
      content: _RowWatcher(
        battleId: battleId,
        until: (row) => row['phase'] == 'hazirlik' || row['phase'] == 'savas',
        builder: (_) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Kodu arkadaşına söyle:'),
            const SizedBox(height: 10),
            SelectableText(
              code,
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
              ),
            ),
            const SizedBox(height: 10),
            const Text('Rakip bekleniyor…'),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: const [ParchmentAction('Odayı kapat', false)],
    );
    if (r != true) unawaited(PvpService.cancel(battleId));
    return r == true;
  }

  // --------------------------------------------------------- savaş başı

  /// İki taraf hazır: "Sırayı rakibe ver" penceresi (10 sn), sonra savaş.
  static Future<void> ready(BuildContext context, String battleId) async {
    final row = await showParchmentDialog<Map<String, dynamic>>(
      context,
      barrierDismissible: false,
      title: 'Rakip hazır',
      content: _GentlemanPanel(battleId: battleId),
    );
    if (row == null || !context.mounted) return;
    await play(context, row);
  }

  /// Savaş satırından savaş ekranını açar (yeni ya da yarım kalmış).
  static Future<void> play(
    BuildContext context,
    Map<String, dynamic> row,
  ) async {
    final setup = row['setup'];
    if (setup is! Map) return;
    final BattleSetup battle;
    final PvpMatch match;
    try {
      battle = PvpService.decode(Map<String, dynamic>.from(setup));
      match = await PvpService.open(row);
    } catch (e) {
      if (context.mounted) {
        _snack(
          context,
          'Savaş açılamadı: sürümler farklı olabilir.',
          warn: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BattleScreen(setup: battle, vsBot: false, pvp: match),
      ),
    );
  }

  /// Arena'ya girerken: yarım kalan PvP savaşı varsa doğrudan ona alır
  /// (Murat 19 Ara). true: savaşa girildi.
  static Future<bool> resumeIfAny(BuildContext context) async {
    final row = await PvpService.activeBattle();
    if (row == null || !context.mounted) return false;
    await play(context, row);
    return true;
  }

  // ------------------------------------------------------------ meydan okuma

  /// Profildeki "Meydan oku": çevrimiçiyse canlı davet (30 sn), değilse ya
  /// da reddederse kopyasıyla savaş önerilir.
  static Future<void> challenge(
    BuildContext context, {
    required String targetId,
    required String targetName,
  }) => _invite(context, targetId, targetName, friendly: false);

  /// Arkadaşın profilindeki "Dostluk maçı" (Murat 20 Ara): kod gerekmeden
  /// doğrudan davet. Ganimetsiz; çevrimdışıysa ya da reddederse kopyası.
  static Future<void> inviteFriend(
    BuildContext context, {
    required String targetId,
    required String targetName,
  }) => _invite(context, targetId, targetName, friendly: true);

  static Future<void> _invite(
    BuildContext context,
    String targetId,
    String targetName, {
    required bool friendly,
  }) async {
    final ids = await _pickTeam(
      context,
      friendly ? PvpPick.friendly : PvpPick.challenge,
    );
    if (ids == null || !context.mounted) return;
    if (!PvpService.isOnline(targetId)) {
      await _offerCopy(context, targetId, targetName, ids, offline: true);
      return;
    }
    String battleId;
    try {
      battleId = friendly
          ? await PvpService.inviteFriend(
              targetId,
              buildSide(ids, rewards: false),
            )
          : await PvpService.challenge(targetId, buildSide(ids, rewards: true));
    } on PvpError catch (e) {
      if (context.mounted) {
        _snack(context, switch (e.code) {
          'blocked' => 'Bu oyuncuya meydan okunamıyor.',
          'notFriend' => '$targetName ile artık arkadaş değilsiniz.',
          _ => friendly ? 'Davet gönderilemedi.' : 'Meydan okunamadı.',
        }, warn: true);
      }
      return;
    } catch (_) {
      if (context.mounted) {
        _snack(
          context,
          friendly ? 'Davet gönderilemedi.' : 'Meydan okunamadı.',
          warn: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    final accepted = await showParchmentDialog<bool>(
      context,
      barrierDismissible: false,
      title: friendly ? 'Dostluk maçına çağırdın' : 'Meydan okudun',
      content: _RowWatcher(
        battleId: battleId,
        timeout: const Duration(seconds: 32),
        until: (row) => row['phase'] == 'hazirlik' || row['status'] == 'iptal',
        result: (row) => row['phase'] == 'hazirlik',
        builder: (left) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$targetName cevap veriyor… $left'),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: const [ParchmentAction('Vazgeç', false)],
    );
    if (accepted == true) {
      if (context.mounted) await ready(context, battleId);
      return;
    }
    unawaited(PvpService.cancel(battleId));
    if (context.mounted) {
      await _offerCopy(context, targetId, targetName, ids, offline: false);
    }
  }

  static Future<void> _offerCopy(
    BuildContext context,
    String targetId,
    String targetName,
    List<String> ids, {
    required bool offline,
  }) async {
    final go = await showParchmentDialog<bool>(
      context,
      title: offline ? '$targetName burada değil' : '$targetName kabul etmedi',
      message:
          '$targetName yerine dijital kopyası onun takımıyla savaşabilir. '
          'Kopyayla savaş hazırlık maçı gibidir: ganimet yok, herkes tam '
          'canla girer, Şan değişmez.',
      actions: const [
        ParchmentAction('Vazgeç', false),
        ParchmentAction('Kopyasıyla savaş', true, primary: true),
      ],
    );
    if (go != true || !context.mounted) return;
    final team = await PvpService.teamOf(targetId);
    if (!context.mounted) return;
    if (team == null) {
      _snack(context, '$targetName henüz bir PvP takımı kurmamış.', warn: true);
      return;
    }
    final rival = SideSetup(
      field: [for (final u in team.field) _fullHp(u)],
      bench: [for (final u in team.bench) _fullHp(u)],
      miracles: team.miracles,
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BattleScreen(
          setup: BattleSetup(
            mode: BattleMode.practice,
            seed: DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
            firstSide: Side.a,
            a: buildSide(ids, rewards: false),
            b: rival,
          ),
          vsBot: true,
          practice: true,
          bot: BotPreset.bilge.personality,
          botName: '$targetName (kopya)',
        ),
      ),
    );
  }

  static UnitSetup _fullHp(UnitSetup u) => UnitSetup(
    def: u.def,
    ownedTier: u.ownedTier,
    bonusStars: u.bonusStars,
    baseStats: u.baseStats,
    disobeyChance: u.disobeyChance,
    gear: u.gear,
  );

  // --------------------------------------------------- gelen meydan okuma

  static RealtimeChannel? _incoming;
  static State? _host;

  /// Uygulama açıkken gelen meydan okumaları dinler; pencere [host]'un
  /// (ana sayfa) bağlamında, üstteki her ekranın üzerinde açılır.
  static void listenIncoming(State host) {
    _host = host;
    if (_incoming != null) return;
    PvpService.startPresence();
    _incoming = PvpService.watchIncoming(_onChallenge);
  }

  static bool _busy = false;

  static Future<void> _onChallenge(Map<String, dynamic> row) async {
    final host = _host;
    if (host == null || !host.mounted || _busy) return;
    final context = host.context;
    _busy = true;
    try {
      final id = row['id'] as String;
      final friendly = row['kind'] == 'dostluk';
      final name = await PvpService.nameOf(row['player_a'] as String);
      if (!context.mounted) return;
      final accept = await showParchmentDialog<bool>(
        context,
        barrierDismissible: false,
        title: friendly ? 'Dostluk maçı daveti' : 'Meydan okuma!',
        content: _Countdown(
          seconds: 28,
          builder: (left) => Text(
            friendly
                ? '$name seni dostluk maçına çağırıyor. Ganimet yok, herkes '
                      'tam canla girer, Şan değişmez.\n\n$left sn'
                : '$name sana meydan okuyor. Ganimetli savaş: kalan canla '
                      'girersin, kazanan Şan alır.\n\n$left sn',
          ),
        ),
        actions: const [
          ParchmentAction('Reddet', false),
          ParchmentAction('Kabul et', true, primary: true),
        ],
      );
      if (!context.mounted) return;
      if (accept != true) {
        unawaited(PvpService.answer(id, false, null));
        return;
      }
      // Hızlı kabul: son PvP takımıyla (yoksa seçim).
      final ids =
          await _savedTeam() ??
          (context.mounted
              ? await _pickTeam(
                  context,
                  friendly ? PvpPick.friendly : PvpPick.challenge,
                )
              : null);
      if (ids == null) {
        unawaited(PvpService.answer(id, false, null));
        return;
      }
      final ok = await PvpService.answer(
        id,
        true,
        buildSide(ids, rewards: !friendly),
      );
      if (!context.mounted) return;
      if (!ok) {
        _snack(
          context,
          friendly ? 'Davetin süresi doldu.' : 'Meydan okumanın süresi doldu.',
          warn: true,
        );
        return;
      }
      await ready(context, id);
    } finally {
      _busy = false;
    }
  }
}

/// Savaş satırını izler; [until] sağlanınca diyaloğu [result] ile kapatır.
class _RowWatcher extends StatefulWidget {
  const _RowWatcher({
    required this.battleId,
    required this.until,
    required this.builder,
    this.result,
    this.timeout,
  });

  final String battleId;
  final bool Function(Map<String, dynamic> row) until;
  final bool Function(Map<String, dynamic> row)? result;
  final Widget Function(int secondsLeft) builder;
  final Duration? timeout;

  @override
  State<_RowWatcher> createState() => _RowWatcherState();
}

class _RowWatcherState extends State<_RowWatcher> {
  RealtimeChannel? _ch;
  Timer? _tick;
  int _elapsed = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ch = PvpService.watchBattle(widget.battleId, _check);
    // Yayın kaçarsa diye her saniye bir kez de satıra bakılır (2 sn'de bir).
    _tick = Timer.periodic(const Duration(seconds: 1), (_) async {
      setState(() => _elapsed++);
      final t = widget.timeout;
      if (t != null && _elapsed >= t.inSeconds) return _close(false);
      if (_elapsed.isEven) {
        final row = await PvpService.fetchBattle(widget.battleId);
        if (row != null) _check(row);
      }
    });
  }

  void _check(Map<String, dynamic> row) {
    if (_done || !widget.until(row)) return;
    _close(widget.result?.call(row) ?? true);
  }

  void _close(bool value) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(value);
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(PvpService.unwatch(_ch));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.timeout;
    return widget.builder(
      t == null ? 0 : (t.inSeconds - _elapsed).clamp(0, 99),
    );
  }
}

/// "Sırayı rakibe ver" penceresi: 10 sn içinde ilk basan sırayı verir,
/// rakip başlar; basan savaş boyu gizli kritik şansı kazanır, ikinci
/// başlayan +1 Kut alır. Kimse basmazsa başlayan rastgele.
class _GentlemanPanel extends StatefulWidget {
  const _GentlemanPanel({required this.battleId});

  final String battleId;

  @override
  State<_GentlemanPanel> createState() => _GentlemanPanelState();
}

class _GentlemanPanelState extends State<_GentlemanPanel> {
  RealtimeChannel? _ch;
  Timer? _tick;
  int _left = 10;
  bool _pressed = false;
  bool _done = false;
  String? _rival;

  @override
  void initState() {
    super.initState();
    _ch = PvpService.watchBattle(widget.battleId, _check);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (_done) return;
      setState(() => _left = (_left - 1).clamp(0, 10));
      if (_left == 0) {
        final setup = await PvpService.begin(widget.battleId);
        if (setup != null) {
          final row = await PvpService.fetchBattle(widget.battleId);
          if (row != null) _finish(row);
        }
      }
    });
    PvpService.fetchBattle(widget.battleId).then((row) async {
      if (row == null) return;
      final me = PvpService.myId;
      final other = row['player_a'] == me ? row['player_b'] : row['player_a'];
      if (other is String) {
        final n = await PvpService.nameOf(other);
        if (mounted) setState(() => _rival = n);
      }
      _check(row);
    });
  }

  void _check(Map<String, dynamic> row) {
    if (row['phase'] == 'savas') _finish(row);
  }

  void _finish(Map<String, dynamic> row) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(row);
  }

  Future<void> _give() async {
    if (_pressed) return;
    setState(() => _pressed = true);
    await PvpService.giveTurn(widget.battleId);
    final row = await PvpService.fetchBattle(widget.battleId);
    if (row != null) _check(row);
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(PvpService.unwatch(_ch));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Rakibin: ${_rival ?? '…'}'),
      const SizedBox(height: 10),
      const Text(
        'Töreye uyup sırayı rakibine verebilirsin. İlk basan verir; '
        'kimse basmazsa başlayan rastgele seçilir.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      KamButton(
        onPressed: _pressed ? null : _give,
        icon: Icons.front_hand,
        asset: UiAsset.iconYield,
        label: _pressed ? 'Sıra verildi' : 'Sırayı rakibe ver ($_left)',
      ),
    ],
  );
}

class _Countdown extends StatefulWidget {
  const _Countdown({required this.seconds, required this.builder});

  final int seconds;
  final Widget Function(int left) builder;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late int _left = widget.seconds;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (--_left <= 0) {
        _t?.cancel();
        Navigator.of(context).pop(false);
        return;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_left);
}
