import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Senaryonun gerektirdiği kahraman kilitli, kalan yerleri oyuncu seçer
/// (Murat 26 Ara).
void main() {
  final all = coreHeroById.keys.toSet();

  StoryTeam team(String battle, Set<String> owned) => StoryTeam(
    storyBattleDefs[battle]!,
    heroes: coreHeroById.keys,
    owns: owned.contains,
  );

  Map<String, Object?> state(Iterable<String> owned) => {
    'manualOpen': true,
    'unlocked': [...owned],
    'xp': {for (final h in owned) h: xpForLevel(20)},
    'story': {'done': storyChapterIds.length, 'loot': storyChapterIds.length},
  };

  ActionOutcome start(Iterable<String> owned, String id, List<String>? picks) =>
      handleAction(
        state: state(owned),
        action: 'battle_start',
        args: {
          'kind': 'story',
          'story': id,
          'rules': storyRules,
          'team': ?picks,
          'manualOpen': true,
        },
        now: 0,
        seed: 1,
      );

  BattleRecord record(ActionOutcome o) => BattleRecord.fromJson(
    Map<String, Object?>.from(o.result['record'] as Map),
  );

  test('kilitli ve kapalı kahramanlar sahneyle çelişmez', () {
    for (final MapEntry(key: id, value: def) in storyBattleDefs.entries) {
      final st = def.scene();
      final cast = {
        for (final u in [...st.a.field, ...st.a.bench]) u.def.id,
      };
      expect(cast, containsAll(def.locked), reason: id);
      expect(def.locked.intersection(def.guests), isEmpty, reason: id);
      expect(def.absent.intersection(cast), isEmpty, reason: id);
      expect(all, containsAll(def.locked), reason: id);
    }
  });

  test('bütün kahramanlarla her savaşta geçerli bir takım kurulur', () {
    for (final id in storyBattleDefs.keys) {
      final t = team(id, all);
      final picks = t.suggest(const []);
      expect(picks.length, t.places, reason: id);
      final spawns = storyBattleDefs[id]!.spawnIds;
      expect(t.choices.toSet().intersection(spawns), isEmpty, reason: id);
      final o = start(all, id, picks);
      expect(o.error, isNull, reason: id);
      final rec = record(o);
      final battle = Battle.start(rec.setup());
      final units = battle.state.sideOf(Side.a).units;
      if (t.places > 0) expect(units.length + spawns.length, 5, reason: id);
      expect(units.map((u) => u.id).toSet().length, units.length, reason: id);
      // Senaryonun kimliğiyle andığı kahraman aynı kimlikte kalır.
      final scene = Battle.start(storyBattleDefs[id]!.setup());
      for (final u in scene.state.sideOf(Side.a).units) {
        if (id != 'y_bayanay' && !u.id.startsWith('a_')) continue;
        if (!t.fixed.contains(u.def.id)) continue;
        expect(
          units.firstWhere((x) => x.def.id == u.def.id).id,
          u.id,
          reason: id,
        );
      }
    }
  });

  test('seçim oynanır, kendi gelişimiyle girer; kilitli hep takımdadır', () {
    final rec = record(start(all, 'b2_huma', ['semruk', 'yutpa']));
    final a = rec.setup().a;
    // Hüma misafir: sahnedeki yerinde ve sahnenin kurulumuyla.
    expect(a.field.map((u) => u.def.id), ['semruk', 'yutpa', 'huma']);
    expect(a.field.last.hpRatio, 0.6);
    expect(a.field.last.baseStats, isNull);
    expect(a.field.first.baseStats!.hp, greaterThan(0));
    expect(rec.team.map((u) => u.def.id), ['semruk', 'yutpa']);

    final yol = record(start(all, 'b2_yol', ['merkut'])).setup().a;
    expect(yol.field.map((u) => u.def.id), ['tulpar', 'merkut']);
  });

  test('kurallara uymayan takım reddedilir', () {
    for (final (id, picks) in [
      ('b2_yol', ['dagHani']), // o sahnede yok
      ('b2_yol', ['tulpar']), // zaten kilitli
      ('b2_yol', ['kambar', 'kambar']),
      ('b1_kambar', ['kambar']), // karşıdaki o
      ('b1_tepegoz', ['kambar']), // savaş içinde kendisi gelir
      ('b2_huma', ['huma']),
      ('b2_kapi', ['merkut', 'huma', 'abra', 'arcura', 'tulpar']),
      ('b1_arcura', <String>[]),
      ('p1_yilki', ['merkut']),
    ]) {
      expect(start(all, id, picks).error, 'bad_team', reason: '$id $picks');
    }
    expect(
      start(['dagHani', 'tulpar'], 'b2_yol', ['merkut']).error,
      'bad_team',
    );
  });

  test('açılmamış ekip kahramanı eksik yeri doldurur', () {
    final t = team('b1_bayanay', {'dagHani', 'tulpar'});
    expect(t.fixed, {'arcura'});
    expect(t.hasChoice, isFalse);
    final rec = record(
      start(['dagHani', 'tulpar'], 'b1_yutpa', ['tulpar', 'dagHani']),
    );
    final a = rec.setup().a;
    expect(a.field.map((u) => u.def.id), ['tulpar', 'dagHani', 'kambar']);
    expect(a.bench.map((u) => u.def.id), ['arcura']);
    // Sahip olunmayan gelişmez.
    expect(rec.team.map((u) => u.def.id), ['tulpar', 'dagHani']);
    // Yeterli kahramanı olan onlarsız da kurabilir.
    expect(team('b1_yutpa', all).fixed, isEmpty);
  });

  test('takım bildirmeyen eski uygulama sahnenin kadrosuyla oynar', () {
    final o = start(all, 'b2_oba', null);
    expect((o.result['record'] as Map).containsKey('lineup'), isFalse);
    final a = record(o).setup().a;
    expect(a.field.map((u) => u.def.id), ['dagHani', 'arcura', 'kambar']);
  });

  test('delikanlının olmadığı savaşta yalnız Dağ iyesi ve Şahmeran var', () {
    final t = team('y_iz', all);
    expect((t.places, t.hasChoice), (0, false));
    expect(start(all, 'y_iz', ['merkut']).error, 'bad_team');
    final a = record(start(all, 'y_iz', const [])).setup().a;
    expect(a.field.map((u) => u.def.id), ['dagHani', 'sahmeran']);
    expect(a.bench, isEmpty);
    expect(a.field.first.hpRatio, 0.4);
  });

  test('önerilen takım: son takım, sahnenin kadrosu, ötekiler', () {
    final t = team('b2_oba', {'dagHani', 'arcura', 'kambar', 'tulpar', 'abra'});
    expect(t.suggest(const []), [
      'dagHani',
      'arcura',
      'kambar',
      'tulpar',
      'abra',
    ]);
    expect(t.suggest(const ['abra', 'merkut', 'tulpar']).take(3), [
      'abra',
      'tulpar',
      'dagHani',
    ]);
  });
}
