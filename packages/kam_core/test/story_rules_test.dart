import 'dart:convert';
import 'dart:io';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Play'deki eski paketler savaşı kendi kurallarıyla kurar; sunucu onlarla
/// adım adım aynı sonucu vermezse hikayede takılırlar. Kayıt, Play 33
/// paketinin (fc9822e) motorundan alındı: her satır [özet, hamle].
void main() {
  ActionOutcome start(Map<String, Object?> args) => handleAction(
    state: const {},
    action: 'battle_start',
    args: {'kind': 'story', ...args},
    now: 0,
    seed: 1,
  );
  BattleRecord record(ActionOutcome o) => BattleRecord.fromJson(
    Map<String, Object?>.from(o.result['record'] as Map),
  );

  test('sürüm bildirmeyen uygulama eski kurallarla oynar', () {
    final path = Platform.environment['STORY_LOG'];
    final log =
        jsonDecode(
              File(path ?? 'test/data/story_rules_v1.json').readAsStringSync(),
            )
            as Map<String, Object?>;
    for (final MapEntry(key: id, value: raw) in log.entries) {
      final def = storyBattleDefs[id]!;
      final b = Battle.start(def.setupWith(const {}, rules: 1));
      for (final (i, row) in (raw as List).indexed) {
        if (i > 0) {
          final action = decodeAction(
            Map<String, Object?>.from((row as List)[1] as Map),
          );
          expect(b.apply(action).accepted, isTrue, reason: '$id $i');
        }
        expect(b.state.hash, (row as List)[0], reason: '$id $i');
      }
    }
  });

  test('sürüm savaş kaydında taşınır', () {
    final old = start({'story': 'p4_agil'});
    expect((old.result['record'] as Map).containsKey('rules'), isFalse);
    expect(record(old).setup().tactics, isFalse);
    expect(record(old).setup().heavySide, isNull);

    final now = record(start({'story': 'p4_agil', 'rules': storyRules}));
    expect(now.rules, storyRules);
    expect(now.setup().tactics, isTrue);
    expect(now.setup().heavySide, Side.b);

    // Uygulama sunucudan yeniyse: sunucunun bildiği en yeni kurallar.
    expect(record(start({'story': 'p4_agil', 'rules': 99})).rules, storyRules);
  });
}
