import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../friends/dm_service.dart';
import '../friends/friend_service.dart';
import '../friends/report_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../oba/oba_service.dart';
import '../profile/player_avatar.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import 'chat_service.dart';

/// Sohbet ekranı (Murat 19 Ara): ortak "genel" kanal, en yeni mesaj altta.
/// Bir oyuncunun adına dokununca o oyuncunun profili açılır; başkasının
/// mesajına uzun basınca şikâyet/engelleme. Engellenen oyuncuların genel
/// sohbetteki mesajları gizlenir. [peerId] verilirse aynı ekran o
/// arkadaşla özel sohbettir (Murat 20 Ara).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.peerId, this.peerName, this.oba = false});

  final String? peerId;
  final String? peerName;

  /// Oba sohbeti (Murat 20 Ara): yalnız obanın üyeleri okur/yazar.
  final bool oba;

  /// Obanın sohbetini açar.
  static Future<void> openOba(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const ChatScreen(oba: true)));

  /// Arkadaşla özel sohbeti açar.
  static Future<void> openDm(
    BuildContext context, {
    required String peerId,
    required String peerName,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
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

  @override
  void initState() {
    super.initState();
    final peer = widget.peerId;
    if (peer != null) {
      _dm = DmService.open(peer, widget.peerName ?? '');
    } else if (widget.oba) {
      unawaited(ObaService.refreshChat());
    } else {
      unawaited(ChatService.refresh());
    }
  }

  @override
  void dispose() {
    _dm?.close();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final l = L.of(context);
    final text = _ctrl.text;
    if (text.trim().isEmpty) return;
    setState(() => _sending = true);
    final dm = _dm;
    final r = dm != null
        ? await dm.send(text)
        : widget.oba
        ? await ObaService.sendChat(text)
        : await ChatService.send(text);
    if (!mounted) return;
    setState(() => _sending = false);
    final note = switch (r) {
      ChatSendResult.ok || ChatSendResult.empty => null,
      ChatSendResult.tooFast => l.chatTooFast,
      ChatSendResult.offline => l.chatOffline,
      ChatSendResult.failed => l.chatFailed,
      ChatSendResult.notFriends =>
        'Yalnız arkadaşlarına özel mesaj gönderebilirsin.',
    };
    if (note == null) {
      _ctrl.clear();
      _focus.requestFocus();
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(parchmentSnack(note));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          kamUpper(
            context,
            _dm != null
                ? _dm!.peerName
                : widget.oba
                ? (ObaService.state.value.oba?.name ?? 'Oba')
                : l.chatTitle,
          ),
        ),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: const KamBackButton(),
        ),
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
                    _ChannelBar(dm: _dm, oba: widget.oba),
                    Expanded(child: _MessageList(dm: _dm, oba: widget.oba)),
                    _Composer(
                      maxLength: _dm != null
                          ? DmService.maxLength
                          : widget.oba
                          ? ObaService.chatMaxLength
                          : ChatService.maxLength,
                      controller: _ctrl,
                      focus: _focus,
                      sending: _sending,
                      onSend: _send,
                    ),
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

/// Kanal başlığı: kazınmış yazı ve altında Orhun şeridi.
class _ChannelBar extends StatelessWidget {
  const _ChannelBar({this.dm, this.oba = false});

  final DmConversation? dm;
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
            dm != null
                ? 'Özel sohbet'
                : oba
                ? 'Oba sohbeti'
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
                      ? '${dm.peerName} ile henüz konuşmadınız. İlk sözü sen söyle.'
                      : oba
                      ? 'Obada henüz kimse konuşmadı. İlk sözü sen söyle.'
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
                    ? 'profil'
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

  /// Şikâyette mesajın yeri: 'genel' ya da 'ozel'.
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
        child: Text(
          m.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: mine ? KamColors.ember : KamColors.gold,
          ),
        ),
      ),
    );
    final timeText = Text(
      time,
      style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
    );
    final bubble = _Bubble(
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
    message: '"${m.body.length > 80 ? '${m.body.substring(0, 80)}…' : m.body}"',
    actions: const [
      ParchmentAction('Engelle', 'block'),
      ParchmentAction('Şikâyet et', 'report'),
      ParchmentAction('Profil', 'profile', primary: true),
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
  });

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
                      : const Icon(Icons.send, size: 20, color: KamColors.gold),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = Row(
      children: [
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
