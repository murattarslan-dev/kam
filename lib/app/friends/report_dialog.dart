import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/parchment.dart';
import 'friend_service.dart';

/// Şikâyet penceresi: neden seçilir, sunucuya kaydedilir. [where]: 'profil',
/// 'genel' ya da 'ozel'; mesaj şikâyetinde [messageId] verilir.
Future<void> showReportDialog(
  BuildContext context, {
  required String playerId,
  required String name,
  String where = 'profil',
  int? messageId,
}) async {
  final reason = await showParchmentDialog<ReportReason>(
    context,
    title: '$name: şikâyet',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          messageId != null
              ? 'Bu mesajı neden şikâyet ediyorsun?'
              : 'Bu oyuncuyu neden şikâyet ediyorsun?',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        for (final r in ReportReason.values)
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Navigator.of(ctx).pop(r),
              style: TextButton.styleFrom(
                foregroundColor: KamColors.ink,
                textStyle: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              child: Text(r.label),
            ),
          ),
      ],
    ),
    actions: const [ParchmentAction('Vazgeç', null)],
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
    ReportResult.ok => 'Şikâyetin alındı. Teşekkürler.',
    ReportResult.limit => 'Bugün çok şikâyet gönderdin. Yarın yeniden dene.',
    ReportResult.failed => 'Şikâyet gönderilemedi.',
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
    title: '$name engellensin mi?',
    message:
        'Engellediğin oyuncu sana arkadaş isteği, özel mesaj ve meydan okuma '
        'gönderemez; genel sohbetteki mesajlarını görmezsin. Arkadaşsanız '
        'arkadaşlık biter. Engeli Arkadaşlar ekranından kaldırabilirsin.',
    actions: const [
      ParchmentAction('Vazgeç', false),
      ParchmentAction('Engelle', true, primary: true),
    ],
  );
  if (go != true) return false;
  final ok = await FriendService.block(playerId, name);
  if (context.mounted) {
    showParchmentNote(
      context,
      ok ? '$name engellendi.' : 'Engellenemedi.',
      warn: !ok,
    );
  }
  return ok;
}
