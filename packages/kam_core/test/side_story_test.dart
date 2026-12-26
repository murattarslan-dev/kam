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
    expect(playable(after('b2_8')), isNot(contains('alKarisi')));
    expect(playable(after('b2_9')), contains('alKarisi'));
    expect(playable(after('b3_8')), isNot(contains('bozkurt')));
    expect(playable(after('b3_9')), contains('bozkurt'));
  });

  test('zincir: her bölüm kendi önceki bölümünü ve öteki kahramanı ister', () {
    int next(PlayerData d, String id) =>
        d.sidePlayable(def(id)) ? d.sideDone(id) + 1 : 0;
    for (final (id, episode, chapter, need) in const [
      ('bayanay', 1, 'b2_7', {'sahmeran': 1}),
      ('dagHani', 2, 'b2_7', {'sahmeran': 1, 'dagHani': 1}),
      ('arcura', 2, 'b2_9', {'bayanay': 1, 'arcura': 1}),
      ('merkut', 1, 'b2_1', {'semruk': 1}),
      ('semruk', 2, 'b2_1', {'semruk': 1}),
      ('tulpar', 2, 'b2_1', {'merkut': 1, 'tulpar': 1}),
      ('kambar', 2, 'b2_3', {'kambar': 1}),
      ('talayHan', 1, 'b2_3', {'kambar': 2}),
      ('huma', 2, 'b2_9', {'alKarisi': 1, 'huma': 1}),
      ('tepegoz', 2, 'b2_5', {'huma': 1, 'tepegoz': 1}),
      ('itbarak', 2, 'b3_4', {'itbarak': 1}),
      ('yalcuk', 1, 'b3_3', {'huma': 2}),
      ('yutpa', 1, 'b3_3', {'yalcuk': 1}),
      ('yelbegen', 1, 'b3_9', {'alKarisi': 1}),
      ('merkut', 2, 'b2_5', {'tepegoz': 2, 'merkut': 1}),
      ('sahmeran', 2, 'b2_9', {'merkut': 2, 'sahmeran': 1}),
      ('bayanay', 2, 'b2_9', {'sahmeran': 2, 'bayanay': 1}),
      ('yalcuk', 2, 'b3_3', {'bayanay': 2, 'yalcuk': 1}),
      ('abra', 2, 'b3_3', {'yalcuk': 2, 'abra': 1}),
      ('talayHan', 2, 'b3_3', {'abra': 2, 'talayHan': 1}),
      ('yutpa', 2, 'b3_3', {'talayHan': 2, 'yutpa': 1}),
      ('alKarisi', 2, 'b3_3', {'yutpa': 2, 'alKarisi': 1}),
      ('yelbegen', 2, 'b3_9', {'alKarisi': 2, 'yelbegen': 1}),
      ('bozkurt', 2, 'b3_9', {'bozkurt': 1}),
      ('dagHani', 3, 'b3_3', {'yalcuk': 2, 'dagHani': 2}),
      ('tepegoz', 3, 'b3_3', {'dagHani': 3, 'tepegoz': 2}),
      ('huma', 3, 'b3_3', {'tepegoz': 3, 'huma': 2}),
      ('merkut', 3, 'b3_3', {'huma': 3, 'merkut': 2}),
      ('tulpar', 3, 'b3_10', {'merkut': 3, 'tulpar': 2}),
      ('sahmeran', 3, 'b3_3', {'sahmeran': 2}),
      ('bayanay', 3, 'b3_3', {'sahmeran': 3, 'bayanay': 2}),
      ('semruk', 3, 'b3_9', {'bayanay': 3, 'semruk': 2}),
      ('abra', 3, 'b3_9', {'semruk': 3, 'abra': 2}),
      ('talayHan', 3, 'b3_9', {'abra': 3, 'talayHan': 2}),
      ('yutpa', 3, 'b3_9', {'talayHan': 3, 'yutpa': 2}),
      ('yalcuk', 3, 'b3_9', {'yutpa': 3, 'yalcuk': 2}),
      ('alKarisi', 3, 'b3_9', {'yalcuk': 3, 'alKarisi': 2}),
      ('yelbegen', 3, 'b3_9', {'alKarisi': 3, 'yelbegen': 2}),
      ('kambar', 3, 'b3_10', {'tulpar': 3, 'kambar': 2}),
      ('arcura', 3, 'b3_9', {'bozkurt': 2, 'arcura': 2}),
      ('itbarak', 3, 'b3_10', {'arcura': 3, 'itbarak': 2}),
      ('bozkurt', 3, 'b3_10', {'itbarak': 3, 'bozkurt': 2}),
    ]) {
      expect(next(after(chapter, need), id), episode, reason: '$id $episode');
      for (final o in need.keys) {
        final less = {...need, o: need[o]! - 1};
        expect(
          next(after(chapter, less), id),
          isNot(episode),
          reason: '$id $episode, $o eksik',
        );
      }
    }
    expect(next(after('b2_2', {'kambar': 1}), 'kambar'), 0);
    // Birinci bölümü biten kahraman, ikincisi açılana dek silüete dönmez.
    final d = after('b2_1', {'semruk': 1, 'merkut': 1});
    expect(d.sidePlayable(def('merkut')), isFalse);
    expect(d.revealed('merkut'), isTrue);
  });

  test("Kutlu Dağ yolunda yalnız delikanlının olmadığı bölümler oynanır", () {
    const side = {'sahmeran': 1, 'arcura': 1, 'dagHani': 1, 'tulpar': 1};
    for (final chapter in ['b2_7', 'b2_8']) {
      final d = after(chapter, side);
      expect(playable(d), {'bayanay', 'dagHani'}, reason: chapter);
      expect(d.sideLocked(def('kambar')), isTrue);
      expect(d.sideLocked(def('bayanay')), isFalse);
      final e = after(chapter, {...side, 'bayanay': 1});
      expect(e.sideLocked(def('arcura')), isTrue, reason: chapter);
    }
    expect(playable(after('b2_7')), {'sahmeran'});
    expect(
      playable(after('b2_9', {...side, 'bayanay': 1})),
      containsAll(['arcura', 'dagHani', 'kambar']),
    );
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
  });
}
