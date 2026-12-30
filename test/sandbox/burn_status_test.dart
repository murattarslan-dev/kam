import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/sandbox/arena/arena_fx.dart';
import 'package:kam/sandbox/arena/arena_view.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam/sandbox/texts.dart';
import 'package:kam_engine/kam_engine.dart';

Status _dot(String source) => Status(
  kind: StatusKind.poison,
  value: 0.05,
  ticksLeft: 2,
  tickOn: Side.b,
  source: source,
  sourceSide: Side.a,
);

void main() {
  tearDown(() => setAppLanguage('tr'));

  test('Alev Kanat yanık, İlk Su zehir görünür', () {
    final burn = _dot(Roster.semruk.toz1!.id);
    final poison = _dot(Roster.sahmeran.toz1!.id);
    expect(auraColor([burn]), FxColors.fire);
    expect(auraColor([poison]), FxColors.poison);
    expect(statusName(burn.kind, source: burn.source), 'Yanık');
    expect(statusName(poison.kind, source: poison.source), 'Zehir');
    expect(
      statusIcon(burn.kind, source: burn.source),
      isNot(statusIcon(poison.kind, source: poison.source)),
    );
  });

  test('Alev Kanat metninde zehir geçmez', () {
    for (final lang in ['tr', 'en']) {
      setAppLanguage(lang);
      final burn = tozDesc(Roster.semruk.toz1!).toLowerCase();
      expect(burn, isNot(matches('zehir|poison')));
      expect(burn, matches('yanık|burn'));
      expect(
        tozDesc(Roster.sahmeran.toz1!).toLowerCase(),
        matches('zehir|poison'),
      );
    }
  });
}
