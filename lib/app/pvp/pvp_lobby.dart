import 'dart:async';

import '../ui_assets.dart';
import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show maxedTeamKey;
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../../sandbox/battle_screen.dart';
import '../../sandbox/heroes.dart';
import '../../sandbox/setup_screen.dart';
import '../heroes/hero_progress.dart';
import '../story/miracle_unlocks.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'pvp_service.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// PvP akışları (Murat 19 Ara): arkadaşın profilinden dostluk maçı
/// (ganimetsiz), profilden meydan okuma (ganimetli; rakip çevrimdışıysa ya da reddederse
/// dijital kopyasıyla ganimetsiz savaş), gelen meydan okuma penceresi ve
/// yarım kalan savaşa dönüş.
class PvpLobby {
  PvpLobby._();

  static const _teamKey = 'pvp';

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
  /// Dostluk davetinde kadroyu ([choose]) davet eden seçer; kabul eden
  /// davetin kadrosuyla ([maxed]) girer (Murat 23 Ara).
  static Future<({List<String> ids, bool maxed})?> _pickTeam(
    BuildContext context,
    PvpPick mode, {
    bool maxed = false,
    bool choose = false,
  }) async {
    var full = maxed;
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        settings: const Seen('takim_secimi'),
        builder: (_) => SetupScreen(
          pvp: mode,
          maxed: maxed,
          initial: maxed
              ? GameServer.instance.data.teams[maxedTeamKey] ?? const []
              : const [],
          onMaxed: choose ? (v) => full = v : null,
        ),
      ),
    );
    if (ids == null || ids.isEmpty) return null;
    unawaited(
      GameServer.instance.call('set_team', {
        'kind': full ? maxedTeamKey : _teamKey,
        'heroes': ids,
      }),
    );
    return (ids: ids, maxed: full);
  }

  static Future<List<String>?> _savedTeam() async {
    await HeroProgress.loadAll();
    final ids = (GameServer.instance.data.teams[_teamKey] ?? const [])
        .where((id) => heroById.containsKey(id) && HeroProgress.owns(id))
        .toList();
    return ids.isEmpty ? null : ids;
  }

  static void _snack(BuildContext context, String text, {bool warn = false}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(parchmentSnack(text, warn: warn));

  // --------------------------------------------------------- savaş başı

  /// İki taraf hazır: "Sırayı rakibe ver" penceresi (10 sn), sonra savaş.
  /// Pencereyi yalnız savaşın başlaması (ya da iptali) kapatır; "Tamam",
  /// geri tuşu ya da dışına dokunmak oyuncuyu savaşın dışında bırakırdı.
  static Future<void> ready(BuildContext context, String battleId) async {
    final row = await showParchmentDialog<Map<String, dynamic>>(
      context,
      barrierDismissible: false,
      title: tx('Rakip hazır', 'Rival ready'),
      content: _GentlemanPanel(battleId: battleId),
      actions: const [],
    );
    if (!context.mounted) return;
    if (row == null) {
      _snack(
        context,
        tx('Savaş iptal edildi.', 'The battle was cancelled.'),
        warn: true,
      );
      return;
    }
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
          tx(
            'Savaş açılamadı: sürümler farklı olabilir.',
            'Could not open the battle: versions may differ.',
          ),
          warn: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const Seen('savas'),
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
    final pick = await _pickTeam(
      context,
      friendly ? PvpPick.friendly : PvpPick.challenge,
      choose: friendly,
    );
    if (pick == null || !context.mounted) return;
    final (:ids, :maxed) = pick;
    // Çevrimdışı rakip telefon bildirimiyle çağrılabilir (Murat 24 Ara).
    final call = !PvpService.isOnline(targetId);
    if (call) {
      final wait = await _offerCopy(
        context,
        targetId,
        targetName,
        ids,
        absent: _Absent.offline,
        maxed: maxed,
      );
      if (!wait || !context.mounted) return;
    }
    final String battleId;
    final int seconds;
    try {
      (id: battleId, :seconds) = friendly
          ? await PvpService.inviteFriend(
              targetId,
              ids,
              maxed: maxed,
              call: call,
            )
          : await PvpService.challenge(targetId, ids, call: call);
    } on PvpError catch (e) {
      if (context.mounted) {
        _snack(context, switch (e.code) {
          'unreachable' => tx(
            '$targetName bildirimle çağrılamıyor. Kopyasıyla savaşabilirsin.',
            '$targetName cannot be reached by notification. You can fight '
                'their copy.',
          ),
          'blocked' => tx(
            'Bu oyuncuya meydan okunamıyor.',
            'You cannot challenge this player.',
          ),
          'notFriend' => tx(
            '$targetName ile artık arkadaş değilsiniz.',
            'You and $targetName are no longer friends.',
          ),
          _ =>
            friendly
                ? tx('Davet gönderilemedi.', 'Could not send the invite.')
                : tx('Meydan okunamadı.', 'Could not send the challenge.'),
        }, warn: true);
      }
      return;
    } catch (_) {
      if (context.mounted) {
        _snack(
          context,
          friendly
              ? tx('Davet gönderilemedi.', 'Could not send the invite.')
              : tx('Meydan okunamadı.', 'Could not send the challenge.'),
          warn: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    final accepted = await showParchmentDialog<bool>(
      context,
      barrierDismissible: false,
      title: friendly
          ? tx(
              'Dostluk maçına çağırdın',
              'You invited them to a friendly match',
            )
          : tx('Meydan okudun', 'You challenged them'),
      content: _RowWatcher(
        battleId: battleId,
        timeout: Duration(seconds: seconds + 2),
        until: (row) => row['phase'] == 'hazirlik' || row['status'] == 'iptal',
        result: (row) => row['phase'] == 'hazirlik',
        builder: (left) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              call
                  ? tx(
                      '$targetName telefonundan çağrıldı, bekleniyor… $left',
                      '$targetName was called on their phone. Waiting… $left',
                    )
                  : maxed
                  ? tx(
                      '$targetName cevap veriyor ve takımını kuruyor… $left',
                      '$targetName is answering and building a team… $left',
                    )
                  : tx(
                      '$targetName cevap veriyor… $left',
                      '$targetName is answering… $left',
                    ),
            ),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [ParchmentAction(tx('Vazgeç', 'Cancel'), false)],
    );
    if (accepted == true) {
      if (context.mounted) await ready(context, battleId);
      return;
    }
    unawaited(PvpService.cancel(battleId));
    if (context.mounted) {
      await _offerCopy(
        context,
        targetId,
        targetName,
        ids,
        absent: call ? _Absent.noShow : _Absent.declined,
        maxed: maxed,
      );
    }
  }

  /// Rakibin kopyasını önerir. true: oyuncu çevrimdışı rakibi bildirimle
  /// çağırmayı seçti.
  static Future<bool> _offerCopy(
    BuildContext context,
    String targetId,
    String targetName,
    List<String> ids, {
    required _Absent absent,
    required bool maxed,
  }) async {
    final go = await showParchmentDialog<_CopyChoice>(
      context,
      title: switch (absent) {
        _Absent.offline => tx(
          '$targetName burada değil',
          '$targetName is not here',
        ),
        _Absent.declined => tx(
          '$targetName kabul etmedi',
          '$targetName declined',
        ),
        _Absent.noShow => tx('$targetName gelmedi', '$targetName did not come'),
      },
      message: maxed
          ? tx(
              '$targetName yerine dijital kopyası savaşabilir. İki taraf da '
                  'tam gelişmiş kahramanlarla girer: ganimet yok, Şan '
                  'değişmez.',
              'Instead of $targetName, their digital copy can fight. Both '
                  'sides use fully grown heroes: no spoils, Glory does not '
                  'change.',
            )
          : tx(
              '$targetName yerine dijital kopyası onun takımıyla savaşabilir. '
                  'Kopyayla savaş hazırlık maçı gibidir: ganimet yok, herkes '
                  'tam canla girer, Şan değişmez.',
              'Instead of $targetName, their digital copy can fight with their '
                  'team. A copy battle is like a practice match: no spoils, '
                  'everyone fights at full health, Glory does not change.',
            ),
      actions: [
        ParchmentAction(tx('Vazgeç', 'Cancel'), null),
        if (absent == _Absent.offline)
          ParchmentAction(
            tx('Bildirimle çağır', 'Call by notification'),
            _CopyChoice.call,
          ),
        ParchmentAction(
          tx('Kopyasıyla savaş', 'Fight the copy'),
          _CopyChoice.copy,
          primary: true,
        ),
      ],
    );
    if (go == _CopyChoice.call) return true;
    if (go == null || !context.mounted) return false;
    // Kopya sunucuda kurulur ve oynanır: rakibin kayıtlı PvP takımı,
    // sunucudaki gelişimiyle, tam canla; bot onun yerine oynar.
    final room = await BattleRoom.start({
      'kind': 'copy',
      'target': targetId,
      'team': ids,
      'maxed': maxed,
    });
    if (!context.mounted) return false;
    if (room == null) {
      _snack(
        context,
        tx(
          '$targetName henüz bir PvP takımı kurmamış.',
          '$targetName has not set up a PvP team yet.',
        ),
        warn: true,
      );
      return false;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const Seen('savas'),
        builder: (_) => BattleScreen(
          setup: room.setup,
          room: room,
          vsBot: true,
          practice: true,
          bot: room.record.bot,
          botName: tx('$targetName (kopya)', '$targetName (copy)'),
        ),
      ),
    );
    return false;
  }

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
    unawaited(checkIncoming());
  }

  /// Oyun kapalıyken gelen davet: açılışta ve bildirime dokununca bakılır.
  static Future<void> checkIncoming() async {
    try {
      final row = await PvpService.pendingInvite();
      if (row != null) await _onChallenge(row);
    } catch (e) {
      debugPrint('PvP: bekleyen davet okunamadı: $e');
    }
  }

  static String? _lastInvite;

  /// Davetin kalan süresi (sn), en çok 28.
  static int _secondsLeft(Map<String, dynamic> row) {
    final at = DateTime.tryParse('${row['expires_at']}');
    if (at == null) return 28;
    final left = at.millisecondsSinceEpoch - GameServer.instance.now();
    return (left ~/ 1000 - 2).clamp(0, 28);
  }

  static bool _busy = false;

  /// Davet tam gelişmiş kahramanlarla mı. Yayında kurulum eksik gelebilir
  /// (büyük alanlar atlanır); o zaman satır okunur.
  static Future<bool> _isMaxed(Map<String, dynamic> row) async {
    var setup = row['setup'];
    if (setup is! Map) {
      try {
        setup = (await PvpService.fetchBattle(row['id'] as String))?['setup'];
      } catch (_) {
        return false;
      }
    }
    return setup is Map && setup['maxed'] == true;
  }

  static Future<void> _onChallenge(Map<String, dynamic> row) async {
    final host = _host;
    if (host == null || !host.mounted || _busy) return;
    // Aynı davet hem yayından hem açılıştaki bakıştan gelebilir.
    if (row['id'] == _lastInvite) return;
    if (_secondsLeft(row) < 3) return;
    _lastInvite = row['id'] as String;
    final context = host.context;
    _busy = true;
    try {
      final id = row['id'] as String;
      final friendly = row['kind'] == 'dostluk';
      final maxed = friendly && await _isMaxed(row);
      final name = await PvpService.nameOf(row['player_a'] as String);
      if (!context.mounted) return;
      final accept = await showParchmentDialog<bool>(
        context,
        barrierDismissible: false,
        title: friendly
            ? tx('Dostluk maçı daveti', 'Friendly match invite')
            : tx('Meydan okuma!', 'Challenge!'),
        content: _Countdown(
          seconds: _secondsLeft(row),
          builder: (left) => Text(
            maxed
                ? tx(
                    '$name seni tam gelişmiş kahramanlarla dostluk maçına '
                        'çağırıyor. İkiniz de bütün kahramanlardan seçersiniz; '
                        'hepsi en üst kademe ve seviyede. Ganimet yok, Şan '
                        'değişmez.\n\n$left sn',
                    '$name invites you to a friendly match with fully grown '
                        'heroes. You both pick from every hero, all at the top '
                        'tier and level. No spoils, Glory does not change.'
                        '\n\n$left s',
                  )
                : friendly
                ? tx(
                    '$name seni dostluk maçına çağırıyor. Ganimet yok, herkes '
                        'tam canla girer, Şan değişmez.\n\n$left sn',
                    '$name invites you to a friendly match. No spoils: everyone '
                        'fights at full health, Glory does not change.\n\n$left s',
                  )
                : tx(
                    '$name sana meydan okuyor. Ganimetli savaş: kalan canla '
                        'girersin, kazanan Şan alır.\n\n$left sn',
                    '$name challenges you. A battle with spoils: you fight with your remaining '
                        'health and the winner gains Glory.\n\n$left s',
                  ),
          ),
        ),
        actions: [
          ParchmentAction(tx('Reddet', 'Decline'), false),
          ParchmentAction(tx('Kabul et', 'Accept'), true, primary: true),
        ],
      );
      if (!context.mounted) return;
      if (accept != true) {
        unawaited(PvpService.answer(id, false, null));
        return;
      }
      // Hızlı kabul: son PvP takımıyla (yoksa seçim). Tam gelişmişte
      // takım her zaman o an kurulur; son takım seçili gelir.
      var ids = maxed ? null : await _savedTeam();
      if (ids == null && context.mounted) {
        final pick = await _pickTeam(
          context,
          friendly ? PvpPick.friendly : PvpPick.challenge,
          maxed: maxed,
        );
        ids = pick?.ids;
      }
      if (ids == null) {
        unawaited(PvpService.answer(id, false, null));
        return;
      }
      final ok = await PvpService.answer(id, true, ids);
      if (!context.mounted) return;
      if (!ok) {
        _snack(
          context,
          friendly
              ? tx('Davetin süresi doldu.', 'Your invite expired.')
              : tx('Meydan okumanın süresi doldu.', 'Your challenge expired.'),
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

/// Rakip neden karşımızda değil.
enum _Absent { offline, declined, noShow }

enum _CopyChoice { call, copy }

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
        await _refresh(started: setup != null);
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
    // Rakip son anda vazgeçti: savaş hiç başlamayacak.
    if (row['status'] == 'iptal') _finish(null);
  }

  /// Satırı sunucudan okur. Bağlantı yoksa pencere açık kalır; süre bitince
  /// saniyede bir yeniden denenir.
  Future<void> _refresh({bool started = false}) async {
    try {
      final row = await PvpService.fetchBattle(widget.battleId);
      if (row == null) return;
      started ? _finish(row) : _check(row);
    } catch (e) {
      debugPrint('PvP: savaş satırı okunamadı: $e');
    }
  }

  void _finish(Map<String, dynamic>? row) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(row);
  }

  Future<void> _give() async {
    if (_pressed) return;
    setState(() => _pressed = true);
    await PvpService.giveTurn(widget.battleId);
    await _refresh();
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
      Text(tx('Rakibin: ${_rival ?? '…'}', 'Rival: ${_rival ?? '…'}')),
      const SizedBox(height: 10),
      Text(
        tx(
          'Töreye uyup sırayı rakibine verebilirsin. İlk basan verir; '
              'kimse basmazsa başlayan rastgele seçilir.',
          'Honoring the töre, you may yield the first turn to your rival. Whoever taps first yields; '
              'if nobody taps, the starter is chosen at random.',
        ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      KamButton(
        onPressed: _pressed ? null : _give,
        icon: Icons.front_hand,
        asset: UiAsset.iconYield,
        label: _pressed
            ? tx('Sıra verildi', 'Turn yielded')
            : tx('Sırayı rakibe ver ($_left)', 'Yield the turn ($_left)'),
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
