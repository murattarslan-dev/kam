import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/sandbox/texts.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  tearDown(() => setAppLanguage('tr'));

  test('tx dile göre metin seçer', () {
    setAppLanguage('tr');
    expect(tx('Oba', 'Clan'), 'Oba');
    setAppLanguage('en');
    expect(tx('Oba', 'Clan'), 'Clan');
    setAppLanguage('de'); // desteklenmeyen dil İngilizceye düşer
    expect(appIsTurkish, isFalse);
  });

  test('savaş metinleri İngilizcede İngilizce', () {
    setAppLanguage('en');
    expect(miracleName(MiracleId.kargasa), 'Chaos');
    expect(teamName(Team.gok), 'Sky');
    expect(heroDisplayName('bozkurt'), 'Grey Wolf');
    expect(tozName('uluma'), 'Howl');
    setAppLanguage('tr');
    expect(miracleName(MiracleId.kargasa), 'Kargaşa');
    expect(heroDisplayName('bozkurt'), 'Bozkurt');
    expect(tozName('uluma'), 'Uluma');
  });
}
