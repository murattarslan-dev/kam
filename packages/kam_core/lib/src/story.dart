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

/// Önsöz'ün bölüm sayısı. Bitirmeyen oyuncu sohbette, boylarda ve
/// sıralamada yer almaz (Murat 25 Ara); sunucudaki eşi
/// supabase/functions/game/shared.ts PROLOGUE_CHAPTERS.
const prologueChapters = 4;

/// Yan hikaye: kahraman başına üç bölüm. Bölümleri `y_<kahraman>_<n>`
/// kimliğiyle assets/story'de durur.
class SideStoryDef {
  const SideStoryDef(
    this.id,
    this.anchor,
    this.episodes, {
    this.written = 0,
    this.after,
  });

  /// Kahraman kimliği (yan hikaye o kahramanı verir).
  final String id;

  /// Geçilince yan hikayeyi açan ana bölüm.
  final String anchor;
  final int episodes;

  /// Metni oyunda olan bölüm sayısı. Yazılmamış bölüm oynanamaz ve
  /// bitirilemez, yani kahramanını da kademesini de açmaz.
  final int written;

  /// Ayrıca 1. bölümü bitmiş olması gereken yan hikaye.
  final String? after;

  bool get ready => written > 0;

  int get anchorIndex => storyChapterIds.indexOf(anchor);

  /// [episode]. bölümün (0'dan) dosya kimliği.
  String episodeId(int episode) => 'y_${id}_${episode + 1}';
}

/// Açılma koşulları: Murat onayı 24 Ara ("Yan hikayeler: beş ilk bölüm").
/// Bozkurt'un metni yok; Ergenekon'da göründükten sonra açılır, yani pini
/// Ergenekon'dan çıkınca (3.9) belirir (Murat 25 Ara).
const List<SideStoryDef> sideStoryDefs = [
  SideStoryDef('bozkurt', 'b3_8', 3),
  SideStoryDef('itbarak', 'p4', 3, written: 1),
  SideStoryDef('dagHani', 'b1_2', 3, written: 1),
  SideStoryDef('tulpar', 'b1_4', 3, written: 1),
  SideStoryDef('arcura', 'b1_4', 3, written: 1, after: 'tulpar'),
  SideStoryDef('abra', 'b3_2', 3, written: 1),
  SideStoryDef('kambar', 'b1_4', 3, written: 1),
  SideStoryDef('huma', 'b2_5', 3, written: 1),
  SideStoryDef('semruk', 'b2_1', 3, written: 1, after: 'arcura'),
  SideStoryDef('tepegoz', 'b1_4', 3, written: 1, after: 'dagHani'),
  SideStoryDef('sahmeran', 'b2_7', 3, written: 1),
];

/// Kahramanın oynanabilen yan hikayesi; yoksa null.
SideStoryDef? readySideStoryOf(String heroId) =>
    sideStoryDefs.where((s) => s.id == heroId && s.ready).firstOrNull;

/// Kapalı yaylar (ilk ve son bölüm): delikanlı Tamag'da ya da
/// Ergenekon'dayken yan hikayeye çıkılamaz; pinler yay bitene dek kilitli.
const List<(String, String)> _closedArcs = [
  ('b1_7', 'b1_10'),
  ('b3_7', 'b3_9'),
];

/// Sıradaki ana bölüm ([storyDone]) kapalı bir yayın içinde mi.
bool sideStoriesPaused(int storyDone) => _closedArcs.any(
  (a) =>
      storyDone >= storyChapterIds.indexOf(a.$1) &&
      storyDone <= storyChapterIds.indexOf(a.$2),
);

enum SideStoryState { hidden, open, done }
