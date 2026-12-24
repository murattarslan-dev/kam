/// Hikayenin sunucunun bilmesi gereken iskeleti: ana bölümlerin sırası ve
/// yan hikayeler (çıpa bölümü, bölüm sayısı). Haritadaki konumlar ve
/// metinler istemcide (lib/app/story/story_map_data.dart); iki liste
/// test/app/core_story_test.dart ile eşit tutulur.
library;

const List<String> storyChapterIds = [
  'p1', 'p2', 'p3', 'p4', //
  'b1_1', 'b1_2', 'b1_3', 'b1_4', 'b1_5', 'b1_6', 'b1_7', 'b1_8', 'b1_9',
  'b1_10',
  'b2_1', 'b2_2', 'b2_3', 'b2_4', 'b2_5', 'b2_6', 'b2_7', 'b2_8', 'b2_9',
  'b2_10',
  'b3_1', 'b3_2', 'b3_3', 'b3_4', 'b3_5', 'b3_6', 'b3_7', 'b3_8', 'b3_9',
  'b3_10',
];

class SideStoryDef {
  const SideStoryDef(this.id, this.anchor, this.episodes, {this.ready = true});

  /// Kahraman kimliği (yan hikaye o kahramanı verir).
  final String id;
  final String anchor;
  final int episodes;

  /// Oyunda oynanabiliyor mu. Metni hazır olmayan yan hikaye bitirilemez,
  /// yani kahramanını da kademesini de açmaz.
  final bool ready;

  int get anchorIndex => storyChapterIds.indexOf(anchor);
}

const List<SideStoryDef> sideStoryDefs = [
  SideStoryDef('bozkurt', 'b1_8', 3, ready: false),
];

/// Kahramanın oynanabilen yan hikayesi; yoksa null.
SideStoryDef? readySideStoryOf(String heroId) =>
    sideStoryDefs.where((s) => s.id == heroId && s.ready).firstOrNull;

enum SideStoryState { hidden, open, done }
