import '../story/story_map_data.dart';
import '../story/story_progress.dart';

/// Hikaye portreleri profil resmi olarak (Murat 20 Ara): karakterin ilk
/// göründüğü bölüm bitirilince seçilebilir. Yalnız normal portre (1. ifade)
/// kullanılır, duygu ifadeleri hikaye sahnelerinde kalır (Murat 22 Ara).
/// Arka planlar hikaye sahnelerinden. Değer `hikaye<karakter>_1`:
/// profiles.avatar denetimi son rakamdan önce alt çizgi kabul etmez.
class StoryAvatar {
  const StoryAvatar({
    required this.id,
    required this.chapter,
    required this.background,
    required this.crop,
    required this.width,
    required this.nameTr,
    required this.nameEn,
  });

  /// Karakter (portre dosyası `assets/story/portrait_<id>_1.png`).
  final String id;

  /// Açan bölüm.
  final String chapter;

  /// Arka plan (assets/story/ altında).
  final String background;

  /// Yüzün dairede ortalanacağı kare (merkez x, merkez y, kenar /
  /// genişlik); portreler gözle ölçüldü.
  final (double, double, double) crop;

  /// Portrenin genişliği (hepsi 900 yüksek).
  final int width;
  final String nameTr;
  final String nameEn;

  String get key => 'hikaye${id}_1';
  String get portrait => 'assets/story/portrait_${id}_1.png';
  double get aspect => 900 / width;
  String get backgroundPath => 'assets/story/$background';
  String name(String lang) => lang == 'en' ? nameEn : nameTr;

  bool get unlocked {
    final i = storyChapters.indexWhere((c) => c.id == chapter);
    return i >= 0 && StoryProgress.instance.done > i;
  }

  /// Değerin karakteri; hikaye portresi değilse null.
  static StoryAvatar? parse(String? key) {
    for (final a in storyAvatars) {
      if (a.key == key) return a;
    }
    return null;
  }
}

const storyAvatars = [
  StoryAvatar(
    id: 'baba',
    width: 576,
    chapter: 'p1',
    background: 'bg_p1_cadir.jpg',
    crop: (0.555, 0.15, 0.5),
    nameTr: 'Baba',
    nameEn: 'Father',
  ),
  StoryAvatar(
    id: 'cocuk',
    width: 520,
    chapter: 'p1',
    background: 'bg_p1_aciklik.jpg',
    crop: (0.5, 0.19, 0.62),
    nameTr: 'Çocuk',
    nameEn: 'The Boy',
  ),
  StoryAvatar(
    id: 'emci',
    width: 590,
    chapter: 'p3',
    background: 'bg_p3_tutsu.jpg',
    crop: (0.5, 0.25, 0.62),
    nameTr: 'Emçi',
    nameEn: 'The Healer',
  ),
  StoryAvatar(
    id: 'delikanli',
    width: 712,
    chapter: 'p4',
    background: 'bg_p4_mezar.jpg',
    crop: (0.5, 0.25, 0.6),
    nameTr: 'Delikanlı',
    nameEn: 'The Youth',
  ),
];
