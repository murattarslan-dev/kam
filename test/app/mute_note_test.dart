import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/chat/chat_service.dart';
import 'package:kam/app/chat/mute_note.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('susturulanın mesajı: bitiş zamanı sunucudan okunur', () {
    final r = ChatService.muted(
      const PostgrestException(
        message: 'sohbet: susturuldu',
        code: 'MU001',
        details: '2026-12-26T07:00:00Z',
      ),
    );
    expect(r, ChatSendResult.muted);
    expect(ChatService.mutedUntil!.toUtc(), DateTime.utc(2026, 12, 26, 7));
  });

  test('süreli susturmada tarih söylenir, süresizde söylenmez', () {
    final soon = DateTime.now().add(const Duration(days: 1));
    expect(mutedNote(soon), contains('${soon.year}'));
    final far = DateTime.now().add(const Duration(days: 36500));
    expect(mutedNote(far), isNot(contains('${far.year}')));
    expect(mutedNote(null), mutedNote(far));
  });
}
