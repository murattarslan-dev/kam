import 'dart:async';

import '../server/game_server.dart';
import '../story/story_map_data.dart';
import '../story/story_progress.dart';

/// Hikaye portreleri profil resmi olarak (Murat 20 Ara): karakter
/// hikayede göründüğü anda seçilebilir (Murat 23 Ara). Yalnız normal portre (1. ifade)
/// kullanılır, duygu ifadeleri hikaye sahnelerinde kalır (Murat 22 Ara).
/// Delikanlı yok: varsayılan avatar zaten onun yüzü. Tarkan ile Aybüke'nin
/// ele geçirilmiş halleri de aynı karakter olduğu için yok.
/// Arka planlar hikaye sahnelerinden. Değer `hikaye<karakter>_1`:
/// profiles.avatar denetimi son rakamdan önce alt çizgi kabul etmez.
class StoryAvatar {
  const StoryAvatar({
    required this.id,
    required this.chapter,
    required this.background,
    required this.crop,
    required this.width,
    this.height = 900,
    required this.nameTr,
    required this.nameEn,
  });

  /// Karakter (portre dosyası `assets/story/portrait_<id>_1.webp`).
  final String id;

  /// İlk göründüğü bölüm; bitirilmişse portre her durumda açıktır.
  final String chapter;

  /// Arka plan (assets/story/ altında).
  final String background;

  /// Yüzün dairede ortalanacağı kare (merkez x, merkez y, kenar /
  /// genişlik); portreler gözle ölçüldü.
  final (double, double, double) crop;

  /// Portre dosyasının boyu.
  final int width;
  final int height;
  final String nameTr;
  final String nameEn;

  String get key => 'hikaye${id}_1';
  String get portrait => 'assets/story/portrait_${id}_1.webp';
  double get aspect => height / width;
  String get backgroundPath => 'assets/story/$background';
  String name(String lang) => lang == 'en' ? nameEn : nameTr;

  /// Karakterin sahnede göründüğünü sunucuda tutan ayar.
  String get _seenKey => 'story_seen_$id';

  bool get unlocked {
    if (GameServer.instance.setting(_seenKey) == true) return true;
    final i = storyChapters.indexWhere((c) => c.id == chapter);
    return i >= 0 && StoryProgress.instance.done > i;
  }

  /// Sahnede bir portre göründü: karakteriyse avatar olarak açılır.
  static void markSeen(String? portrait) {
    for (final a in storyAvatars) {
      if (a.portrait == portrait && !a.unlocked) {
        unawaited(GameServer.instance.saveSetting(a._seenKey, true));
      }
    }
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
    id: 'tarkan',
    width: 644,
    chapter: 'b1_2',
    background: 'bg_b1_kervan.jpg',
    crop: (0.594, 0.28, 0.53),
    nameTr: 'Tarkan',
    nameEn: 'Tarkan',
  ),
  StoryAvatar(
    id: 'aybuke',
    width: 650,
    chapter: 'b1_2',
    background: 'bg_b1_kervan.jpg',
    crop: (0.55, 0.34, 0.66),
    nameTr: 'Aybüke',
    nameEn: 'Aybüke',
  ),
  StoryAvatar(
    id: 'kartalana',
    width: 529,
    chapter: 'b1_2',
    background: 'bg_b1_kervan.jpg',
    crop: (0.47, 0.32, 0.55),
    nameTr: 'Kartal Ana',
    nameEn: 'Mother Eagle',
  ),
  StoryAvatar(
    id: 'dumrul',
    width: 745,
    chapter: 'b1_7',
    background: 'bg_b1_kopru.jpg',
    crop: (0.495, 0.21, 0.44),
    nameTr: 'Deli Dumrul',
    nameEn: 'Deli Dumrul',
  ),
  StoryAvatar(
    id: 'alpertunga',
    width: 756,
    chapter: 'b1_8',
    background: 'bg_b1_irmak_ates.jpg',
    crop: (0.585, 0.225, 0.5),
    nameTr: 'Alp Er Tunga',
    nameEn: 'Alp Er Tunga',
  ),
  StoryAvatar(
    id: 'erlik',
    width: 990,
    chapter: 'b1_9',
    background: 'bg_b1_tamag_yarik.jpg',
    crop: (0.505, 0.33, 0.5),
    nameTr: 'Erlik',
    nameEn: 'Erlik',
  ),
  StoryAvatar(
    id: 'mergen',
    width: 635,
    chapter: 'b1_9',
    background: 'bg_b1_tamag.jpg',
    crop: (0.44, 0.235, 0.5),
    nameTr: 'Mergen',
    nameEn: 'Mergen',
  ),
  StoryAvatar(
    id: 'aybukebaba',
    width: 565,
    height: 801,
    chapter: 'b2_2',
    background: 'bg_b1_kamp_atesi.jpg',
    crop: (0.595, 0.2, 0.5),
    nameTr: 'Aybüke’nin Babası',
    nameEn: 'Aybüke’s Father',
  ),
  StoryAvatar(
    id: 'obayaslisi',
    width: 573,
    chapter: 'b2_2',
    background: 'bg_b2_perili_oba.jpg',
    crop: (0.555, 0.21, 0.56),
    nameTr: 'Obanın Yaşlısı',
    nameEn: 'The Clan Elder',
  ),
  StoryAvatar(
    id: 'ulgen',
    width: 537,
    chapter: 'b2_10',
    background: 'bg_b2_ulgen_bahce.jpg',
    crop: (0.54, 0.175, 0.54),
    nameTr: 'Ülgen',
    nameEn: 'Ülgen',
  ),
  StoryAvatar(
    id: 'ozan',
    width: 621,
    chapter: 'b3_1',
    background: 'bg_b2_bereketsiz_oba.jpg',
    crop: (0.545, 0.215, 0.55),
    nameTr: 'Ozan',
    nameEn: 'The Bard',
  ),
  StoryAvatar(
    id: 'yagmaci',
    width: 650,
    chapter: 'b3_4',
    background: 'bg_b1_kervan.jpg',
    crop: (0.47, 0.22, 0.56),
    nameTr: 'Yağmacı Başı',
    nameEn: 'The Raider Chief',
  ),
  StoryAvatar(
    id: 'kayra',
    width: 580,
    chapter: 'b3_7',
    background: 'bg_b3_kayra_bahce.jpg',
    crop: (0.57, 0.21, 0.56),
    nameTr: 'Kayra',
    nameEn: 'Kayra',
  ),
];
