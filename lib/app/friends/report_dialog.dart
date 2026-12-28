import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'friend_service.dart';
import '../l10n/tx.dart';

/// Şikâyet penceresi: neden seçilir, sunucuya kaydedilir. [where]: 'profil',
/// 'genel', 'boy', 'ozel' ya da 'savas'; mesaj şikâyetinde [messageId] verilir.
Future<void> showReportDialog(
  BuildContext context, {
  required String playerId,
  required String name,
  String where = 'profil',
  int? messageId,
}) async {
  final reason = await showParchmentDialog<ReportReason>(
    context,
    title: tx('$name: şikâyet', 'Report $name'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          messageId != null
              ? tx(
                  'Bu mesajı neden şikâyet ediyorsun?',
                  'Why are you reporting this message?',
                )
              : tx(
                  'Bu oyuncuyu neden şikâyet ediyorsun?',
                  'Why are you reporting this player?',
                ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        for (final r in ReportReason.values)
          Builder(
            builder: (ctx) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: KamFrame(
                onTap: () => Navigator.of(ctx).pop(r),
                semanticLabel: r.label,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Text(
                  r.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: KamColors.bone,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
    actions: [ParchmentAction(tx('Vazgeç', 'Cancel'), null)],
  );
  if (reason == null || !context.mounted) return;
  final result = await FriendService.report(
    playerId: playerId,
    reason: reason,
    context: where,
    messageId: messageId,
  );
  if (!context.mounted) return;
  showParchmentNote(context, switch (result) {
    ReportResult.ok => tx(
      'Şikâyetin alındı. Teşekkürler.',
      'Your report was received. Thank you.',
    ),
    ReportResult.limit => tx(
      'Bugün çok şikâyet gönderdin. Yarın yeniden dene.',
      'You sent many reports today. Try again tomorrow.',
    ),
    ReportResult.failed => tx(
      'Şikâyet gönderilemedi.',
      'Could not send the report.',
    ),
  }, warn: result != ReportResult.ok);
  if (result == ReportResult.ok && !FriendService.isBlocked(playerId)) {
    await confirmBlock(context, playerId: playerId, name: name);
  }
}

/// Engelleme onayı; engellendiyse true.
Future<bool> confirmBlock(
  BuildContext context, {
  required String playerId,
  required String name,
}) async {
  final go = await showParchmentDialog<bool>(
    context,
    title: tx('$name engellensin mi?', 'Block $name?'),
    message: tx(
      'Engellediğin oyuncu sana arkadaş isteği, özel mesaj ve meydan okuma '
          'gönderemez; genel sohbetteki mesajlarını görmezsin. Arkadaşsanız '
          'arkadaşlık biter. Engeli Arkadaşlar ekranından kaldırabilirsin.',
      'A blocked player cannot send you friend requests, private messages or '
          'challenges, and you will not see their messages in general chat. If you are friends, '
          'the friendship ends. You can unblock them from the Friends screen.',
    ),
    actions: [
      ParchmentAction(tx('Vazgeç', 'Cancel'), false),
      ParchmentAction(tx('Engelle', 'Block'), true, primary: true),
    ],
  );
  if (go != true) return false;
  final ok = await FriendService.block(playerId, name);
  if (context.mounted) {
    showParchmentNote(
      context,
      ok
          ? tx('$name engellendi.', '$name was blocked.')
          : tx('Engellenemedi.', 'Could not block.'),
      warn: !ok,
    );
  }
  return ok;
}
