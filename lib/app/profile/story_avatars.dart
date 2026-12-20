import '../story/story_map_data.dart';
import '../story/story_progress.dart';

/// Hikaye portreleri profil resmi olarak (Murat 20 Ara): karakterin ilk
/// göründüğü bölüm bitirilince üç ifadesi de seçilebilir. Arka planlar
/// hikaye sahnelerinden. Değer `hikaye_<karakter>_<ifade>`.
class StoryAvatar {
  const StoryAvatar({
    required this.id,
    required this.chapter,
    required this.background,
    required this.crop,
    required this.widths,
    required this.nameTr,
    required this.nameEn,
  });

  /// Karakter (portre dosyası `assets/story/portrait_<id>_<ifade>.png`).
  final String id;

  /// Açan bölüm.
  final String chapter;

  /// Arka plan (assets/story/ altında).
  final String background;

  /// Yüzün dairede ortalanacağı kare (merkez x, merkez y, kenar /
  /// genişlik); portreler gözle ölçüldü.
  final (double, double, double) crop;

  /// İfade portrelerinin genişliği (hepsi 900 yüksek).
  final List<int> widths;
  final String nameTr;
  final String nameEn;

  static const prefix = 'hikaye_';

  String key(int face) => '$prefix${id}_$face';
  String portrait(int face) => 'assets/story/portrait_${id}_$face.png';
  double aspect(int face) => 900 / widths[face - 1];
  String get backgroundPath => 'assets/story/$background';
  String name(String lang) => lang == 'en' ? nameEn : nameTr;

  bool get unlocked {
    final i = storyChapters.indexWhere((c) => c.id == chapter);
    return i >= 0 && StoryProgress.instance.done > i;
  }

  /// Değerden karakter ve ifade; hikaye portresi değilse null.
  static (StoryAvatar, int)? parse(String? key) {
    if (key == null || !key.startsWith(prefix)) return null;
    final rest = key.substring(prefix.length);
    final cut = rest.lastIndexOf('_');
    if (cut < 0) return null;
    final face = int.tryParse(rest.substring(cut + 1));
    if (face == null || face < 1 || face > faces) return null;
    for (final a in storyAvatars) {
      if (a.id == rest.substring(0, cut)) return (a, face);
    }
    return null;
  }

  static const faces = 3;
}

const storyAvatars = [
  StoryAvatar(
    id: 'baba',
    widths: [576, 576, 577],
    chapter: 'p1',
    background: 'bg_p1_cadir.jpg',
    crop: (0.555, 0.15, 0.5),
    nameTr: 'Baba',
    nameEn: 'Father',
  ),
  StoryAvatar(
    id: 'cocuk',
    widths: [520, 519, 519],
    chapter: 'p1',
    background: 'bg_p1_aciklik.jpg',
    crop: (0.5, 0.19, 0.62),
    nameTr: 'Çocuk',
    nameEn: 'The Boy',
  ),
  StoryAvatar(
    id: 'emci',
    widths: [590, 591, 592],
    chapter: 'p3',
    background: 'bg_p3_tutsu.jpg',
    crop: (0.5, 0.25, 0.62),
    nameTr: 'Emçi',
    nameEn: 'The Healer',
  ),
  StoryAvatar(
    id: 'delikanli',
    widths: [712, 740, 713],
    chapter: 'p4',
    background: 'bg_p4_mezar.jpg',
    crop: (0.5, 0.25, 0.6),
    nameTr: 'Delikanlı',
    nameEn: 'The Youth',
  ),
];
