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

/// Bir yan bölümün açılma koşulu. Kahramanın önceki bölümü ayrıca aranır.
class SideGate {
  const SideGate(this.anchor, {this.after, this.away = false});

  /// Geçilmiş olması gereken ana bölüm.
  final String anchor;

  /// Ayrıca bitmiş olması gereken başka bir yan hikayenin bölümü
  /// (kahraman, kaçıncı bölüm).
  final (String, int)? after;

  /// Delikanlı bu bölümde yok: ana hikaye onu Kutlu Dağ yoluna
  /// çıkardığında da oynanır ([sideStoriesPaused]).
  final bool away;

  int get anchorIndex => storyChapterIds.indexOf(anchor);
}

/// Yan hikaye: kahraman başına üç bölüm. Bölümleri `y_<kahraman>_<n>`
/// kimliğiyle assets/story'de durur.
class SideStoryDef {
  const SideStoryDef(this.id, this.gates);

  /// Kahraman kimliği (yan hikaye o kahramanı verir).
  final String id;

  /// Yazılmış bölümlerin koşulları, oynanış sırasıyla.
  final List<SideGate> gates;

  int get episodes => 3;

  /// Metni oyunda olan bölüm sayısı. Yazılmamış bölüm oynanamaz ve
  /// bitirilemez, yani kahramanını da kademesini de açmaz.
  int get written => gates.length;

  /// [episode]. bölümün (0'dan) dosya kimliği.
  String episodeId(int episode) => 'y_${id}_${episode + 1}';
}

/// Açılma koşulları: ilk bölümler Murat onayı 24-26 Ara; zincir (bir
/// bölümün sonu sonraki kahramana işaret eder) Murat 26 Ara.
/// Bozkurt'un pini Ergenekon'dan çıkınca (3.9) belirir (Murat 25 Ara).
const List<SideStoryDef> sideStoryDefs = [
  SideStoryDef('bozkurt', [
    SideGate('b3_9'),
    SideGate('b3_9'),
    SideGate('b3_10', after: ('itbarak', 3)),
  ]),
  SideStoryDef('itbarak', [
    SideGate('p4'),
    SideGate('b3_4'),
    SideGate('b3_10', after: ('arcura', 3)),
  ]),
  SideStoryDef('dagHani', [
    SideGate('b1_2'),
    SideGate('b2_7', after: ('sahmeran', 1), away: true),
    SideGate('b3_3', after: ('yalcuk', 2)),
  ]),
  SideStoryDef('tulpar', [
    SideGate('b1_4'),
    SideGate('b2_1', after: ('merkut', 1)),
    SideGate('b3_10', after: ('merkut', 3)),
  ]),
  SideStoryDef('arcura', [
    SideGate('b1_4', after: ('tulpar', 1)),
    SideGate('b2_7', after: ('bayanay', 1)),
    SideGate('b3_9', after: ('bozkurt', 2)),
  ]),
  SideStoryDef('abra', [
    SideGate('b3_2'),
    SideGate('b3_3', after: ('yalcuk', 2)),
    SideGate('b3_9', after: ('semruk', 3)),
  ]),
  SideStoryDef('kambar', [
    SideGate('b1_4'),
    SideGate('b2_3'),
    SideGate('b3_10', after: ('tulpar', 3)),
  ]),
  SideStoryDef('huma', [
    SideGate('b2_5'),
    SideGate('b2_9', after: ('alKarisi', 1)),
    SideGate('b3_3', after: ('tepegoz', 3)),
  ]),
  SideStoryDef('semruk', [
    SideGate('b2_1', after: ('arcura', 1)),
    SideGate('b2_1'),
    SideGate('b3_9', after: ('bayanay', 3)),
  ]),
  SideStoryDef('tepegoz', [
    SideGate('b1_4', after: ('dagHani', 1)),
    SideGate('b2_5', after: ('huma', 1)),
    SideGate('b3_3', after: ('dagHani', 3)),
  ]),
  SideStoryDef('sahmeran', [
    SideGate('b2_7', away: true),
    SideGate('b2_9', after: ('merkut', 2)),
    SideGate('b3_3'),
  ]),
  SideStoryDef('bayanay', [
    SideGate('b2_7', after: ('sahmeran', 1), away: true),
    SideGate('b2_9', after: ('sahmeran', 2), away: true),
    SideGate('b3_3', after: ('sahmeran', 3), away: true),
  ]),
  SideStoryDef('merkut', [
    SideGate('b2_1', after: ('semruk', 1)),
    SideGate('b2_5', after: ('tepegoz', 2)),
    SideGate('b3_3', after: ('huma', 3)),
  ]),
  SideStoryDef('talayHan', [
    SideGate('b2_3', after: ('kambar', 2)),
    SideGate('b3_3', after: ('abra', 2)),
    SideGate('b3_9', after: ('abra', 3)),
  ]),
  SideStoryDef('alKarisi', [
    SideGate('b2_9'),
    SideGate('b3_3', after: ('yutpa', 2)),
    SideGate('b3_9', after: ('yalcuk', 3)),
  ]),
  SideStoryDef('yalcuk', [
    SideGate('b3_3', after: ('huma', 2)),
    SideGate('b3_3', after: ('bayanay', 2)),
    SideGate('b3_9', after: ('yutpa', 3)),
  ]),
  SideStoryDef('yutpa', [
    SideGate('b3_3', after: ('yalcuk', 1)),
    SideGate('b3_3', after: ('talayHan', 2)),
    SideGate('b3_9', after: ('talayHan', 3)),
  ]),
  SideStoryDef('yelbegen', [
    SideGate('b3_9', after: ('alKarisi', 1)),
    SideGate('b3_9', after: ('alKarisi', 2)),
    SideGate('b3_9', after: ('alKarisi', 3)),
  ]),
];

/// Kahramanın oynanabilen yan hikayesi; yoksa null.
SideStoryDef? readySideStoryOf(String heroId) =>
    sideStoryDefs.where((s) => s.id == heroId).firstOrNull;

/// Kapalı yaylar (ilk ve son bölüm): delikanlı Tamag'da ya da
/// Ergenekon'dayken yan hikayeye çıkılamaz; pinler yay bitene dek kilitli.
const List<(String, String)> _closedArcs = [
  ('b1_7', 'b1_10'),
  ('b3_7', 'b3_9'),
];

/// Delikanlı Aybüke'ye yetişmek için Kutlu Dağ'a koşar (2.7'nin sonu):
/// yalnız onun olmadığı bölümler oynanır.
const _hurryArc = ('b2_8', 'b2_9');

/// Sıradaki ana bölüm ([storyDone]) kapalı bir yayın içinde mi. [away]:
/// delikanlının sahnede olmadığı bölüm mü.
bool sideStoriesPaused(int storyDone, {bool away = false}) =>
    [..._closedArcs, if (!away) _hurryArc].any(
      (a) =>
          storyDone >= storyChapterIds.indexOf(a.$1) &&
          storyDone <= storyChapterIds.indexOf(a.$2),
    );

enum SideStoryState { hidden, open, done }
