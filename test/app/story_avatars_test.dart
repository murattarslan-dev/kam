import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/profile/player_avatar.dart';
import 'package:kam/app/profile/story_avatars.dart';
import 'package:kam/app/server/game_server.dart';

void main() {
  test('her karakter seçimde yalnız normal portresiyle bir kez görünür', () {
    final data = GameServer.instance.data;
    final before = data.storyDone;
    addTearDown(() => data.storyDone = before);
    data.storyDone = 4;
    expect(PlayerAvatars.storyChoices().map((a) => PlayerAvatars.path(a.key)), [
      'assets/story/portrait_baba_1.png',
      'assets/story/portrait_cocuk_1.png',
      'assets/story/portrait_emci_1.png',
    ]);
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
