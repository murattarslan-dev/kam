import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam_core/kam_core.dart';

/// Sunucu hikayenin iskeletini kendi listesinden okur; harita listesiyle
/// aynı kalmalı.
void main() {
  test('sunucunun bölüm listesi haritayla aynı', () {
    expect(storyChapterIds, [for (final c in storyChapters) c.id]);
  });

  test('sunucunun yan hikayeleri haritayla aynı', () {
    expect(
      [for (final s in sideStoryDefs) (s.id, s.episodes, s.written)],
      [for (final s in sideStories) (s.id, s.episodes.length, s.titles.length)],
    );
  });
}
