import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/profile/player_avatar.dart';
import 'package:kam/app/profile/story_avatars.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/story/chapter_script.dart';
import 'package:kam/app/story/story_map_data.dart';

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
    final first = <String, String>{};
    for (final c in storyChapters) {
      final s = ChapterScript.parse(
        File('assets/story/${c.id}.yaml').readAsStringSync(),
      );
      for (final l in s.scenes.expand((sc) => sc.lines)) {
        final path = s.cast[l.portraitOf]?.portraitFor(1);
        final m = RegExp(r'story/portrait_(\w+)_1\.webp').firstMatch('$path');
        if (m != null) first.putIfAbsent(m[1]!, () => c.id);
      }
    }
    expect(
      {for (final a in storyAvatars) a.id: a.chapter},
      {
        for (final e in first.entries)
          if (!left.contains(e.key)) e.key: e.value,
      },
    );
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
