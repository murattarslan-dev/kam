import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../chat/chat_screen.dart';
import '../economy/wallet.dart';
import '../friends/friend_service.dart';
import '../profile/player_avatar.dart';
import '../ranking/power_ranking.dart' show RankScope;
import '../ranking/ranking_screen.dart' show RankingScreen, groupThousands;
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../widgets/prologue_lock.dart';
import '../story/story_progress.dart';
import 'boy_banners.dart';
import 'oba_service.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// Oba ekranı (Murat 20 Ara). Obasızken: gelen davetler, bekleyen
/// başvurular, oba arama ve "Oba kur". Obadayken: sancak ve ayarlar,
/// Üyeler / Başvurular sekmeleri, oba sohbeti, oba postası, ayrılma.
/// Oba pazarı Pazar'ın Oba sekmesinde.
class ObaScreen extends StatefulWidget {
  const ObaScreen({super.key, this.demoHits});

  /// Testler: arama yerine gösterilecek obalar.
  final List<Oba>? demoHits;

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('boy'),
      builder: (_) => const ObaScreen(),
    ),
  );

  @override
  State<ObaScreen> createState() => _ObaScreenState();
}

enum _Tab { members, requests }

class _ObaScreenState extends State<ObaScreen> {
  final _query = TextEditingController();
  List<Oba>? _hits;
  bool _searching = false;
  final _busy = <String>{};
  _Tab _tab = _Tab.members;

  @override
  void initState() {
    super.initState();
    if (widget.demoHits != null) {
      _hits = widget.demoHits;
      return;
    }
    unawaited(
      ObaService.refresh().then((_) {
        if (mounted && ObaService.state.value.oba == null) _search();
      }),
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _note(String? err, [String? ok]) {
    if (!mounted) return;
    if (err != null) {
      showParchmentNote(context, err, warn: true);
    } else if (ok != null) {
      showParchmentNote(context, ok);
    }
  }

  Future<void> _run(String key, Future<void> Function() job) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final hits = await ObaService.search(_query.text);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _searching = false;
    });
  }

  Future<void> _join(Oba o) => _run('oba${o.id}', () async {
    final (err, joined) = await ObaService.join(o.id);
    _note(err, obaJoinedText(o, joined: joined));
  });

  Future<void> _preview(Oba o) async {
    if (await showObaPreview(context, o)) await _join(o);
  }

  Future<void> _create() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => const _ObaFormDialog(),
    );
    if (ok == true && mounted) {
      final name = ObaService.state.value.oba?.name ?? '';
      showParchmentNote(
        context,
        tx(
          '$name boyu kuruldu. Sancağın dalgalansın!',
          '$name is founded. May your banner fly high!',
        ),
      );
    }
  }

  Future<void> _settings(Oba oba) async {
    await showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _ObaFormDialog(
        edit: oba,
        leader: ObaService.state.value.myRole == ObaRole.lider,
      ),
    );
  }

  Future<void> _mail() async {
    final res = await showDialog<(String, String)>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => const _MailDialog(),
    );
    if (res == null) return;
    final err = await ObaService.sendMail(res.$1, res.$2);
    _note(
      err,
      tx(
        'Boy postası bütün üyelere gitti.',
        'Clan mail was sent to all members.',
      ),
    );
  }

  Future<void> _leave(ObaState st) async {
    final leader = st.myRole == ObaRole.lider;
    final alone = st.members.length <= 1;
    final choice = await showParchmentDialog<String>(
      context,
      title: tx('Boydan ayrıl', 'Leave clan'),
      message: alone
          ? tx(
              'Boyda senden başka kimse yok; ayrılırsan boy dağılır.',
              'Nobody else is in the clan; if you leave, it disbands.',
            )
          : leader
          ? tx(
              'Liderliği bırakıp ayrılırsan liderlik en eski yardımcıya, yoksa '
                  'en eski üyeye geçer. Açık tekliflerin sana geri döner.',
              'If you leave, leadership passes to the oldest officer, or else '
                  'the oldest member. Your open offers come back to you.',
            )
          : tx(
              'Açık tekliflerin sana geri döner.',
              'Your open offers come back to you.',
            ),
      actions: [
        ParchmentAction(tx('Vazgeç', 'Cancel'), null),
        if (leader && !alone)
          ParchmentAction(tx('Boyu dağıt', 'Disband clan'), 'disband'),
        ParchmentAction(tx('Ayrıl', 'Leave'), 'leave', primary: true),
      ],
    );
    if (choice == null) return;
    if (choice == 'disband') {
      if (!mounted) return;
      final sure = await showParchmentDialog<bool>(
        context,
        title: tx('Boyu dağıt', 'Disband clan'),
        message: tx(
          'Bütün üyeler boydan çıkar, açık teklifler sahiplerine döner. '
              'Bu geri alınmaz.',
          'All members leave the clan and open offers return to their owners. '
              'This cannot be undone.',
        ),
        actions: [
          ParchmentAction(tx('Vazgeç', 'Cancel'), false),
          ParchmentAction(tx('Dağıt', 'Disband'), true, primary: true),
        ],
      );
      if (sure != true) return;
      _note(
        await ObaService.disband(),
        tx('Boy dağıldı.', 'The clan was disbanded.'),
      );
      return;
    }
    _note(
      await ObaService.leave(),
      tx('Boydan ayrıldın.', 'You left the clan.'),
    );
  }

  Future<void> _memberActions(ObaState st, ObaMember m) async {
    final me = ObaService.myId;
    final role = st.myRole;
    if (m.playerId == me || role == null) {
      _profile(m.playerId, m.name);
      return;
    }
    final leader = role == ObaRole.lider;
    final canKick =
        leader || (role == ObaRole.yardimci && m.role == ObaRole.uye);
    final choice = await showParchmentDialog<String>(
      context,
      title: m.name,
      message: m.role.label,
      actions: [
        if (canKick) ParchmentAction(tx('Boydan at', 'Kick from clan'), 'kick'),
        if (leader && m.role == ObaRole.uye)
          ParchmentAction(tx('Yardımcı yap', 'Make officer'), 'deputy'),
        if (leader && m.role == ObaRole.yardimci)
          ParchmentAction(tx('Üye yap', 'Make member'), 'member'),
        if (leader)
          ParchmentAction(
            tx('Liderliği devret', 'Hand over leadership'),
            'lead',
          ),
        ParchmentAction(tx('Profil', 'Profile'), 'profile', primary: true),
      ],
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'profile':
        _profile(m.playerId, m.name);
      case 'kick':
        final sure = await showParchmentDialog<bool>(
          context,
          title: tx('Boydan at', 'Kick from clan'),
          message: tx(
            '${m.name} boydan çıkarılsın mı?',
            'Kick ${m.name} from the clan?',
          ),
          actions: [
            ParchmentAction(tx('Vazgeç', 'Cancel'), false),
            ParchmentAction(tx('At', 'Kick'), true, primary: true),
          ],
        );
        if (sure == true) {
          _note(
            await ObaService.kick(m.playerId),
            tx(
              '${m.name} boydan çıkarıldı.',
              '${m.name} was kicked from the clan.',
            ),
          );
        }
      case 'deputy':
        _note(
          await ObaService.setRole(m.playerId, ObaRole.yardimci),
          tx('${m.name} artık yardımcı.', '${m.name} is now an officer.'),
        );
      case 'member':
        _note(
          await ObaService.setRole(m.playerId, ObaRole.uye),
          tx('${m.name} artık üye.', '${m.name} is now a member.'),
        );
      case 'lead':
        final sure = await showParchmentDialog<bool>(
          context,
          title: tx('Liderliği devret', 'Hand over leadership'),
          message: tx(
            'Liderlik ${m.name} adlı kama geçer, sen yardımcı olursun.',
            'Leadership passes to ${m.name} and you become an officer.',
          ),
          actions: [
            ParchmentAction(tx('Vazgeç', 'Cancel'), false),
            ParchmentAction(tx('Devret', 'Hand over'), true, primary: true),
          ],
        );
        if (sure == true) {
          _note(
            await ObaService.setRole(m.playerId, ObaRole.lider),
            tx(
              'Liderlik ${m.name} adlı kama geçti.',
              '${m.name} now leads the clan.',
            ),
          );
        }
    }
  }

  Future<void> _invitePlayer() async {
    final hit = await showParchmentSheet<PlayerHit>(
      context,
      title: tx('Boya davet et', 'Invite to clan'),
      builder: (_) => const _InviteSearch(),
    );
    if (hit == null) return;
    _note(
      await ObaService.invite(hit.id),
      tx(
        '${hit.name} boya davet edildi.',
        '${hit.name} was invited to the clan.',
      ),
    );
  }

  void _profile(String id, String name) =>
      PlayerProfileScreen.open(context, playerId: id, name: name);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ObaState>(
    valueListenable: ObaService.state,
    builder: (context, st, _) {
      final oba = st.oba;
      if (!StoryProgress.instance.prologueDone) {
        return PrologueLockPage(title: tx('Boy', 'Clan'));
      }
      return KamPage(
        title: tx(oba?.name ?? 'Oba', oba?.name ?? 'Clan'),
        maxWidth: 640,
        background: UiAsset.profileBackground,
        children: !st.loaded
            ? const [
                Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: _Spinner()),
                ),
              ]
            : oba == null
            ? _noOba(st)
            : _inOba(st, oba),
      );
    },
  );

  // ----------------------------------------------------------------- obasız

  List<Widget> _noOba(ObaState st) => [
    if (st.invites.isNotEmpty) ...[
      _Section(
        title: tx(
          'Davetler (${st.invites.length})',
          'Invites (${st.invites.length})',
        ),
        children: [
          for (final r in st.invites)
            _Row(
              leading: const SlotIcon(UiAsset.iconOba, Icons.groups, size: 34),
              title: r.obaName,
              subtitle: tx(
                'Seni boyuna çağırıyor.',
                'Invites you to their clan.',
              ),
              trailing: _busy.contains('req${r.id}')
                  ? const _Spinner()
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        KamCloseButton(
                          tooltip: tx('Reddet', 'Decline'),
                          onPressed: () => _run(
                            'req${r.id}',
                            () async =>
                                _note(await ObaService.answer(r, false)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        KamIconButton(
                          asset: UiAsset.iconAccept,
                          icon: Icons.check,
                          tooltip: tx('Katıl', 'Join'),
                          onPressed: () => _run(
                            'req${r.id}',
                            () async => _note(
                              await ObaService.answer(r, true),
                              tx(
                                '${r.obaName} boyuna katıldın.',
                                'You joined ${r.obaName}.',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
      const SizedBox(height: 14),
    ],
    if (st.myApplications.isNotEmpty) ...[
      _Section(
        title: tx('Başvuruların', 'Your requests'),
        children: [
          for (final r in st.myApplications)
            _Row(
              leading: const SlotIcon(UiAsset.iconOba, Icons.groups, size: 34),
              title: r.obaName,
              subtitle: tx('Onay bekliyor.', 'Awaiting approval.'),
              trailing: _busy.contains('req${r.id}')
                  ? const _Spinner()
                  : KamSmallButton(
                      label: tx('Geri al', 'Withdraw'),
                      primary: false,
                      onTap: () => _run(
                        'req${r.id}',
                        () async => _note(await ObaService.answer(r, false)),
                      ),
                    ),
            ),
        ],
      ),
      const SizedBox(height: 14),
    ],
    KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('Boy kur', 'Found a clan')),
          Text(
            tx(
              'Kendi boyunu kur, sancağını seç, kamları çağır. Boy içinde '
                  'sohbet eder, Pazar\'da birbirinizle takas edersiniz.',
              'Found your own clan, pick your banner, call the kams. Clan members '
                  'chat together and trade with each other in the Market.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: KamColors.bone, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Center(
            child: ListenableBuilder(
              listenable: Wallet.instance,
              builder: (context, _) => _CostButton(
                label: tx('Boy kur', 'Found a clan'),
                cost: ObaService.createCost,
                enough: Wallet.instance.akce >= ObaService.createCost,
                onTap: _create,
              ),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    _Section(
      title: tx('Boylar', 'Clans'),
      header: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: _FieldFrame(
                child: _plainField(
                  controller: _query,
                  hint: tx('Boy adı', 'Clan name'),
                  maxLength: 20,
                  onSubmitted: (_) => _search(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _searching
                ? const _Spinner()
                : KamIconButton(
                    asset: UiAsset.iconSearch,
                    icon: Icons.search,
                    tooltip: tx('Ara', 'Search'),
                    size: 46,
                    onPressed: _search,
                  ),
          ],
        ),
      ),
      empty: _hits == null
          ? tx('Yükleniyor…', 'Loading…')
          : tx(
              'Boy bulunamadı. İlk boyu sen kur!',
              'No clans found. Found the first one!',
            ),
      children: [
        for (final o in _hits ?? const <Oba>[])
          _ObaRow(
            oba: o,
            busy: _busy.contains('oba${o.id}'),
            pending: st.myApplications.any((r) => r.obaId == o.id),
            invited: st.invites.any((r) => r.obaId == o.id),
            onTap: () => _preview(o),
            onJoin: () => _join(o),
          ),
      ],
    ),
  ];

  // ---------------------------------------------------------------- obadaki

  List<Widget> _inOba(ObaState st, Oba oba) {
    final staff = st.isStaff;
    final reqCount = st.applications.length;
    return [
      KamPanel(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ObaBanner(oba: oba, size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        oba.tag.isEmpty ? oba.name : '[${oba.tag}] ${oba.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                          color: KamColors.gold,
                        ),
                      ),
                      if (oba.motto.isNotEmpty)
                        Text(
                          '"${oba.motto}"',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            color: KamColors.bone,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        tx(
                          '${oba.memberCount}/${ObaService.maxMembers} kişi · '
                              '${oba.joinMode.label} · sen: ${st.myRole?.label ?? ''}',
                          '${oba.memberCount}/${ObaService.maxMembers} members · '
                              '${oba.joinMode.label} · you: ${st.myRole?.label ?? ''}',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: KamColors.boneDim,
                        ),
                      ),
                      Row(
                        children: [
                          const SlotIcon(
                            UiAsset.iconPower,
                            Icons.shield_moon,
                            size: 14,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            groupThousands(st.power),
                            style: const TextStyle(
                              fontFamily: KamFonts.title,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: KamColors.gold,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Icon(
                            Icons.military_tech,
                            size: 15,
                            color: KamColors.gold,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            groupThousands(st.san),
                            style: const TextStyle(
                              fontFamily: KamFonts.title,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: KamColors.gold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                KamSmallButton(
                  label: tx('Sohbet', 'Chat'),
                  icon: Icons.forum,
                  onTap: () => ChatScreen.openOba(context),
                ),
                KamSmallButton(
                  label: tx('Sıralama', 'Ranking'),
                  icon: Icons.leaderboard,
                  primary: false,
                  onTap: () =>
                      RankingScreen.open(context, scope: RankScope.myClan),
                ),
                if (staff)
                  KamSmallButton(
                    label: tx('Davet et', 'Invite'),
                    icon: Icons.person_add,
                    primary: false,
                    onTap: _invitePlayer,
                  ),
                if (staff)
                  KamSmallButton(
                    label: tx('Boy postası', 'Clan mail'),
                    icon: Icons.mail,
                    primary: false,
                    onTap: _mail,
                  ),
                if (staff)
                  KamSmallButton(
                    label: tx('Ayarlar', 'Settings'),
                    icon: Icons.tune,
                    primary: false,
                    onTap: () => _settings(oba),
                  ),
                KamSmallButton(
                  label: tx('Ayrıl', 'Leave'),
                  icon: Icons.logout,
                  primary: false,
                  onTap: () => _leave(st),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (staff) ...[
        KamTabs<_Tab>(
          tabs: [
            (
              _Tab.members,
              tx(
                'Üyeler (${st.members.length})',
                'Members (${st.members.length})',
              ),
              null,
              Icons.groups,
            ),
            (
              _Tab.requests,
              reqCount > 0
                  ? tx('Başvurular ($reqCount)', 'Requests ($reqCount)')
                  : tx('Başvurular', 'Requests'),
              null,
              Icons.how_to_reg,
            ),
          ],
          selected: _tab,
          onChanged: (t) {
            PlayLog.instance.tab(
              context,
              t == _Tab.members ? 'boy' : 'boy/istekler',
            );
            setState(() => _tab = t);
          },
        ),
        const SizedBox(height: 10),
      ],
      if (!staff || _tab == _Tab.members)
        _Section(
          title: tx(
            'Üyeler (${st.members.length}/${ObaService.maxMembers})',
            'Members (${st.members.length}/${ObaService.maxMembers})',
          ),
          children: [
            for (final m in st.members)
              _Row(
                leading: PlayerAvatar(
                  playerId: m.playerId,
                  name: m.name,
                  size: 36,
                ),
                title: m.name,
                power: m.power,
                onTap: () => _memberActions(st, m),
                trailing: m.role == ObaRole.uye
                    ? const SizedBox.shrink()
                    : _RoleTag(m.role),
              ),
          ],
        )
      else ...[
        _Section(
          title: tx('Başvurular', 'Requests'),
          empty: tx('Bekleyen başvuru yok.', 'No pending requests.'),
          children: [
            for (final r in st.applications)
              _Row(
                leading: PlayerAvatar(
                  playerId: r.playerId,
                  name: r.playerName,
                  size: 36,
                ),
                title: r.playerName,
                power: r.power,
                onTap: () => _profile(r.playerId, r.playerName),
                trailing: _busy.contains('req${r.id}')
                    ? const _Spinner()
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          KamCloseButton(
                            tooltip: tx('Reddet', 'Decline'),
                            onPressed: () => _run(
                              'req${r.id}',
                              () async =>
                                  _note(await ObaService.answer(r, false)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          KamIconButton(
                            asset: UiAsset.iconAccept,
                            icon: Icons.check,
                            tooltip: tx('Kabul et', 'Accept'),
                            onPressed: () => _run(
                              'req${r.id}',
                              () async => _note(
                                await ObaService.answer(r, true),
                                tx(
                                  '${r.playerName} boya katıldı.',
                                  '${r.playerName} joined the clan.',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ),
        if (st.sentInvites.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Section(
            title: tx('Gönderilen davetler', 'Sent invites'),
            children: [
              for (final r in st.sentInvites)
                _Row(
                  leading: PlayerAvatar(
                    playerId: r.playerId,
                    name: r.playerName,
                    size: 36,
                  ),
                  title: r.playerName,
                  power: r.power,
                  onTap: () => _profile(r.playerId, r.playerName),
                  trailing: _busy.contains('req${r.id}')
                      ? const _Spinner()
                      : KamSmallButton(
                          label: tx('Geri al', 'Withdraw'),
                          primary: false,
                          onTap: () => _run(
                            'req${r.id}',
                            () async =>
                                _note(await ObaService.answer(r, false)),
                          ),
                        ),
                ),
            ],
          ),
        ],
      ],
      const SizedBox(height: 12),
      Text(
        tx(
          'Boy pazarı Pazar\'ın Boy sekmesinde: üyeler birbirine kendi '
              'koydukları bedelle mal satar.',
          'The clan market is in the Clan tab of the Market: members sell goods '
              'to each other at prices they set.',
        ),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontStyle: FontStyle.italic,
          color: KamColors.boneDim,
          shadows: [Shadow(color: Colors.black, blurRadius: 6)],
        ),
      ),
    ];
  }
}

/// Katılma ya da başvuru başarılı olunca gösterilen yazı.
String obaJoinedText(Oba o, {required bool joined}) => joined
    ? tx('${o.name} boyuna katıldın.', 'You joined ${o.name}.')
    : tx(
        'Başvurun ${o.name} boyuna gitti.',
        'Your request was sent to ${o.name}.',
      );

/// Boy önizlemesi: üyeler ve (obasızken) Katıl/Başvur. true: katılmak
/// istiyor.
Future<bool> showObaPreview(BuildContext context, Oba o) async {
  final members = await ObaService.membersOf(o.id);
  if (!context.mounted) return false;
  final st = ObaService.state.value;
  final pending = st.myApplications.any((r) => r.obaId == o.id);
  final invited = st.invites.any((r) => r.obaId == o.id);
  final join = await showParchmentSheet<bool>(
    context,
    title: o.name,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        if (o.motto.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '"${o.motto}"',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontStyle: FontStyle.italic,
                color: KamColors.ink,
              ),
            ),
          ),
        Text(
          tx(
            '${o.memberCount}/${ObaService.maxMembers} kişi · '
                '${o.joinMode.label}'
                '${o.minPower > 0 ? ' · en az ${groupThousands(o.minPower)} güç' : ''}',
            '${o.memberCount}/${ObaService.maxMembers} members · '
                '${o.joinMode.label}'
                '${o.minPower > 0 ? ' · at least ${groupThousands(o.minPower)} power' : ''}',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            color: KamColors.inkDim,
          ),
        ),
        const SizedBox(height: 8),
        for (final m in members)
          ParchmentRow(
            title: m.name,
            subtitle: m.role == ObaRole.uye
                ? groupThousands(m.power)
                : '${m.role.label} · ${groupThousands(m.power)}',
          ),
        const SizedBox(height: 12),
        if (st.oba != null)
          const SizedBox.shrink()
        else if (!pending && (invited || o.joinMode != ObaJoinMode.davet))
          Center(
            child: KamButton(
              label: invited || o.joinMode == ObaJoinMode.acik
                  ? tx('Katıl', 'Join')
                  : tx('Başvur', 'Request'),
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          )
        else
          Text(
            pending
                ? tx('Başvurun bekliyor.', 'Your request is pending.')
                : tx(
                    'Bu boya yalnız davetle girilir.',
                    'This clan is invite only.',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: KamColors.inkDim),
          ),
      ],
    ),
  );
  return join == true;
}

// ------------------------------------------------------------------ parçalar

/// Obanın sancağı: seçilen kahramanın portresi, takım zemini üstünde.
class ObaBanner extends StatelessWidget {
  const ObaBanner({super.key, required this.oba, this.size = 48});

  final Oba oba;
  final double size;

  @override
  Widget build(BuildContext context) =>
      BoySancakView(boySancakOf(oba.banner), size: size);
}

class _ObaRow extends StatelessWidget {
  const _ObaRow({
    required this.oba,
    required this.busy,
    required this.pending,
    required this.invited,
    required this.onTap,
    required this.onJoin,
  });

  final Oba oba;
  final bool busy;
  final bool pending;
  final bool invited;
  final VoidCallback onTap;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final full = oba.memberCount >= ObaService.maxMembers;
    final Widget action;
    if (busy) {
      action = const _Spinner();
    } else if (pending) {
      action = _Tag(tx('Bekliyor', 'Pending'));
    } else if (full) {
      action = _Tag(tx('Dolu', 'Full'));
    } else if (!invited && oba.joinMode == ObaJoinMode.davet) {
      action = _Tag(tx('Davetle', 'Invite'));
    } else {
      action = KamSmallButton(
        label: invited || oba.joinMode == ObaJoinMode.acik
            ? tx('Katıl', 'Join')
            : tx('Başvur', 'Request'),
        onTap: onJoin,
      );
    }
    return _Row(
      leading: ObaBanner(oba: oba, size: 40),
      title: oba.tag.isEmpty ? oba.name : '[${oba.tag}] ${oba.name}',
      subtitle:
          '${oba.memberCount}/${ObaService.maxMembers} · ${oba.joinMode.label}'
          '${oba.minPower > 0 ? ' · ${groupThousands(oba.minPower)}+' : ''}',
      onTap: onTap,
      trailing: action,
    );
  }
}

class _RoleTag extends StatelessWidget {
  const _RoleTag(this.role);

  final ObaRole role;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Text(
      kamUpper(context, role.label),
      style: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 11,
        letterSpacing: 1,
        color: role == ObaRole.lider ? KamColors.gold : KamColors.bone,
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.empty,
    this.header,
  });

  final String title;
  final List<Widget> children;
  final String? empty;
  final Widget? header;

  @override
  Widget build(BuildContext context) => KamPanel(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        ?header,
        if (children.isEmpty && empty != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              empty!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KamColors.boneDim),
            ),
          ),
        ...children,
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.trailing,
    this.subtitle,
    this.power,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final int? power;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x22000000),
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: KamColors.bronze.withValues(alpha: 0.25)),
    ),
    child: Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              children: [
                leading,
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: KamColors.bone,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: KamColors.boneDim,
                          ),
                        ),
                      if (power != null)
                        Row(
                          children: [
                            const SlotIcon(
                              UiAsset.iconPower,
                              Icons.shield_moon,
                              size: 14,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                groupThousands(power!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: KamFonts.title,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: KamColors.gold,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        trailing,
      ],
    ),
  );
}

/// Bedelli düğme: etiket + akçe bedeli (yetmezse kırmızı, pasif).
class _CostButton extends StatelessWidget {
  const _CostButton({
    required this.label,
    required this.cost,
    required this.enough,
    required this.onTap,
  });

  final String label;
  final int cost;
  final bool enough;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KamFrame(
    onTap: enough ? onTap : null,
    enabled: enough,
    selected: enough,
    semanticLabel: '$label ${groupThousands(cost)}',
    padding: const EdgeInsets.fromLTRB(16, 9, 14, 9),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kamUpper(context, label),
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 1,
            color: KamColors.gold,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          groupThousands(cost),
          style: TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: enough ? KamColors.bone : const Color(0xFFE5534B),
          ),
        ),
        const SizedBox(width: 4),
        const SlotIcon(UiAsset.iconAkce, Icons.toll, size: 20),
      ],
    ),
  );
}

class _FieldFrame extends StatelessWidget {
  const _FieldFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.textField)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xE6120D09),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: KamColors.bronze),
        ),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.textField,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
        child: child,
      ),
    );
  }
}

Widget _plainField({
  required TextEditingController controller,
  required String hint,
  required int maxLength,
  int maxLines = 1,
  ValueChanged<String>? onSubmitted,
  List<TextInputFormatter>? formatters,
  TextInputType? keyboard,
}) => TextField(
  controller: controller,
  maxLength: maxLength,
  maxLines: maxLines,
  minLines: 1,
  keyboardType: keyboard,
  inputFormatters: formatters,
  textInputAction: maxLines > 1
      ? TextInputAction.newline
      : TextInputAction.done,
  onSubmitted: onSubmitted,
  cursorColor: KamColors.gold,
  style: const TextStyle(
    fontFamily: KamFonts.title,
    fontWeight: FontWeight.w700,
    color: KamColors.bone,
  ),
  decoration: InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      fontFamily: KamFonts.title,
      color: KamColors.boneDim,
    ),
    counterText: '',
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    filled: false,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
  ),
);

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 12,
        color: KamColors.boneDim,
      ),
    ),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(8),
    child: SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: KamColors.gold),
    ),
  );
}

/// Koyu deri pencere (Pazar seçim penceresiyle aynı: dialogPanel).
class _DarkDialog extends StatelessWidget {
  const _DarkDialog({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SectionTitle(title)),
              KamCloseButton(
                size: 34,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Flexible(child: SingleChildScrollView(child: child)),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: UiAssets.instance.has(UiAsset.dialogPanel)
            ? NineSlice(UiAsset.dialogPanel, scale: 5, child: body)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: KamColors.leather,
                  border: Border.all(color: KamColors.bronze, width: 2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: body,
              ),
      ),
    );
  }
}

/// Oba kurma ya da ayarlar penceresi.
class _ObaFormDialog extends StatefulWidget {
  const _ObaFormDialog({this.edit, this.leader = false});

  final Oba? edit;

  /// Kısa adı yalnız lider değiştirir.
  final bool leader;

  @override
  State<_ObaFormDialog> createState() => _ObaFormDialogState();
}

class _ObaFormDialogState extends State<_ObaFormDialog> {
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  late final _tag = TextEditingController(text: widget.edit?.tag ?? '');
  late final _motto = TextEditingController(text: widget.edit?.motto ?? '');
  late final _power = TextEditingController(
    text: (widget.edit?.minPower ?? 0) > 0 ? '${widget.edit!.minPower}' : '',
  );
  late ObaJoinMode _mode = widget.edit?.joinMode ?? ObaJoinMode.acik;
  late String _banner = boySancakOf(
    widget.edit?.banner ?? boySancaklari.first.id,
  ).id;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _tag.dispose();
    _motto.dispose();
    _power.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final edit = widget.edit;
    final name = _name.text.trim();
    final nameChanged = edit != null && widget.leader && name != edit.name;
    if ((edit == null || nameChanged) &&
        (name.length < 3 || name.length > 20)) {
      setState(
        () => _error = tx(
          'Boy adı 3-20 harf olmalı.',
          'Clan name must be 3-20 letters.',
        ),
      );
      return;
    }
    final tagText = _tag.text.trim();
    final tagEditable = edit == null || widget.leader;
    final tagChanged =
        tagEditable && normalizeObaTag(tagText) != (edit?.tag ?? '');
    if (tagChanged && !isValidObaTag(tagText)) {
      setState(
        () => _error = tx(
          'Kısa ad 2-4 harf ya da rakam olmalı.',
          'Tag must be 2-4 letters or digits.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final minPower = int.tryParse(_power.text.trim()) ?? 0;
    final err = edit == null
        ? await ObaService.create(
            name: name,
            tag: tagText,
            motto: _motto.text,
            mode: _mode,
            banner: _banner,
            minPower: minPower,
          )
        : await ObaService.update(
            name: nameChanged ? name : null,
            tag: tagChanged ? tagText : null,
            motto: _motto.text.trim(),
            mode: _mode,
            banner: _banner,
            minPower: minPower,
          );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Text(
      kamUpper(context, t),
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 12,
        letterSpacing: 1,
        color: KamColors.gold,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final edit = widget.edit;
    return _DarkDialog(
      title: edit == null
          ? tx('Boy kur', 'Found a clan')
          : tx('Boy ayarları', 'Clan settings'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (edit == null || widget.leader) ...[
            _label(tx('Boy adı', 'Clan name')),
            _FieldFrame(
              child: _plainField(
                controller: _name,
                hint: tx('3-20 harf', '3-20 letters'),
                maxLength: 20,
              ),
            ),
          ],
          if (edit == null || widget.leader) ...[
            _label(tx('Kısa ad', 'Tag')),
            _FieldFrame(
              child: _plainField(
                controller: _tag,
                hint: tx('2-4 harf ya da rakam', '2-4 letters or digits'),
                maxLength: 4,
                formatters: [_TagFormatter()],
              ),
            ),
          ],
          _label(tx('Söz (isteğe bağlı)', 'Motto (optional)')),
          _FieldFrame(
            child: _plainField(
              controller: _motto,
              hint: tx('Boyun sözü', 'Clan motto'),
              maxLength: 120,
              maxLines: 2,
            ),
          ),
          _label(tx('Katılma', 'Joining')),
          KamTabs<ObaJoinMode>(
            tabs: [
              for (final m in ObaJoinMode.values) (m, m.label, null, null),
            ],
            selected: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _mode.hint,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
            ),
          ),
          _label(
            tx(
              'En az savaş gücü (isteğe bağlı)',
              'Minimum war power (optional)',
            ),
          ),
          _FieldFrame(
            child: _plainField(
              controller: _power,
              hint: '0',
              maxLength: 9,
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ),
          _label(tx('Sancak', 'Banner')),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in boySancaklari)
                Semantics(
                  button: true,
                  selected: b.id == _banner,
                  label: b.name,
                  child: GestureDetector(
                    onTap: () => setState(() => _banner = b.id),
                    child: Container(
                      width: 64,
                      padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: b.id == _banner
                            ? const Color(0x33D9A441)
                            : Colors.transparent,
                        border: Border.all(
                          color: b.id == _banner
                              ? KamColors.gold
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BoySancakView(b, size: 52),
                          Text(
                            b.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: b.id == _banner
                                  ? KamColors.gold
                                  : KamColors.boneDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFE5534B)),
              ),
            ),
          const SizedBox(height: 14),
          Center(
            child: edit == null
                ? _busy
                      ? const _Spinner()
                      : ListenableBuilder(
                          listenable: Wallet.instance,
                          builder: (context, _) => _CostButton(
                            label: tx('Kur', 'Found'),
                            cost: ObaService.createCost,
                            enough:
                                Wallet.instance.akce >= ObaService.createCost,
                            onTap: _save,
                          ),
                        )
                : KamButton(
                    label: tx('Kaydet', 'Save'),
                    busy: _busy,
                    onPressed: _save,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Oba postası penceresi: başlık + metin; bütün üyelerin posta kutusuna.
class _MailDialog extends StatefulWidget {
  const _MailDialog();

  @override
  State<_MailDialog> createState() => _MailDialogState();
}

class _MailDialogState extends State<_MailDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _DarkDialog(
    title: tx('Boy postası', 'Clan mail'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tx(
            'Bütün üyelerin posta kutusuna düşer. Günde en çok 5 posta.',
            'Goes to every member\'s mailbox. At most 5 mails a day.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: KamColors.boneDim),
        ),
        const SizedBox(height: 8),
        _FieldFrame(
          child: _plainField(
            controller: _title,
            hint: tx('Başlık', 'Title'),
            maxLength: 60,
          ),
        ),
        const SizedBox(height: 8),
        _FieldFrame(
          child: _plainField(
            controller: _body,
            hint: tx('Mesaj', 'Message'),
            maxLength: 1000,
            maxLines: 6,
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: KamButton(
            label: tx('Gönder', 'Send'),
            onPressed: () {
              if (_body.text.trim().isEmpty) return;
              Navigator.of(context).pop((_title.text, _body.text));
            },
          ),
        ),
      ],
    ),
  );
}

/// Davet için kam arama (parşömen pencerede).
class _InviteSearch extends StatefulWidget {
  const _InviteSearch();

  @override
  State<_InviteSearch> createState() => _InviteSearchState();
}

class _InviteSearchState extends State<_InviteSearch> {
  final _q = TextEditingController();
  List<PlayerHit>? _hits;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_q.text.trim().length < 2) return;
    setState(() => _busy = true);
    final h = await FriendService.search(_q.text);
    if (!mounted) return;
    setState(() {
      _hits = h;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final members = {
      for (final m in ObaService.state.value.members) m.playerId,
    };
    final friends = FriendService.state.value.friends;
    final list =
        _hits ??
        [
          for (final f in friends)
            PlayerHit(id: f.playerId, name: f.name, power: f.power),
        ];
    return ListView(
      shrinkWrap: true,
      children: [
        Row(
          children: [
            Expanded(
              child: _FieldFrame(
                child: _plainField(
                  controller: _q,
                  hint: tx('Kam adı', 'Kam name'),
                  maxLength: 24,
                  onSubmitted: (_) => _search(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _busy
                ? const _Spinner()
                : KamIconButton(
                    asset: UiAsset.iconSearch,
                    icon: Icons.search,
                    tooltip: tx('Ara', 'Search'),
                    onPressed: _search,
                  ),
          ],
        ),
        const SizedBox(height: 6),
        if (_hits == null && friends.isNotEmpty)
          Text(
            tx('Arkadaşların', 'Your friends'),
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              color: KamColors.inkDim,
            ),
          ),
        for (final h in list)
          if (!members.contains(h.id))
            ParchmentRow(
              title: h.name,
              subtitle: groupThousands(h.power),
              onTap: () => Navigator.of(context).pop(h),
            ),
        if (list.isEmpty)
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              tx('Kam adıyla ara.', 'Search by kam name.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: KamColors.inkDim),
            ),
          ),
      ],
    );
  }
}

/// Kısa ad yazılırken harfleri büyütür, harf/rakam dışını atar.
class _TagFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final up = normalizeObaTag(
      newValue.text,
    ).replaceAll(RegExp(r'[^A-ZÇĞİÖŞÜ0-9]'), '');
    final t = up.length > 4 ? up.substring(0, 4) : up;
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}
