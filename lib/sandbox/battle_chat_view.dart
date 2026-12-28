import 'dart:async';

import 'package:flutter/material.dart';

import '../app/chat/battle_chat.dart';
import '../app/chat/chat_service.dart';
import '../app/chat/mute_note.dart';
import '../app/friends/friend_service.dart';
import '../app/friends/report_dialog.dart';
import '../app/l10n/tx.dart';
import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'battle_hud.dart';

/// Yeni mesajlar canlı yayındaki gibi arenanın sol kenarından kayarak girer,
/// kısa süre kalıp solar (Murat 28 Ara). Dokunmayı kesmez.
class BattleChatPops extends StatefulWidget {
  const BattleChatPops(this.chat, {super.key, this.max = 3});

  final BattleChat chat;

  /// Bir mesajın ekranda kalma süresi.
  static const hold = Duration(milliseconds: 5000);

  /// Aynı anda en çok bu kadar mesaj.
  final int max;

  @override
  State<BattleChatPops> createState() => _BattleChatPopsState();
}

class _BattleChatPopsState extends State<BattleChatPops> {
  final _shown = <ChatMessage>[];
  final _timers = <Timer>{};

  @override
  void initState() {
    super.initState();
    widget.chat.onNew = _show;
  }

  @override
  void didUpdateWidget(BattleChatPops old) {
    super.didUpdateWidget(old);
    if (old.chat == widget.chat) return;
    old.chat.onNew = null;
    _shown.clear();
    widget.chat.onNew = _show;
  }

  @override
  void dispose() {
    widget.chat.onNew = null;
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _show(ChatMessage m) {
    if (FriendService.isBlocked(m.playerId)) return;
    setState(() {
      _shown.add(m);
      if (_shown.length > widget.max) _shown.removeAt(0);
    });
    late final Timer t;
    t = Timer(BattleChatPops.hold, () {
      _timers.remove(t);
      setState(() => _shown.remove(m));
    });
    _timers.add(t);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final m in _shown)
          TweenAnimationBuilder<double>(
            key: ValueKey(m.id),
            tween: Tween(begin: 0, end: 1),
            duration: BattleChatPops.hold,
            builder: (context, k, child) {
              final enter = Curves.easeOut.transform((k / 0.06).clamp(0, 1));
              final leave = ((k - 0.88) / 0.12).clamp(0.0, 1.0);
              return Opacity(
                opacity: enter * (1 - leave),
                child: Transform.translate(
                  offset: Offset(-40 * (1 - enter), 0),
                  child: child,
                ),
              );
            },
            child: _Pop(m),
          ),
      ],
    ),
  );
}

class _Pop extends StatelessWidget {
  const _Pop(this.m);

  final ChatMessage m;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
    decoration: const BoxDecoration(
      color: Color(0xB3150D08),
      borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
      border: Border(left: BorderSide(color: Hud.gold, width: 2)),
    ),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${m.name}  ',
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              color: Hud.gold,
            ),
          ),
          TextSpan(text: m.body),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, height: 1.25, color: Hud.bone),
    ),
  );
}

/// Günlük ekranındaki SOHBET sekmesi: bütün mesajlar ve yazma alanı.
class BattleChatView extends StatefulWidget {
  const BattleChatView(this.chat, {super.key});

  final BattleChat chat;

  @override
  State<BattleChatView> createState() => _BattleChatViewState();
}

class _BattleChatViewState extends State<BattleChatView> {
  final _text = TextEditingController();
  bool _sending = false;
  String? _note;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    final r = await widget.chat.send(_text.text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _note = switch (r) {
        ChatSendResult.ok || ChatSendResult.empty => null,
        ChatSendResult.tooFast => tx(
          'Çok hızlı yazıyorsun, biraz bekle.',
          'You are typing too fast, wait a moment.',
        ),
        ChatSendResult.locked => tx(
          'Savaş bitti, sohbet kapandı.',
          'The battle is over, the chat is closed.',
        ),
        ChatSendResult.muted => mutedNote(ChatService.mutedUntil),
        _ => tx('Mesaj gönderilemedi.', 'Could not send the message.'),
      };
    });
    if (r == ChatSendResult.ok) _text.clear();
  }

  /// Başkasının mesajına dokununca: şikâyet, engelle. Profil buradan
  /// açılmaz: oyuncu savaşın ortasında başka savaşa geçebilirdi.
  Future<void> _actions(ChatMessage m) async {
    final choice = await showParchmentDialog<String>(
      context,
      title: m.name,
      message: '"${m.body}"',
      actions: [
        ParchmentAction(tx('Engelle', 'Block'), 'block'),
        ParchmentAction(tx('Şikâyet et', 'Report'), 'report'),
        ParchmentAction(tx('Kapat', 'Close'), null, primary: true),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice == 'block') {
      await confirmBlock(context, playerId: m.playerId, name: m.name);
    } else {
      await showReportDialog(
        context,
        playerId: m.playerId,
        name: m.name,
        where: 'savas',
        messageId: m.id,
      );
    }
  }

  Widget _row(ChatMessage m) {
    final mine = m.playerId == ChatService.myId;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: mine ? null : () => _actions(m),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${m.name}  ',
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  color: mine ? KamColors.emberDark : KamColors.kilimRed,
                ),
              ),
              TextSpan(text: m.body),
            ],
          ),
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.3,
            color: KamColors.ink,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            widget.chat.messages,
            FriendService.blocked,
          ]),
          builder: (context, _) {
            final list = [
              for (final m in widget.chat.messages.value.reversed)
                if (!FriendService.isBlocked(m.playerId)) m,
            ];
            if (list.isEmpty) {
              return Center(
                child: Text(
                  tx(
                    'Henüz kimse yazmadı. İlk tezahüratı sen yap.',
                    'Nobody has written yet. Be the first to cheer.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: KamColors.inkDim),
                ),
              );
            }
            return ListView.builder(
              reverse: true,
              itemCount: list.length,
              itemBuilder: (_, i) => _row(list[i]),
            );
          },
        ),
      ),
      if (_note case final n?)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            n,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: KamColors.kilimRed),
          ),
        ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _text,
              maxLength: BattleChat.maxLength,
              textInputAction: TextInputAction.send,
              // Klavye açık kalsın: art arda tezahürat.
              onEditingComplete: () {},
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 14, color: KamColors.ink),
              decoration: InputDecoration(
                hintText: tx('Tezahürat yap…', 'Cheer…'),
                counterText: '',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _sending ? null : _send,
            tooltip: tx('Gönder', 'Send'),
            icon: const Icon(Icons.send),
            color: KamColors.kilimRed,
          ),
        ],
      ),
    ],
  );
}
