import 'dart:async';

import 'package:flutter/material.dart';

import '../chat/chat_screen.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_service.dart';
import '../ranking/ranking_screen.dart' show groupThousands;
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import 'dm_service.dart';
import 'friend_service.dart';
import 'invite_screen.dart';
import '../l10n/tx.dart';

/// Arkadaşlar ekranı (Murat 20 Ara): kam adıyla oyuncu arama, gelen
/// istekler (kabul/ret), arkadaş listesi (çevrimiçi, okunmamış mesaj,
/// özel sohbet), gönderilen istekler (geri al) ve engelli listesi.
/// Liste Realtime ile canlı: istek gelince ya da kabul edilince yenilenir.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _query = TextEditingController();
  List<PlayerHit>? _hits;
  bool _searching = false;
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(FriendService.refresh());
    unawaited(FriendService.refreshBlocked());
    unawaited(DmService.refreshUnread());
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 2) {
      showParchmentNote(
        context,
        tx('En az 2 harf yaz.', 'Type at least 2 letters.'),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final hits = await FriendService.search(q);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _searching = false;
    });
  }

  Future<void> _run(String id, Future<void> Function() job) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _request(String id, String name) => _run(id, () async {
    final r = await FriendService.request(id);
    if (mounted) {
      showParchmentNote(
        context,
        friendRequestText(r, name),
        warn:
            r != FriendRequestResult.sent &&
            r != FriendRequestResult.becameFriends,
      );
    }
  });

  Future<void> _answer(FriendEntry e, bool accept) =>
      _run(e.playerId, () async {
        try {
          final ok = await FriendService.answer(e, accept);
          if (mounted && accept) {
            showParchmentNote(
              context,
              ok
                  ? tx(
                      '${e.name} ile artık arkadaşsınız.',
                      'You and ${e.name} are now friends.',
                    )
                  : tx(
                      'İstek artık geçerli değil.',
                      'The request is no longer valid.',
                    ),
              warn: !ok,
            );
          }
        } on FriendLimitError {
          if (mounted) {
            showParchmentNote(
              context,
              tx(
                'Arkadaş sınırı dolu (${FriendService.maxFriends}).',
                'Friend limit reached (${FriendService.maxFriends}).',
              ),
              warn: true,
            );
          }
        } catch (_) {
          if (mounted) {
            showParchmentNote(
              context,
              tx('Bağlantı kurulamadı.', 'Could not connect.'),
              warn: true,
            );
          }
        }
      });

  Future<void> _cancel(FriendEntry e) =>
      _run(e.playerId, () => FriendService.remove(e.playerId));

  Future<void> _unblock(String id, String name) => _run(id, () async {
    await FriendService.unblock(id);
    if (mounted)
      showParchmentNote(
        context,
        tx('$name için engel kaldırıldı.', '$name was unblocked.'),
      );
  });

  void _profile(String id, String name) =>
      PlayerProfileScreen.open(context, playerId: id, name: name);

  @override
  Widget build(BuildContext context) {
    return KamPage(
      title: tx('Arkadaşlar', 'Friends'),
      maxWidth: 600,
      background: UiAsset.profileBackground,
      children: [
        _SearchBox(
          controller: _query,
          searching: _searching,
          onSearch: _search,
        ),
        if (_hits != null) ...[
          const SizedBox(height: 10),
          ValueListenableBuilder<FriendState>(
            valueListenable: FriendService.state,
            builder: (context, st, _) => _Section(
              title: tx('Arama sonuçları', 'Search results'),
              empty: tx(
                'Bu adla kam bulunamadı.',
                'No kam found with this name.',
              ),
              onClose: () => setState(() => _hits = null),
              children: [
                for (final h in _hits!)
                  _PlayerRow(
                    id: h.id,
                    name: h.name,
                    power: h.power,
                    onTap: () => _profile(h.id, h.name),
                    trailing: _hitAction(st.relationTo(h.id), h),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        KamButton(
          label: tx('Arkadaş davet et', 'Invite friends'),
          asset: UiAsset.iconAddFriend,
          icon: Icons.person_add,
          onPressed: () => InviteScreen.open(context),
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<FriendState>(
          valueListenable: FriendService.state,
          builder: (context, st, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (st.incoming.isNotEmpty) ...[
                _Section(
                  title: tx(
                    'Gelen istekler (${st.incoming.length})',
                    'Incoming requests (${st.incoming.length})',
                  ),
                  children: [
                    for (final e in st.incoming)
                      _PlayerRow(
                        id: e.playerId,
                        name: e.name,
                        power: e.power,
                        onTap: () => _profile(e.playerId, e.name),
                        trailing: _busy.contains(e.playerId)
                            ? const _Spinner()
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  KamCloseButton(
                                    tooltip: tx('Reddet', 'Decline'),
                                    onPressed: () => _answer(e, false),
                                  ),
                                  const SizedBox(width: 6),
                                  KamIconButton(
                                    asset: UiAsset.iconAccept,
                                    icon: Icons.check,
                                    tooltip: tx('Kabul et', 'Accept'),
                                    onPressed: () => _answer(e, true),
                                  ),
                                ],
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              _FriendList(state: st, onProfile: _profile),
              if (st.outgoing.isNotEmpty) ...[
                const SizedBox(height: 14),
                _Section(
                  title: tx(
                    'Gönderilen istekler (${st.outgoing.length})',
                    'Sent requests (${st.outgoing.length})',
                  ),
                  children: [
                    for (final e in st.outgoing)
                      _PlayerRow(
                        id: e.playerId,
                        name: e.name,
                        power: e.power,
                        onTap: () => _profile(e.playerId, e.name),
                        trailing: _busy.contains(e.playerId)
                            ? const _Spinner()
                            : KamSmallButton(
                                label: tx('Geri al', 'Withdraw'),
                                onTap: () => _cancel(e),
                                quiet: true,
                              ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        ValueListenableBuilder<Map<String, String>>(
          valueListenable: FriendService.blocked,
          builder: (context, blocked, _) {
            if (blocked.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _Section(
                title: tx(
                  'Engellenenler (${blocked.length})',
                  'Blocked (${blocked.length})',
                ),
                children: [
                  for (final MapEntry(key: id, value: name) in blocked.entries)
                    _PlayerRow(
                      id: id,
                      name: name,
                      onTap: () => _profile(id, name),
                      trailing: _busy.contains(id)
                          ? const _Spinner()
                          : KamSmallButton(
                              label: tx('Engeli kaldır', 'Unblock'),
                              onTap: () => _unblock(id, name),
                              quiet: true,
                            ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _hitAction(FriendRelation rel, PlayerHit h) {
    if (_busy.contains(h.id)) return const _Spinner();
    if (FriendService.isBlocked(h.id)) {
      return _Tag(tx('Engelli', 'Blocked'));
    }
    return switch (rel) {
      FriendRelation.friend => _Tag(tx('Arkadaş', 'Friend')),
      FriendRelation.outgoing => _Tag(tx('İstek gitti', 'Request sent')),
      FriendRelation.incoming => KamSmallButton(
        label: tx('Kabul et', 'Accept'),
        onTap: () => _request(h.id, h.name),
      ),
      FriendRelation.none => KamIconButton(
        asset: UiAsset.iconAddFriend,
        icon: Icons.person_add,
        tooltip: tx('Arkadaş ekle', 'Add friend'),
        onPressed: () => _request(h.id, h.name),
      ),
    };
  }
}

/// Arkadaş listesi: çevrimiçi olanlar üstte; okunmamış mesaj rozeti,
/// özel sohbet düğmesi.
class _FriendList extends StatelessWidget {
  const _FriendList({required this.state, required this.onProfile});

  final FriendState state;
  final void Function(String id, String name) onProfile;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: PvpService.online,
      builder: (context, online, _) => ValueListenableBuilder<Map<String, int>>(
        valueListenable: DmService.unread,
        builder: (context, unread, _) {
          final list = [...state.friends]
            ..sort((a, b) {
              final ao = online.contains(a.playerId) ? 0 : 1;
              final bo = online.contains(b.playerId) ? 0 : 1;
              if (ao != bo) return ao - bo;
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });
          return _Section(
            title: tx(
              'Arkadaşlar (${state.friends.length}/${FriendService.maxFriends})',
              'Friends (${state.friends.length}/${FriendService.maxFriends})',
            ),
            empty: state.loaded
                ? tx(
                    'Henüz arkadaşın yok. Kam adıyla ara ya da sıralamada, '
                        'sohbette bir oyuncunun profilinden istek gönder.',
                    'You have no friends yet. Search by kam name, or send a request from a '
                        'player\'s profile in the rankings or chat.',
                  )
                : tx('Yükleniyor…', 'Loading…'),
            children: [
              for (final e in list)
                _PlayerRow(
                  id: e.playerId,
                  name: e.name,
                  power: e.power,
                  online: online.contains(e.playerId),
                  onTap: () => onProfile(e.playerId, e.name),
                  trailing: _MessageButton(
                    count: unread[e.playerId] ?? 0,
                    onTap: () => ChatScreen.openDm(
                      context,
                      peerId: e.playerId,
                      peerName: e.name,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.empty,
    this.onClose,
  });

  final String title;
  final List<Widget> children;
  final String? empty;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SectionTitle(title)),
              if (onClose != null)
                KamCloseButton(size: 34, onPressed: onClose!),
            ],
          ),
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
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.id,
    required this.name,
    required this.trailing,
    this.power,
    this.online,
    this.onTap,
  });

  final String id;
  final String name;
  final int? power;
  final bool? online;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      PlayerAvatar(playerId: id, name: name, size: 36),
                      if (online != null)
                        Positioned(
                          right: -1,
                          bottom: -1,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: online!
                                  ? const Color(0xFF5BC26A)
                                  : const Color(0xFF7A6F62),
                              border: Border.all(
                                color: KamColors.leatherDeep,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: KamColors.bone,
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
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.searching,
    required this.onSearch,
  });

  final TextEditingController controller;
  final bool searching;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('Kam ara', 'Find a kam')),
          Row(
            children: [
              Expanded(
                child: KamFieldFrame(
                  child: TextField(
                    controller: controller,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => onSearch(),
                    maxLength: 24,
                    cursorColor: KamColors.gold,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      color: KamColors.bone,
                    ),
                    decoration: InputDecoration(
                      hintText: tx('Kam adı', 'Kam name'),
                      hintStyle: TextStyle(
                        fontFamily: KamFonts.title,
                        color: KamColors.boneDim,
                      ),
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              searching
                  ? const _Spinner()
                  : KamIconButton(
                      asset: UiAsset.iconSearch,
                      icon: Icons.search,
                      tooltip: tx('Ara', 'Search'),
                      size: 46,
                      onPressed: onSearch,
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Yazı kutusu çerçevesi: Murat'ın giriş alanı (input_field, 9-slice).
class KamFieldFrame extends StatelessWidget {
  const KamFieldFrame({super.key, required this.child});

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

/// Satırdaki küçük düğme: Töz düğmesi çerçevesi (KamFrame) + altın Cinzel.
/// Ana eylem ([quiet] false) köz parıltılı çerçeveyle öne çıkar.
class KamSmallButton extends StatelessWidget {
  const KamSmallButton({
    super.key,
    required this.label,
    required this.onTap,
    this.quiet = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    return KamFrame(
      onTap: onTap,
      selected: !quiet,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: quiet ? KamColors.boneDim : KamColors.gold,
        ),
      ),
    );
  }
}

class _MessageButton extends StatelessWidget {
  const _MessageButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        KamIconButton(
          asset: UiAsset.iconMessage,
          icon: Icons.chat_bubble,
          tooltip: tx('Özel mesaj', 'Private message'),
          onPressed: onTap,
        ),
        if (count > 0) Positioned(right: -6, top: -6, child: CountBadge(count)),
      ],
    );
  }
}

/// Kırmızı sayı rozeti (okunmamış mesaj, gelen istek).
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: KamColors.kilimRed,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: KamColors.gold),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: KamFonts.title,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: KamColors.bone,
          height: 1.2,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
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
