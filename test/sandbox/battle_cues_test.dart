import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/tx.dart';
import 'package:kam/sandbox/battle_cue_layer.dart';
import 'package:kam/sandbox/battle_cues.dart';
import 'package:kam_engine/kam_engine.dart';

BattleCue _cue(String key, CueLevel level) => BattleCue(
  key: key,
  title: key,
  body: 'açıklama $key',
  icon: Icons.star,
  level: level,
  unitId: 'a0',
);

void main() {
  tearDown(() => setAppLanguage('tr'));

  test('her kuralın iki dilde adı ve cümlesi var', () {
    for (final rule in BattleRule.values) {
      final e = RuleTriggered(
        rule,
        Side.a,
        unitId: 'a0',
        targetId: 'b0',
        value: 0.2,
        count: 10,
      );
      String both() => '${ruleTitle(rule)}: ${ruleText(e, (id) => id)}';
      setAppLanguage('tr');
      final tr = both();
      setAppLanguage('en');
      final en = both();
      expect(tr, isNot(en), reason: rule.name);
      expect(en, isNot(contains('%2')), reason: rule.name);
      expect(tr, isNot(contains('20%')), reason: rule.name);
    }
  });

  testWidgets('tekrarlayan bildirim yalnız ad olur; önemli olan yine yazılır', (
    t,
  ) async {
    final labels = <String>[];
    final q = CueQueue(onLabel: (c) => labels.add(c.key));
    q.offer(_cue('sık', CueLevel.label));
    await t.pump(const Duration(seconds: 6));
    expect(q.current, isNull);
    q.offer(_cue('sık', CueLevel.label));
    expect(q.current, isNull);
    expect(labels, ['sık']);
    q.offer(_cue('önemli', CueLevel.always));
    await t.pump(const Duration(seconds: 6));
    q.offer(_cue('önemli', CueLevel.always));
    expect(q.current?.key, 'önemli');
    q.dispose();
  });

  testWidgets('yığılınca önemsiz atlanır ama görülmüş sayılmaz', (t) async {
    final q = CueQueue(onLabel: (_) {});
    final shown = <String>[];
    q.addListener(() {
      if (q.current case final c?) shown.add(c.key);
    });
    q.offer(_cue('1', CueLevel.once));
    q.offer(_cue('2', CueLevel.once));
    q.offer(_cue('3', CueLevel.once));
    q.offer(_cue('4', CueLevel.always));
    await t.pump(const Duration(seconds: 20));
    expect(shown, ['1', '3', '4']);
    q.offer(_cue('2', CueLevel.once));
    expect(q.current?.key, '2');
    q.dispose();
  });
}
