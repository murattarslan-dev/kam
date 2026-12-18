import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;
import 'package:yaml/yaml.dart';

import '../audio/music.dart';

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
        faces: (m['faces'] as int?) ?? 1,
        left: m['side'] != 'right',
        isCutout: m['cutout'] == true,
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
      scenes.add(
        StoryScene(
          id: m['id'] as String,
          title: m['title'] is YamlMap ? Tr.from(m['title'] as YamlMap) : null,
          background: _path(m['bg'] as String?),
          tint: _color(m['tint'] as String?),
          setsMusic: m.containsKey('music'),
          music: track,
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
    this.portrait,
    this.faces = 1,
    this.left = true,
    this.isCutout = false,
  });

  final String id;
  final Tr name;

  /// Kesik (saydam zeminli) boy görseli, ör. kahraman görselleri.
  final bool isCutout;

  /// Paket yolu; dosya yoksa yer tutucu çizilir. İçinde `{face}` varsa
  /// yeşil ekrandan kesilmiş ifadeli boy portresidir.
  final String? portrait;

  /// İfade sayısı (kesik portrelerde).
  final int faces;

  /// Sahnede solda mı (sağda değilse).
  final bool left;

  bool get cutout => isCutout || (portrait?.contains('{face}') ?? false);

  String? portraitFor(int face) =>
      portrait?.replaceAll('{face}', '${face.clamp(1, faces)}');
}

class StoryScene {
  const StoryScene({
    required this.id,
    required this.lines,
    required this.tint,
    this.title,
    this.background,
    this.setsMusic = false,
    this.music,
  });

  final String id;
  final Tr? title;
  final String? background;

  /// Sahne müziği değiştiriyor mu (`music:` yazılı mı). Yazılı değilse
  /// önceki sahnenin müziği sürer.
  final bool setsMusic;

  /// Sahnenin müziği; null ise sessiz (`music: sessiz`).
  final MusicTrack? music;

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
  final LineFx fx;

  String? get portraitOf => who ?? show;
}
