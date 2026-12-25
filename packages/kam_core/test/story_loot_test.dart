import 'dart:io';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Karşılaşılan her kahraman parça verir (Murat 25 Ara).
void main() {
  test('her bölümde karşılaşılan her kahraman ya katılır ya 1 parça verir', () {
    final portrait = RegExp(r'portrait: \.\./ui/heroes/hero_([A-Za-z]+)_\d');
    for (final id in storyChapterIds) {
      final met = <String>{};
      final yaml = File('../../assets/story/$id.yaml').readAsStringSync();
      for (final m in portrait.allMatches(yaml)) {
        met.add(m[1]!);
      }
      for (final e in storyBattleDefs.entries) {
        if (storyBattleChapter[e.key] != id) continue;
        final st = e.value.setup();
        met.addAll(e.value.guests);
        for (final u in [...st.b.field, ...st.b.bench]) {
          met.add(u.def.id);
        }
        for (final o in st.scenario.expand((s) => s.then)) {
          if (o is SpawnUnit && o.side == Side.b) met.add(o.unit.def.id);
        }
      }
      // Erlik Han boss'tur, kahraman değil.
      met.removeWhere((h) => !coreHeroById.containsKey(h));
      expect(chapterLoot[id]!.shards.keys, containsAll(met), reason: id);
    }
    expect(chapterLoot['b1_3']!.shards, {'kambar': 1});
    expect(chapterLoot['b1_4']!.shards['kambar'], 10);
  });

  test('eski tabloyla ödül almış oyuncu farkı bir kez alır', () {
    // 1.3 ve Itbarak yan hikayesinin 1. bölümü bitmiş.
    final done = storyChapterIds.indexOf('b1_3') + 1;
    final d = PlayerData.fromJson({
      'akce': 100,
      'unlocked': ['dagHani', 'tulpar', 'arcura'],
      'shards': {'itbarak': 4},
      'story': {
        'done': done,
        'loot': done,
        'side': {'itbarak': 1},
      },
    })..normalize();
    expect(d.shardsOf('kambar'), 1);
    expect(d.shardsOf('dagHani'), 2);
    expect(d.shardsOf('itbarak'), 5);
    expect(d.akce, 100);

    final again = PlayerData.fromJson(d.toJson())..normalize();
    expect(again.shards, d.shards);
  });

  test('ödülü hiç yazılmamış eski bölümler yeni tabloyu iki kez almaz', () {
    final d = PlayerData.fromJson({
      'story': {'done': 1},
    })..normalize();
    expect(d.shardsOf('dagHani'), 1);
    expect(d.shardsOf('itbarak'), 1);
  });
}
