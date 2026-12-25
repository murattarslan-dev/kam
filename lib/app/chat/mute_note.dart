import '../l10n/tx.dart';

/// Susturulan oyuncuya yazmaya çalışınca söylenen (Murat 25 Ara). Susturma
/// oyundan değil, sunucudaki chat_mutes tablosundan yapılır. On yıldan uzun
/// süre süresiz sayılır.
String mutedNote(DateTime? until) {
  if (until == null || until.difference(DateTime.now()).inDays > 3650) {
    return tx(
      'Sohbette susturuldun, mesaj gönderemezsin.',
      'You are muted and cannot send messages.',
    );
  }
  String two(int n) => n.toString().padLeft(2, '0');
  final end =
      '${two(until.day)}.${two(until.month)}.${until.year} '
      '${two(until.hour)}:${two(until.minute)}';
  return tx(
    'Sohbette susturuldun. $end tarihine kadar mesaj gönderemezsin.',
    'You are muted. You cannot send messages until $end.',
  );
}
