import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/gen/app_localizations.dart';
import '../profile/player_avatar.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import 'chat_service.dart';

/// Sohbet ekranı (Murat 19 Ara): ortak "genel" kanal, en yeni mesaj altta.
/// Bir oyuncunun adına dokununca o oyuncunun profili açılır.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    unawaited(ChatService.refresh());
  }

  @override
  void dispose() {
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
    final r = await ChatService.send(text);
    if (!mounted) return;
    setState(() => _sending = false);
    final note = switch (r) {
      ChatSendResult.ok || ChatSendResult.empty => null,
      ChatSendResult.tooFast => l.chatTooFast,
      ChatSendResult.offline => l.chatOffline,
      ChatSendResult.failed => l.chatFailed,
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
        title: Text(kamUpper(context, l.chatTitle)),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: l.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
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
                    const _ChannelBar(),
                    const Expanded(child: _MessageList()),
                    _Composer(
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
  const _ChannelBar();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionTitle(l.chatChannelGeneral),
          const OrhunStrip(size: 12, opacity: 0.45),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return ValueListenableBuilder<List<ChatMessage>>(
      valueListenable: ChatService.messages,
      builder: (context, list, _) {
        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l.chatNoMessages,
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
            final prev = i + 1 < list.length ? list[list.length - 2 - i] : null;
            // Aynı oyuncunun art arda mesajlarında ad bir kez yazılır.
            final grouped =
                prev != null &&
                prev.playerId == m.playerId &&
                m.at.difference(prev.at).inMinutes < 3;
            return _MessageRow(message: m, showName: !grouped);
          },
        );
      },
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message, required this.showName});

  final ChatMessage message;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final m = message;
    // Oyuncunun kendi mesajları sağa yaslı, avatarsız (Murat 19 Ara).
    final mine = m.playerId == ChatService.myId;
    final time =
        '${m.at.hour.toString().padLeft(2, '0')}:'
        '${m.at.minute.toString().padLeft(2, '0')}';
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
              children: [
                if (!mine)
                  Flexible(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => openChatPlayer(context, m),
                      child: Text(
                        m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: KamColors.gold,
                        ),
                      ),
                    ),
                  ),
                if (!mine) const SizedBox(width: 8),
                Text(
                  time,
                  style: const TextStyle(
                    fontSize: 11,
                    color: KamColors.boneDim,
                  ),
                ),
              ],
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
    return Padding(
      padding: EdgeInsets.only(top: showName ? 10 : 3),
      child: LayoutBuilder(
        builder: (context, box) {
          final maxW = box.maxWidth * (mine ? 0.82 : 0.78);
          final limited = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: bubble,
          );
          if (mine) {
            return Align(alignment: Alignment.centerRight, child: limited);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                child: showName
                    ? GestureDetector(
                        onTap: () => openChatPlayer(context, m),
                        child: PlayerAvatar(
                          playerId: m.playerId,
                          name: m.name,
                          size: 38,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 6),
              Flexible(child: limited),
            ],
          );
        },
      ),
    );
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
    required this.controller,
    required this.focus,
    required this.sending,
    required this.onSend,
  });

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
      maxLength: ChatService.maxLength,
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
