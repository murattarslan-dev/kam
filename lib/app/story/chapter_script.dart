import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;
import 'package:yaml/yaml.dart';

import '../audio/ambience.dart';
import '../audio/music.dart';
import '../audio/sfx.dart';
import '../heroes/hero_progress.dart';

/// Bölüm metni: `assets/story/<bölüm kimliği>.yaml`.
///
/// Biçim dosyanın başındaki açıklamada. Metinler TR + EN; EN yoksa TR
/// gösterilir (EN, TR kesinleşince eklenecek).
class ChapterScript {
  const ChapterScript({
    required this.id,
    required this.cast,
    required this.scenes,
  });

  final String id;
  final Map<String, CastMember> cast;
  final List<StoryScene> scenes;

  static String assetPath(String chapterId) => 'assets/story/$chapterId.yaml';

  /// Bölümün dosyası yoksa null (henüz yazılmadı).
  static Future<ChapterScript?> load(String chapterId) async {
    final String raw;
    try {
      raw = await rootBundle.loadString(assetPath(chapterId));
    } catch (_) {
      return null;
    }
    return parse(raw);
  }

  static ChapterScript parse(String raw) {
    final doc = loadYaml(raw) as YamlMap;
    final cast = <String, CastMember>{};
    final castMap = doc['cast'] as YamlMap? ?? YamlMap();
    for (final e in castMap.entries) {
      final m = e.value as YamlMap;
      cast[e.key as String] = CastMember(
        id: e.key as String,
        name: Tr.from(m),
        portrait: _path(m['portrait'] as String?),
        hero: m['hero'] as String?,
        faces: (m['faces'] as int?) ?? 1,
        left: m['side'] != 'right',
        isCutout: m['cutout'] == true,
        size: (m['size'] as num?)?.toDouble() ?? 1,
      );
    }
    final scenes = <StoryScene>[];
    for (final s in doc['scenes'] as YamlList) {
      final m = s as YamlMap;
      final lines = <StoryLine>[];
      for (final l in m['lines'] as YamlList) {
        final lm = l as YamlMap;
        final who = lm['who'] as String?;
        final show = lm['show'] as String?;
        for (final id in [who, show]) {
          if (id != null && !cast.containsKey(id)) {
            throw FormatException('Bilinmeyen karakter: $id');
          }
        }
        lines.add(
          StoryLine(
            who: who,
            show: show,
            text: lm.containsKey('tr') ? Tr.from(lm) : null,
            ritual: lm['ritual'] as String?,
            battle: lm['battle'] as String?,
            face: lm['face'] as int?,
            sfx: lm['sfx'] == null
                ? null
                : SfxSound.byFile(lm['sfx'] as String) ??
                      (throw FormatException('Bilinmeyen ses: ${lm['sfx']}')),
            fx: switch (lm['fx']) {
              'shake' => LineFx.shake,
              'flash' => LineFx.flash,
              _ => LineFx.none,
            },
          ),
        );
      }
      final music = m['music'] as String?;
      final track = music == null || music == 'sessiz'
          ? null
          : MusicTrack.byKey(music) ??
                (throw FormatException('Bilinmeyen müzik: $music'));
      final amb = m['ambience'] as String?;
      final ambience = amb == null || amb == 'yok'
          ? null
          : AmbienceTrack.byKey(amb) ??
                (throw FormatException('Bilinmeyen ortam sesi: $amb'));
      scenes.add(
        StoryScene(
          id: m['id'] as String,
          title: m['title'] is YamlMap ? Tr.from(m['title'] as YamlMap) : null,
          backgrounds: switch (m['bg']) {
            final String f => [_path(f)!],
            final YamlList l => [for (final f in l) _path(f as String)!],
            _ => const [],
          },
          tint: _color(m['tint'] as String?),
          setsMusic: m.containsKey('music'),
          music: track,
          setsAmbience: m.containsKey('ambience'),
          ambience: ambience,
          lines: lines,
        ),
      );
    }
    return ChapterScript(id: doc['id'] as String, cast: cast, scenes: scenes);
  }

  static String? _path(String? file) {
    if (file == null) return null;
    final parts = <String>['assets', 'story'];
    for (final p in file.split('/')) {
      if (p == '..') {
        parts.removeLast();
      } else {
        parts.add(p);
      }
    }
    return parts.join('/');
  }

  static Color _color(String? hex) {
    final h = (hex ?? '#2A1E15').replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }
}

/// İki dilli metin.
class Tr {
  const Tr(this.tr, [this.en]);

  factory Tr.from(Map<dynamic, dynamic> m) =>
      Tr('${m['tr'] ?? ''}', m['en'] == null ? null : '${m['en']}');

  final String tr;
  final String? en;

  String of(String languageCode) => languageCode == 'en' ? (en ?? tr) : tr;
}

class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    String? portrait,
    this.hero,
    this.faces = 1,
    this.left = true,
    this.isCutout = false,
    this.size = 1,
  }) : _portrait = portrait;

  final String id;
  final Tr name;

  /// Kesik (saydam zeminli) boy görseli, ör. kahraman görselleri.
  final bool isCutout;

  /// Paket yolu; dosya yoksa yer tutucu çizilir. İçinde `{face}` varsa
  /// yeşil ekrandan kesilmiş ifadeli boy portresidir.
  String? get portrait => hero == null
      ? _portrait
      : 'assets/ui/heroes/hero_${hero}_${HeroProgress.ownedTier(hero!)}.webp';
  final String? _portrait;

  /// Ekipteki kahraman: görseli oyuncunun çıkardığı kademedir (Murat 22 Ara).
  final String? hero;

  /// İfade sayısı (kesik portrelerde).
  final int faces;

  /// Sahnede solda mı (sağda değilse).
  final bool left;

  /// Portrenin ortak boya oranı. Geniş duran ya da küçük çizilmiş kesikler
  /// (saz taşıyan baba, boynuzlu Erlik) yanındakiyle aynı ölçekte dursun.
  final double size;

  bool get cutout =>
      isCutout || hero != null || (_portrait?.contains('{face}') ?? false);

  String? portraitFor(int face) =>
      portrait?.replaceAll('{face}', '${face.clamp(1, faces)}');
}

class StoryScene {
  const StoryScene({
    required this.id,
    required this.lines,
    required this.tint,
    this.title,
    this.backgrounds = const [],
    this.setsMusic = false,
    this.music,
    this.setsAmbience = false,
    this.ambience,
  });

  final String id;
  final Tr? title;

  /// Arka plan görseli ve yedekleri: ilk bulunan gösterilir (YAML'da
  /// `bg:` tek dosya ya da liste; yeni görsel gelene dek eskisi durur).
  final List<String> backgrounds;

  String? get background => backgrounds.isEmpty ? null : backgrounds.first;

  /// Sahne müziği değiştiriyor mu (`music:` yazılı mı). Yazılı değilse
  /// önceki sahnenin müziği sürer.
  final bool setsMusic;

  /// Sahnenin müziği; null ise sessiz (`music: sessiz`).
  final MusicTrack? music;

  /// Sahne ortam sesini değiştiriyor mu (`ambience:` yazılı mı). Yazılı
  /// değilse önceki sahnenin ortam sesi sürer.
  final bool setsAmbience;

  /// Sahnenin ortam sesi; null ise ortam sesi yok (`ambience: yok`).
  final AmbienceTrack? ambience;

  /// Arka plan görseli yoksa yer tutucunun rengi.
  final Color tint;
  final List<StoryLine> lines;
}

enum LineFx { none, shake, flash }

class StoryLine {
  const StoryLine({
    this.who,
    this.show,
    this.text,
    this.ritual,
    this.battle,
    this.face,
    this.sfx,
    this.fx = LineFx.none,
  });

  /// Konuşan (isim plakası + portre); null ise anlatıcı.
  final String? who;

  /// Konuşmadan görünen karakter (anlatıcı satırında portre).
  final String? show;
  final Tr? text;

  /// Oynanır etkileşim (şimdilik yalnız "bag": bağ dersi).
  final String? ritual;

  /// Hikaye savaşı kimliği (story_battles.dart); kazanılınca devam edilir.
  final String? battle;

  /// Karakterin ifadesi (1'den); null ise önceki ifade sürer.
  final int? face;

  /// Satır başlarken bir kez çalan ses efekti.
  final SfxSound? sfx;
  final LineFx fx;

  String? get portraitOf => who ?? show;
}
