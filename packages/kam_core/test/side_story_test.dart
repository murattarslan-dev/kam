import 'dart:io';

import 'package:kam_core/kam_core.dart';
import 'package:test/test.dart';

/// Yan hikayelerin açılması, ganimeti ve kapalı yaylar (Murat 24 Ara).
void main() {
  SideStoryDef def(String id) => sideStoryDefs.firstWhere((s) => s.id == id);
  int at(String chapter) => storyChapterIds.indexOf(chapter);
  PlayerData after(String chapter, [Map<String, int> side = const {}]) =>
      PlayerData()
        ..storyDone = at(chapter) + 1
        ..storyLooted = at(chapter) + 1
        ..side.addAll(side);
  Set<String> playable(PlayerData d) => {
    for (final s in sideStoryDefs)
      if (d.sidePlayable(s)) s.id,
  };

  test('her yan hikaye kendi bölümünden sonra açılır', () {
    expect(playable(after('p3')), isEmpty);
    expect(playable(after('p4')), {'itbarak'});
    expect(playable(after('b1_1')), {'itbarak'});
    expect(playable(after('b1_2')), {'itbarak', 'dagHani'});
    expect(playable(after('b1_4')), {'itbarak', 'dagHani', 'tulpar', 'kambar'});
    expect(playable(after('b1_4', {'tulpar': 1})), {
      'itbarak',
      'dagHani',
      'arcura',
      'kambar',
    });
    expect(playable(after('b1_4')), isNot(contains('tepegoz')));
    expect(playable(after('b1_3', {'dagHani': 1})), isNot(contains('tepegoz')));
    expect(playable(after('b1_4', {'dagHani': 1})), contains('tepegoz'));
    expect(playable(after('b2_1')), isNot(contains('semruk')));
    expect(
      playable(after('b1_10', {'tulpar': 1, 'arcura': 1})),
      isNot(contains('semruk')),
    );
    expect(
      playable(after('b2_1', {'tulpar': 1, 'arcura': 1})),
      contains('semruk'),
    );
    expect(playable(after('b2_4')), isNot(contains('huma')));
    expect(playable(after('b2_5')), contains('huma'));
    expect(playable(after('b2_6')), isNot(contains('sahmeran')));
    expect(playable(after('b2_7')), contains('sahmeran'));
    expect(playable(after('b3_1')), isNot(contains('abra')));
    expect(playable(after('b3_2')), contains('abra'));
  });

  test('Tamag ve Ergenekon sürerken hiçbiri oynanmaz, sonra döner', () {
    for (final (before, last) in const [('b1_6', 'b1_10'), ('b3_6', 'b3_9')]) {
      for (var n = at(before) + 1; n <= at(last); n++) {
        final d = PlayerData()..storyDone = n;
        expect(playable(d), isEmpty, reason: storyChapterIds[n]);
        // Kahraman yeniden silüete dönmez.
        expect(d.revealed('itbarak'), isTrue);
        expect(
          () => d.finishSideEpisode('itbarak', 0),
          throwsA(isA<GameRuleError>()),
        );
      }
      expect(playable(after(last)), isNotEmpty);
    }
  });

  test('bölüm 3 parça verir; 10 parçası olanda kahraman açılır', () {
    final d = after('p4')..shards['itbarak'] = 6;
    final r = d.finishSideEpisode('itbarak', 0)!;
    expect(r.loot.shards, {'itbarak': 3});
    expect(r.loot.akce, 0);
    expect(r.opened, isNot(contains('itbarak')));
    expect(d.owns('itbarak'), isFalse);
    expect(d.addShards({'itbarak': 1}), {'itbarak'});

    final e = after('p4')..shards['itbarak'] = 7;
    expect(e.finishSideEpisode('itbarak', 0)!.opened, contains('itbarak'));
    expect(e.shardsOf('itbarak'), 0);
  });

  test('biten bölüm ikinci kez vermez, yazılmamış bölüm bitirilemez', () {
    final d = after('p4')..finishSideEpisode('itbarak', 0);
    expect(d.finishSideEpisode('itbarak', 0), isNull);
    expect(d.shardsOf('itbarak'), 3);
    expect(playable(d), isEmpty);
    for (final e in const [-1, 1, 2]) {
      expect(
        () => d.finishSideEpisode('itbarak', e),
        throwsA(isA<GameRuleError>()),
        reason: '$e',
      );
    }
  });

  test('sunucu yanıtı ganimeti taşır', () {
    ActionOutcome act(Map<String, Object?> state) => handleAction(
      state: state,
      action: 'side_done',
      args: {'side': 'dagHani', 'episode': 0},
      now: 0,
      seed: 1,
    );
    final out = act(after('b1_2').toJson());
    expect(out.error, isNull);
    expect(out.result['first'], isTrue);
    expect(ChapterReward.fromJson(out.result)!.loot.shards, {'dagHani': 3});
    final again = act(out.data.toJson());
    expect(again.result, {'first': false});
  });

  test('savaşında gelişim yalnız bölüm ilk oynanırken kazanılır', () {
    expect(after('b1_2').firstPlay('y_dagHani_1'), isTrue);
    expect(after('b1_1').firstPlay('y_dagHani_1'), isFalse);
    expect(after('b1_2', {'dagHani': 1}).firstPlay('y_dagHani_1'), isFalse);
    expect(after('p4').firstPlay('b1_1'), isTrue);
    expect(after('b1_1').firstPlay('b1_1'), isFalse);
  });

  test('yazılmış bölümlerin dosyası var, fazlası yok', () {
    final files = {
      for (final f in Directory('../../assets/story').listSync())
        if (RegExp(r'/(y_\w+)\.yaml$').firstMatch(f.path) case final m?) m[1]!,
    };
    expect(files, {
      for (final s in sideStoryDefs)
        for (var e = 0; e < s.written; e++) s.episodeId(e),
    });
    expect(def('bozkurt').ready, isFalse);
  });
}
