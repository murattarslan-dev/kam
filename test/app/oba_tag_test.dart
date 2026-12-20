import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/oba/oba_service.dart';

void main() {
  test('boy kısa adı Türkçe büyük harfe çevrilir ve denetlenir', () {
    expect(normalizeObaTag(' kayı '), 'KAYI');
    expect(normalizeObaTag('iğd'), 'İĞD');
    expect(isValidObaTag('ky'), isTrue);
    expect(isValidObaTag('çepn'), isTrue);
    expect(isValidObaTag('a'), isFalse);
    expect(isValidObaTag('kayıl'), isFalse);
    expect(isValidObaTag('k-y'), isFalse);
  });
}
