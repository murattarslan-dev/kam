import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/profile/player_avatar.dart';
import 'package:kam/app/profile/story_avatars.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam_core/kam_core.dart' show sideStoryDefs;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => GameServer.instance.debugUseLocal());

  List<String> choices() => [
    for (final a in PlayerAvatars.storyChoices()) a.id,
  ];

  test('karakter sahnede göründüğü anda seçilebilir', () {
    expect(choices(), isEmpty);
    StoryAvatar.markSeen('assets/story/portrait_tarkan_1.webp');
    StoryAvatar.markSeen('assets/ui/heroes/hero_bozkurt_1.webp');
    StoryAvatar.markSeen(null);
    expect(choices(), ['tarkan']);
  });

  test('1.3 bölümündeki oyuncu Tarkan, Aybüke ve Kartal Ana’yı seçebilir', () {
    GameServer.instance.data.storyDone = storyChapters.indexWhere(
      (c) => c.id == 'b1_3',
    );
    expect(choices(), [
      'baba',
      'cocuk',
      'emci',
      'tarkan',
      'aybuke',
      'kartalana',
    ]);
  });

  test('hikayede portresi görünen her karakter listede', () {
    // Varsayılan avatar ve ele geçirilmiş haller bilerek yok.
    const left = {'delikanli', 'tarkan_erlik', 'aybuke_albasti'};
    final seen = <String, List<String>>{};
    for (final id in [
      for (final c in storyChapters) c.id,
      for (final d in sideStoryDefs)
        for (var e = 0; e < d.written; e++) d.episodeId(e),
    ]) {
      final s = ChapterScript.parse(
        File('assets/story/$id.yaml').readAsStringSync(),
      );
      for (final l in s.scenes.expand((sc) => sc.lines)) {
        final path = s.cast[l.portraitOf]?.portraitFor(1);
        final m = RegExp(r'story/portrait_(\w+)_1\.webp').firstMatch('$path');
        if (m != null) (seen[m[1]!] ??= []).add(id);
      }
    }
    seen.removeWhere((id, _) => left.contains(id));
    expect({for (final a in storyAvatars) a.id}, seen.keys.toSet());
    for (final a in storyAvatars) {
      final at = seen[a.id]!;
      // Ana hikayede ilk göründüğü bölüm; yan hikaye karakterinde (sıra
      // oyuncuya göre değişir) göründüğü bölümlerden biri.
      if (at.first.startsWith('y_')) {
        expect(at, contains(a.chapter), reason: a.id);
      } else {
        expect(a.chapter, at.first, reason: a.id);
      }
    }
  });

  test('3.6: Tarkan’ın içindekini delikanlıdan önce hiçbir şey söylemez', () {
    final s = ChapterScript.parse(
      File('assets/story/b3_6.yaml').readAsStringSync(),
    );
    final lines = s.scenes.expand((sc) => sc.lines).toList();
    final reveal = lines.indexWhere((l) => l.text?.tr == 'Erlik.');
    expect(lines[reveal].who, 'delikanli');
    for (final l in lines.take(reveal)) {
      final name = s.cast[l.portraitOf]?.name;
      expect(
        '${name?.tr} ${name?.en} ${l.text?.tr} ${l.text?.en}',
        isNot(contains('Erlik')),
      );
    }
    expect(s.cast[lines[reveal + 1].who]!.name.tr, 'Tarkan (Erlik)');
  });

  test('ölçüler ve arka planlar dosyalarla aynı', () async {
    for (final a in storyAvatars) {
      final image = await decodeImageFromList(
        File(a.portrait).readAsBytesSync(),
      );
      expect((image.width, image.height), (a.width, a.height), reason: a.id);
      expect(File(a.backgroundPath).existsSync(), isTrue, reason: a.id);
    }
  });

  test('listeden kalkan Delikanlı varsayılan avatara döner', () {
    expect(PlayerAvatars.path('hikayedelikanli_1'), isNull);
    expect(PlayerAvatars.background('hikayedelikanli_1'), isNull);
  });

  test('değerler sunucudaki profiles.avatar denetimine uyar', () {
    final check = RegExp(r'^[A-Za-z]{2,24}_[1-3]$');
    for (final a in storyAvatars) {
      expect(a.key, matches(check));
      expect(StoryAvatar.parse(a.key), same(a));
    }
    expect(StoryAvatar.parse('bozkurt_2'), isNull);
    expect(StoryAvatar.parse(null), isNull);
  });
}
