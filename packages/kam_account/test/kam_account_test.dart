import 'package:flutter_test/flutter_test.dart';
import 'package:kam_account/kam_account.dart';

void main() {
  group('DisplayName', () {
    test('boşlukları düzeltir', () {
      expect(DisplayName.normalize('  Kara   Kam '), 'Kara Kam');
    });
    test('boş ad geçersiz', () {
      expect(DisplayName.normalize('   '), isNull);
    });
    test('24 karakter sınırı', () {
      expect(DisplayName.normalize('a' * 24), 'a' * 24);
      expect(DisplayName.normalize('a' * 25), isNull);
    });
    test('aynı ad başkasında da olabilir: yalnız biçim denetlenir', () {
      expect(DisplayName.normalize('Kam'), 'Kam');
    });
  });

  group('ServerClock', () {
    test('sunucu saatinden ilerler, telefon saatini kullanmaz', () async {
      final server = DateTime.utc(2030, 1, 1, 12);
      final clock = ServerClock(() async => server);
      await clock.sync();
      final now = clock.now();
      expect(now.isBefore(server), isFalse);
      expect(now.difference(server).inSeconds, lessThan(2));
    });
    test('eşitlenmeden kullanılamaz', () {
      final clock = ServerClock(() async => DateTime.utc(2030));
      expect(clock.now, throwsStateError);
    });
    test('HTTP tarih başlığını çözer', () {
      expect(
        parseHttpDate('Tue, 15 Dec 2026 13:30:05 GMT'),
        DateTime.utc(2026, 12, 15, 13, 30, 5),
      );
    });
  });
}
