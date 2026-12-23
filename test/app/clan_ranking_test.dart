import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/oba/oba_service.dart';
import 'package:kam/app/ranking/power_ranking.dart';

ObaMember _m(String id, int power, int san, {int day = 1}) => ObaMember(
  playerId: id,
  name: id,
  power: power,
  san: san,
  role: ObaRole.uye,
  joinedAt: DateTime(2026, 12, day),
);

void main() {
  test('Boy Şanı yalnız 1000 üstünü toplar, düşük üye boyu çekmez', () {
    final few = ObaState(members: [_m('a', 10, 1016), _m('b', 10, 900)]);
    final idle = ObaState(
      members: [for (var i = 0; i < 30; i++) _m('$i', 10, 1000)],
    );
    expect(few.san, 16);
    expect(few.power, 20);
    expect(idle.san, 0);
  });

  test('boy içi sıralama güce ve Şan\'a göre ayrı dizilir', () {
    final members = [
      _m('zayif', 100, 1200),
      _m('yeni', 500, 1000, day: 9),
      _m('eski', 500, 1000, day: 2),
    ];
    List<String> ids(RankBy by) => [
      for (final e in PowerRanking.rankMembers(
        members,
        myId: 'eski',
        by: by,
      ).top)
        e.id,
    ];
    expect(ids(RankBy.power), ['eski', 'yeni', 'zayif']);
    expect(ids(RankBy.san), ['zayif', 'eski', 'yeni']);
    expect(
      PowerRanking.rankMembers(members, myId: 'eski', by: RankBy.san).me?.rank,
      2,
    );
  });
}
