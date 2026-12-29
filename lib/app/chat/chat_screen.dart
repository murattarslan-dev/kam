import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../friends/dm_service.dart';
import '../friends/friend_service.dart';
import '../friends/friends_screen.dart' show CountBadge;
import '../friends/report_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../oba/oba_screen.dart';
import '../oba/oba_service.dart';
import '../profile/looks.dart';
import '../profile/player_avatar.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../widgets/prologue_lock.dart';
import '../story/story_progress.dart';
import '../push/notice_prefs.dart';
import '../push/notice_settings.dart';
import 'chat_service.dart';
import 'mute_note.dart';
import 'chat_unread.dart';
import 'package:kam_core/kam_core.dart' show stickerBody, stickerOf;

import 'stickers.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// Sohbetin sekmesi (Murat 20 Ara: bütün sohbetler tek ekranda).
enum ChatTab {
  genel('sohbet'),
  oba('sohbet/boy'),
  ozel('sohbet/ozel');

  const ChatTab(this.seen);

  /// Ekran kaydındaki adı (analytics/play_log.dart).
  final String seen;
}

/// Sohbet ekranı (Murat 19-20 Ara): üstte Genel / Oba / Özel sekmeleri.
/// Genel tüm oyuncuların kanalı, Oba yalnız obanın üyeleri, Özel
/// arkadaşlarla birebir (önce arkadaş listesi, dokununca konuşma). Bir
/// oyuncunun adına dokununca profili açılır; başkasının mesajına uzun
/// basınca şikâyet/engelleme. Engellenen oyuncuların mesajları gizlenir.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.peerId,
    this.peerName,
    this.oba = false,
    this.tab,
  });

  /// Verilirse Özel sekmesinde bu arkadaşla konuşma açık gelir.
  final String? peerId;
  final String? peerName;

  /// Oba sekmesiyle açılır.
  final bool oba;

  /// Açılış sekmesi (verilmezse [peerId]/[oba]'ya göre, yoksa Genel).
  final ChatTab? tab;

  /// Oba sohbetini açar.
  static Future<void> openOba(BuildContext context) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const Seen('sohbet/boy'),
          builder: (_) => const ChatScreen(oba: true),
        ),
      );

  /// Arkadaşla özel sohbeti açar.
  static Future<void> openDm(
    BuildContext context, {
    required String peerId,
    required String peerName,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('sohbet/ozel'),
      builder: (_) => ChatScreen(peerId: peerId, peerName: peerName),
    ),
  );

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;
  DmConversation? _dm;
  late ChatTab _tab =
      widget.tab ??
      (widget.peerId != null
          ? ChatTab.ozel
          : widget.oba
          ? ChatTab.oba
          : ChatTab.genel);

  bool get _oba => _tab == ChatTab.oba;

  @override
  void initState() {
    super.initState();
    final peer = widget.peerId;
    if (peer != null) _dm = DmService.open(peer, widget.peerName ?? '');
    _load(_tab);
    _markOpen();
  }

  /// Açık sohbetin rozeti sıfırlanır.
  void _markOpen() => ChatUnread.instance.show(switch (_tab) {
    ChatTab.genel => ChatBadge.general,
    ChatTab.oba => ChatBadge.clan,
    ChatTab.ozel => null,
  });

  void _load(ChatTab t) {
    switch (t) {
      case ChatTab.genel:
        unawaited(ChatService.refresh());
      case ChatTab.oba:
        unawaited(ObaService.refreshChat());
      case ChatTab.ozel:
        unawaited(DmService.refreshUnread());
        unawaited(DmService.refreshThreads());
    }
  }

  void _switch(ChatTab t) {
    PlayLog.instance.tab(context, t.seen);
    setState(() {
      if (t != ChatTab.ozel) {
        _dm?.close();
        _dm = null;
      }
      _tab = t;
    });
    _load(t);
    _markOpen();
  }

  void _openDm(String peerId, String name) {
    setState(() {
      _dm?.close();
      _dm = DmService.open(peerId, name);
    });
  }

  void _closeDm() {
    setState(() {
      _dm?.close();
      _dm = null;
    });
    unawaited(DmService.refreshUnread());
  }

  @override
  void dispose() {
    // Ağaç kapanırken dinleyenler yeniden çizilemez.
    scheduleMicrotask(() => ChatUnread.instance.show(null));
    _dm?.close();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() => _deliver(_ctrl.text, clear: true);

  /// Çıkartma penceresini açar, seçileni gönderir.
  Future<void> _sticker() async {
    if (_sending) return;
    final id = await showStickerPicker(context);
    if (id == null || !mounted) return;
    await _deliver(stickerBody(id), clear: false);
  }

  Future<void> _deliver(String text, {required bool clear}) async {
    if (_sending) return;
    final l = L.of(context);
    if (text.trim().isEmpty) return;
    setState(() => _sending = true);
    final dm = _dm;
    final r = dm != null
        ? await dm.send(text)
        : _oba
        ? await ObaService.sendChat(text)
        : await ChatService.send(text);
    if (!mounted) return;
    setState(() => _sending = false);
    final note = switch (r) {
      ChatSendResult.ok || ChatSendResult.empty => null,
      ChatSendResult.tooFast => l.chatTooFast,
      ChatSendResult.offline => l.chatOffline,
      ChatSendResult.failed => l.chatFailed,
      ChatSendResult.blocked => tx(
        'Bu oyuncuya mesaj gönderemezsin.',
        'You cannot message this player.',
      ),
      ChatSendResult.locked => tx(
        'Bu çıkartma seti sende açık değil.',
        'You have not unlocked this sticker set.',
      ),
      ChatSendResult.muted => mutedNote(ChatService.mutedUntil),
    };
    if (note == null) {
      if (clear) {
        _ctrl.clear();
        _focus.requestFocus();
      }
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(parchmentSnack(note));
    }
  }

  Widget _body() {
    final dm = _dm;
    if (_tab == ChatTab.ozel && dm == null) {
      return _DmList(onOpen: _openDm);
    }
    if (_oba) {
      return ValueListenableBuilder<ObaState>(
        valueListenable: ObaService.state,
        builder: (context, st, _) =>
            st.oba == null ? const _NoObaNote() : _conversation(null),
      );
    }
    return _conversation(dm);
  }

  Widget _conversation(DmConversation? dm) => Column(
    children: [
      if (dm != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            children: [
              KamBackButton(size: 34, onPressed: _closeDm),
              const SizedBox(width: 8),
              PlayerAvatar(playerId: dm.peerId, name: dm.peerName, size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dm.peerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: KamColors.gold,
                  ),
                ),
              ),
            ],
          ),
        )
      else
        _ChannelBar(oba: _oba),
      Expanded(
        child: _MessageList(dm: dm, oba: _oba),
      ),
      _Composer(
        maxLength: dm != null
            ? DmService.maxLength
            : _oba
            ? ObaService.chatMaxLength
            : ChatService.maxLength,
        controller: _ctrl,
        focus: _focus,
        sending: _sending,
        onSend: _send,
        onSticker: _sticker,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    if (!StoryProgress.instance.prologueDone) {
      return PrologueLockPage(title: l.chatTitle);
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, l.chatTitle)),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: const KamBackButton(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: KamIconButton(
              asset: UiAsset.iconSettings,
              icon: Icons.settings,
              tooltip: tx('Bildirimler', 'Notifications'),
              onPressed: () => NoticeSettingsScreen.open(context),
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.profileBackground,
            glow: Alignment(0, 0.9),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x660A0705), Color(0xCC0A0705)],
                stops: [0.1, 0.6],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      child: ListenableBuilder(
                        listenable: ChatUnread.instance,
                        builder: (context, _) {
                          String label(ChatBadge b, String name) {
                            final n = ChatUnread.instance.of(b);
                            if (n == 0) return name;
                            return '$name (${n > 99 ? '99+' : n})';
                          }

                          return KamTabs<ChatTab>(
                            tabs: [
                              (
                                ChatTab.genel,
                                label(
                                  ChatBadge.general,
                                  tx('Genel', 'General'),
                                ),
                                null,
                                Icons.public,
                              ),
                              (
                                ChatTab.oba,
                                label(ChatBadge.clan, tx('Boy', 'Clan')),
                                null,
                                Icons.holiday_village_outlined,
                              ),
                              (
                                ChatTab.ozel,
                                label(ChatBadge.private, tx('Özel', 'Private')),
                                null,
                                Icons.mail_lock_outlined,
                              ),
                            ],
                            selected: _tab,
                            onChanged: _switch,
                          );
                        },
                      ),
                    ),
                    Expanded(child: _body()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Oba sekmesi, obasızken.
class _NoObaNote extends StatelessWidget {
  const _NoObaNote();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SlotIcon(UiAsset.iconOba, Icons.groups, size: 64),
          const SizedBox(height: 10),
          Text(
            tx(
              'Boy sohbeti boyun üyelerine açık. Bir boya katıl ya da '
                  'kendi boyunu kur.',
              'Clan chat is open to clan members. Join a clan or '
                  'found your own.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: KamColors.bone,
              shadows: [Shadow(color: Colors.black, blurRadius: 6)],
            ),
          ),
          const SizedBox(height: 12),
          KamSmallButton(
            label: tx('Boylar', 'Clans'),
            icon: Icons.groups,
            onTap: () => ObaScreen.open(context),
          ),
        ],
      ),
    ),
  );
}

/// Özel sekmesi (Murat 20 Ara): önce sohbetler, kişinin altında son mesaj,
/// en yeni üstte; sonra henüz konuşulmamış arkadaşlar. Arkadaş olmayan
/// biriyle de konuşulabilir (profilinden "Mesaj").
class _DmList extends StatelessWidget {
  const _DmList({required this.onOpen});

  final void Function(String id, String name) onOpen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<FriendState>(
    valueListenable: FriendService.state,
    builder: (context, st, _) => ValueListenableBuilder<List<DmThread>>(
      valueListenable: DmService.threads,
      builder: (context, threads, _) => ValueListenableBuilder<Map<String, String>>(
        valueListenable: FriendService.blocked,
        builder: (context, blocked, _) => ValueListenableBuilder<Map<String, int>>(
          valueListenable: DmService.unread,
          builder: (context, unread, _) {
            for (final f in st.friends) {
              DmService.rememberName(f.playerId, f.name);
            }
            final friendName = {for (final f in st.friends) f.playerId: f.name};
            final shown = [
              for (final t in threads)
                if (!blocked.containsKey(t.peerId)) t,
            ];
            final talked = {for (final t in shown) t.peerId};
            final rest =
                [
                  for (final f in st.friends)
                    if (!talked.contains(f.playerId)) f,
                ]..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
            if (shown.isEmpty && rest.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    st.loaded && DmService.threadsLoaded.value
                        ? tx(
                            'Henüz özel sohbetin yok. Bir oyuncunun profilinden '
                                '"Mesaj" ile yazabilirsin; arkadaşların da burada '
                                'görünür.',
                            'No private chats yet. Message any player from their '
                                'profile; your friends show up here too.',
                          )
                        : tx('Yükleniyor…', 'Loading…'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: KamColors.bone,
                      shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              children: [
                if (shown.isNotEmpty) ...[
                  SectionTitle(tx('Sohbetler', 'Chats')),
                  for (final t in shown)
                    _DmRow(
                      playerId: t.peerId,
                      name: friendName[t.peerId] ?? t.peerName,
                      last: t,
                      unread: unread[t.peerId] ?? 0,
                      onOpen: onOpen,
                    ),
                ],
                if (rest.isNotEmpty) ...[
                  SectionTitle(tx('Arkadaşlar', 'Friends')),
                  for (final f in rest)
                    _DmRow(
                      playerId: f.playerId,
                      name: f.name,
                      unread: unread[f.playerId] ?? 0,
                      onOpen: onOpen,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// Özel sekmesinde bir kişi: avatar, ad, altında son mesaj ve saati.
class _DmRow extends StatelessWidget {
  const _DmRow({
    required this.playerId,
    required this.name,
    required this.unread,
    required this.onOpen,
    this.last,
  });

  final String playerId;
  final String name;
  final int unread;
  final DmThread? last;
  final void Function(String id, String name) onOpen;

  static String _when(DateTime at) {
    final now = DateTime.now();
    final hm =
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    if (at.year == now.year && at.month == now.month && at.day == now.day) {
      return hm;
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (at.year == yesterday.year &&
        at.month == yesterday.month &&
        at.day == yesterday.day) {
      return tx('Dün', 'Yesterday');
    }
    return '${at.day.toString().padLeft(2, '0')}.'
        '${at.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final last = this.last;
    final bold = unread > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: KamFrame(
        onTap: () => onOpen(playerId, name),
        semanticLabel: last == null ? name : '$name: ${last.lastBody}',
        padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
        child: Row(
          children: [
            PlayerAvatar(playerId: playerId, name: name, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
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
                      ),
                      if (last != null)
                        Text(
                          _when(last.lastAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: bold ? KamColors.gold : KamColors.boneDim,
                          ),
                        ),
                    ],
                  ),
                  if (last != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        last.lastMine
                            ? tx(
                                'Sen: ${last.lastBody}',
                                'You: ${last.lastBody}',
                              )
                            : last.lastBody,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                          color: bold ? KamColors.bone : KamColors.boneDim,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (unread > 0) ...[const SizedBox(width: 8), CountBadge(unread)],
          ],
        ),
      ),
    );
  }
}

/// Kanal başlığı: kazınmış yazı ve altında Orhun şeridi.
class _ChannelBar extends StatelessWidget {
  const _ChannelBar({this.oba = false});

  final bool oba;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionTitle(
            oba
                ? tx(
                    'Boy: ${ObaService.state.value.oba?.name ?? ''}',
                    'Clan: ${ObaService.state.value.oba?.name ?? ''}',
                  )
                : l.chatChannelGeneral,
          ),
          const OrhunStrip(size: 12, opacity: 0.45),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({this.dm, this.oba = false});

  final DmConversation? dm;
  final bool oba;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dm = this.dm;
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: FriendService.blocked,
      builder: (context, blocked, _) => ValueListenableBuilder<List<ChatMessage>>(
        valueListenable:
            dm?.messages ?? (oba ? ObaService.chat : ChatService.messages),
        builder: (context, all, _) {
          // Engellenen oyuncuların mesajları görünmez.
          final list = blocked.isEmpty
              ? all
              : [
                  for (final m in all)
                    if (!blocked.containsKey(m.playerId)) m,
                ];
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  dm != null
                      ? tx(
                          '${dm.peerName} ile henüz konuşmadınız. İlk sözü sen söyle.',
                          'You and ${dm.peerName} have not talked yet. Say the first word.',
                        )
                      : oba
                      ? tx(
                          'Boyda henüz kimse konuşmadı. İlk sözü sen söyle.',
                          'Nobody in the clan has spoken yet. Say the first word.',
                        )
                      : l.chatNoMessages,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: KamColors.boneDim),
                ),
              ),
            );
          }
          // En yeni altta; liste ters çizilir ki açılışta sona kaymış olsun.
          return ListView.builder(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final m = list[list.length - 1 - i];
              final prev = i + 1 < list.length
                  ? list[list.length - 2 - i]
                  : null;
              // Aynı oyuncunun art arda mesajlarında ad bir kez yazılır.
              if (m.playerId.isEmpty) return _SystemRow(message: m);
              final grouped =
                  prev != null &&
                  prev.playerId.isNotEmpty &&
                  prev.playerId == m.playerId &&
                  m.at.difference(prev.at).inMinutes < 3;
              return _MessageRow(
                message: m,
                showName: !grouped,
                context: dm != null
                    ? 'ozel'
                    : oba
                    ? 'boy'
                    : 'genel',
              );
            },
          );
        },
      ),
    );
  }
}

/// Oba sohbetinde sistem satırı (katıldı, ayrıldı, yeni lider...).
class _SystemRow extends StatelessWidget {
  const _SystemRow({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        const OrhunStrip(size: 10, opacity: 0.35),
        const SizedBox(height: 4),
        Text(
          message.body,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontSize: 12,
            fontStyle: FontStyle.italic,
            color: KamColors.boneDim,
            shadows: [Shadow(color: Colors.black, blurRadius: 4)],
          ),
        ),
      ],
    ),
  );
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({
    required this.message,
    required this.showName,
    required this.context,
  });

  final ChatMessage message;
  final bool showName;

  /// Şikâyette mesajın yeri: 'genel', 'boy' ya da 'ozel'.
  final String context;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final where = this.context;
    // Oyuncunun kendi mesajları sağa yaslı, avatarı sağda (Murat 19 Ara).
    final mine = m.playerId == ChatService.myId;
    final time =
        '${m.at.hour.toString().padLeft(2, '0')}:'
        '${m.at.minute.toString().padLeft(2, '0')}';
    final nameText = Flexible(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openChatPlayer(context, m),
        child: ValueListenableBuilder<Map<String, String>>(
          valueListenable: ChatService.tags,
          builder: (context, tags, _) {
            // Genel sohbette adın önünde boyun kısa adı (Murat 20 Ara).
            final tag = where == 'genel' ? tags[m.playerId] ?? '' : '';
            return Text.rich(
              TextSpan(
                children: [
                  if (tag.isNotEmpty) chatTagSpan(tag),
                  TextSpan(text: m.name),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: mine ? KamColors.ember : KamColors.gold,
              ),
            );
          },
        ),
      ),
    );
    final timeText = Text(
      time,
      style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
    );
    final title = PlayerTitle(
      playerId: m.playerId,
      width: 150,
      padding: const EdgeInsets.only(top: 2, bottom: 3),
    );
    // Çıkartma balonsuz, büyükçe çizilir; ad ve saat üstünde.
    final sticker = stickerOf(m.body);
    final bubble = sticker != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (showName)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: mine
                        ? [timeText, const SizedBox(width: 8), nameText]
                        : [nameText, const SizedBox(width: 8), timeText],
                  ),
                ),
              if (showName) title,
              StickerImage(sticker),
            ],
          )
        : _Bubble(
            mine: mine,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (showName)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: mine
                        ? [timeText, const SizedBox(width: 8), nameText]
                        : [nameText, const SizedBox(width: 8), timeText],
                  ),
                if (showName) title,
                SelectableText(
                  m.body,
                  textAlign: mine ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    color: KamColors.bone,
                  ),
                ),
              ],
            ),
          );
    final avatar = SizedBox(
      width: 40,
      child: showName
          ? GestureDetector(
              onTap: () => openChatPlayer(context, m),
              child: PlayerAvatar(playerId: m.playerId, name: m.name, size: 38),
            )
          : null,
    );
    final row = Padding(
      padding: EdgeInsets.only(top: showName ? 10 : 3),
      child: LayoutBuilder(
        builder: (context, box) {
          final limited = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.78),
            child: bubble,
          );
          return Row(
            mainAxisAlignment: mine
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: mine
                ? [Flexible(child: limited), const SizedBox(width: 6), avatar]
                : [avatar, const SizedBox(width: 6), Flexible(child: limited)],
          );
        },
      ),
    );
    if (mine) return row;
    // Başkasının mesajına uzun basınca: profil, şikâyet, engelle.
    return GestureDetector(
      onLongPress: () => showMessageActions(context, m, where),
      child: row,
    );
  }
}

/// Bir mesajın eylemleri: profili aç, şikâyet et, engelle.
Future<void> showMessageActions(
  BuildContext context,
  ChatMessage m,
  String where,
) async {
  final choice = await showParchmentDialog<String>(
    context,
    title: m.name,
    message:
        '"${chatPreview(m.body).length > 80 ? '${chatPreview(m.body).substring(0, 80)}…' : chatPreview(m.body)}"',
    actions: [
      ParchmentAction(tx('Engelle', 'Block'), 'block'),
      ParchmentAction(tx('Şikâyet et', 'Report'), 'report'),
      ParchmentAction(tx('Profil', 'Profile'), 'profile', primary: true),
    ],
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 'profile':
      await openChatPlayer(context, m);
    case 'report':
      await showReportDialog(
        context,
        playerId: m.playerId,
        name: m.name,
        where: where,
        messageId: m.id,
      );
    case 'block':
      await confirmBlock(context, playerId: m.playerId, name: m.name);
  }
}

/// Varsayılan mesaj balonu: savaş ekranının alt paneli (bronz perçinli
/// deri, üstte kilim), ince kenarla. İleride balon özelleştirmeleri gelir.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.child});

  final bool mine;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.battlePanel)) {
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
        decoration: BoxDecoration(
          color: mine ? const Color(0xE62A1E15) : const Color(0xE6120D09),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: KamColors.bronze),
        ),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.battlePanel,
      scale: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 13),
        child: child,
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.maxLength,
    required this.controller,
    required this.focus,
    required this.sending,
    required this.onSend,
    required this.onSticker,
  });

  final VoidCallback onSticker;
  final int maxLength;
  final TextEditingController controller;
  final FocusNode focus;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final field = TextField(
      controller: controller,
      focusNode: focus,
      minLines: 1,
      maxLines: 3,
      maxLength: maxLength,
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
      textInputAction: TextInputAction.send,
      onSubmitted: (_) => onSend(),
      cursorColor: KamColors.gold,
      style: const TextStyle(color: KamColors.bone, fontSize: 14),
      decoration: InputDecoration(
        hintText: l.chatHint,
        hintStyle: const TextStyle(color: KamColors.boneDim),
        counterText: '',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
    );
    final send = Tooltip(
      message: l.chatSend,
      child: Semantics(
        button: true,
        label: l.chatSend,
        child: GestureDetector(
          onTap: sending ? null : onSend,
          child: SizedBox.square(
            dimension: 44,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AssetOr(
                  UiAsset.buttonIcon,
                  fit: BoxFit.contain,
                  fallback: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xCC120D09),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: KamColors.bronze, width: 1.5),
                    ),
                  ),
                ),
                Center(
                  child: sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: KamColors.gold,
                          ),
                        )
                      : const SlotIcon(
                          UiAsset.iconMessage,
                          Icons.send,
                          size: 24,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final sticker = Tooltip(
      message: tx('Çıkartma', 'Sticker'),
      child: IconButton(
        onPressed: sending ? null : onSticker,
        icon: const Icon(Icons.emoji_emotions_outlined),
        color: KamColors.gold,
        iconSize: 26,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 36, height: 40),
      ),
    );
    final row = Row(
      children: [
        sticker,
        const SizedBox(width: 2),
        Expanded(child: field),
        const SizedBox(width: 6),
        send,
      ],
    );
    // Yazma şeridi: savaş ekranındaki hedef şeridinin derisi.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: UiAssets.instance.has(UiAsset.targetStrip)
          ? NineSlice(
              UiAsset.targetStrip,
              scale: 2.2,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(26, 10, 22, 10),
                child: row,
              ),
            )
          : Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              decoration: BoxDecoration(
                color: const Color(0xE6120D09),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: KamColors.bronze),
              ),
              child: row,
            ),
    );
  }
}

/// Sohbetteki bir oyuncunun tam profil ekranını açar (sıralamadakiyle
/// aynı ekran; Murat 19 Ara: küçük pencere değil).
Future<void> openChatPlayer(BuildContext context, ChatMessage m) =>
    PlayerProfileScreen.open(context, playerId: m.playerId, name: m.name);

/// Boy kısa adı, oyuncu adının önünde: [KAY] Murat.
TextSpan chatTagSpan(String tag) => TextSpan(
  text: '[$tag] ',
  style: const TextStyle(
    fontFamily: KamFonts.title,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: KamColors.boneDim,
  ),
);
