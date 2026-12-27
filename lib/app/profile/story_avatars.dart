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
  StoryAvatar(
    id: 'karakam',
    width: 722,
    chapter: 'b1_3',
    background: 'bg_p4_gece_orman.jpg',
    crop: (0.484, 0.212, 0.47),
    nameTr: 'Kara kam',
    nameEn: 'Black Shaman',
  ),
  StoryAvatar(
    id: 'ekmekkadin',
    width: 669,
    chapter: 'b3_5',
    background: 'bg_b1_kamp_atesi.jpg',
    crop: (0.498, 0.217, 0.58),
    nameTr: 'Ekmek getiren kadın',
    nameEn: 'The Woman with Bread',
  ),
  StoryAvatar(
    id: 'abraoglan',
    width: 547,
    chapter: 'y_abra_1',
    background: 'bg_kuyu.jpg',
    crop: (0.493, 0.285, 0.58),
    nameTr: 'Oğlan',
    nameEn: 'The Boy',
  ),
  StoryAvatar(
    id: 'ebe',
    width: 647,
    chapter: 'y_alKarisi_1',
    background: 'bg_p1_cadir.jpg',
    crop: (0.513, 0.188, 0.54),
    nameTr: 'Ebe',
    nameEn: 'The Midwife',
  ),
  StoryAvatar(
    id: 'gelin',
    width: 761,
    chapter: 'y_alKarisi_1',
    background: 'bg_p1_cadir.jpg',
    crop: (0.499, 0.215, 0.53),
    nameTr: 'Gelin',
    nameEn: 'The Young Mother',
  ),
  StoryAvatar(
    id: 'seyis',
    width: 751,
    chapter: 'y_alKarisi_3',
    background: 'bg_gece_pazar.jpg',
    crop: (0.519, 0.223, 0.48),
    nameTr: 'Seyisbaşı',
    nameEn: 'The Head Groom',
  ),
  StoryAvatar(
    id: 'nobetci',
    width: 693,
    chapter: 'y_alKarisi_3',
    background: 'bg_gece_pazar.jpg',
    crop: (0.480, 0.290, 0.42),
    nameTr: 'Gece nöbetçisi',
    nameEn: 'The Night Guard',
  ),
  StoryAvatar(
    id: 'oduncu',
    width: 670,
    chapter: 'y_arcura_1',
    background: 'bg_egri_orman_gece.jpg',
    crop: (0.541, 0.169, 0.45),
    nameTr: 'Oduncu',
    nameEn: 'The Woodcutter',
  ),
  StoryAvatar(
    id: 'aysulu',
    width: 560,
    chapter: 'y_arcura_1',
    background: 'bg_egri_orman_gece.jpg',
    crop: (0.486, 0.230, 0.66),
    nameTr: 'Aysulu',
    nameEn: 'Aysulu',
  ),
  StoryAvatar(
    id: 'yasliavci',
    width: 590,
    chapter: 'y_bayanay_1',
    background: 'bg_orman_karsiz.jpg',
    crop: (0.523, 0.227, 0.54),
    nameTr: 'Yaşlı avcı',
    nameEn: 'Old Hunter',
  ),
  StoryAvatar(
    id: 'kisaavci',
    width: 711,
    chapter: 'y_bayanay_2',
    background: 'bg_orman_karsiz.jpg',
    crop: (0.487, 0.208, 0.42),
    nameTr: 'Kısa boylu avcı',
    nameEn: 'The Short Hunter',
  ),
  StoryAvatar(
    id: 'uzunavci',
    width: 609,
    chapter: 'y_bayanay_2',
    background: 'bg_orman_karsiz.jpg',
    crop: (0.478, 0.226, 0.45),
    nameTr: 'Uzun boylu avcı',
    nameEn: 'The Tall Hunter',
  ),
  StoryAvatar(
    id: 'torun',
    width: 561,
    chapter: 'y_bayanay_3',
    background: 'bg_p2_orman.jpg',
    crop: (0.489, 0.262, 0.58),
    nameTr: 'Torun',
    nameEn: 'The Grandson',
  ),
  StoryAvatar(
    id: 'goctekikadin',
    width: 665,
    chapter: 'y_bozkurt_3',
    background: 'bg_b1_kervan.jpg',
    crop: (0.495, 0.218, 0.57),
    nameTr: 'Göçteki kadın',
    nameEn: 'The Woman on the Road',
  ),
  StoryAvatar(
    id: 'yaslikadin',
    width: 763,
    chapter: 'y_dagHani_2',
    background: 'bg_karli_dag.jpg',
    crop: (0.513, 0.220, 0.50),
    nameTr: 'Yaşlı kadın',
    nameEn: 'Old Woman',
  ),
  StoryAvatar(
    id: 'daghanikiz',
    width: 630,
    chapter: 'y_dagHani_2',
    background: 'bg_karli_dag.jpg',
    crop: (0.489, 0.265, 0.58),
    nameTr: 'Küçük kız',
    nameEn: 'Little Girl',
  ),
  StoryAvatar(
    id: 'humacoban',
    width: 557,
    chapter: 'y_huma_1',
    background: 'bg_b2_kayali_bozkir.jpg',
    crop: (0.535, 0.210, 0.54),
    nameTr: 'Çoban',
    nameEn: 'The Shepherd',
  ),
  StoryAvatar(
    id: 'gencana',
    width: 629,
    chapter: 'y_huma_1',
    background: 'bg_p1_cadir.jpg',
    crop: (0.493, 0.202, 0.57),
    nameTr: 'Genç ana',
    nameEn: 'The Young Mother',
  ),
  StoryAvatar(
    id: 'humabey',
    width: 748,
    chapter: 'y_huma_1',
    background: 'bg_b2_bereketsiz_oba.jpg',
    crop: (0.476, 0.296, 0.42),
    nameTr: 'Bey',
    nameEn: 'The Bey',
  ),
  StoryAvatar(
    id: 'okcu',
    width: 724,
    chapter: 'y_huma_2',
    background: 'bg_b1_kamp_atesi.jpg',
    crop: (0.523, 0.198, 0.48),
    nameTr: 'Okçu',
    nameEn: 'The Archer',
  ),
  StoryAvatar(
    id: 'buyukkardes',
    width: 705,
    chapter: 'y_huma_3',
    background: 'bg_b2_bereketsiz_oba.jpg',
    crop: (0.464, 0.296, 0.41),
    nameTr: 'Büyük kardeş',
    nameEn: 'The Elder Brother',
  ),
  StoryAvatar(
    id: 'kuyucu',
    width: 597,
    chapter: 'y_huma_3',
    background: 'bg_b2_bereketsiz_oba.jpg',
    crop: (0.507, 0.212, 0.57),
    nameTr: 'Kuyucu kadın',
    nameEn: 'The Well-Digger',
  ),
  StoryAvatar(
    id: 'kucukkardes',
    width: 712,
    chapter: 'y_huma_3',
    background: 'bg_b2_bereketsiz_oba.jpg',
    crop: (0.465, 0.250, 0.40),
    nameTr: 'Küçük kardeş',
    nameEn: 'The Younger Brother',
  ),
  StoryAvatar(
    id: 'demirci',
    width: 750,
    chapter: 'y_kambar_1',
    background: 'bg_p4_oba.jpg',
    crop: (0.514, 0.175, 0.44),
    nameTr: 'Demirci',
    nameEn: 'The Blacksmith',
  ),
  StoryAvatar(
    id: 'selcen',
    width: 716,
    chapter: 'y_merkut_1',
    background: 'bg_b3_tepe.jpg',
    crop: (0.485, 0.200, 0.47),
    nameTr: 'Selcen',
    nameEn: 'Selcen',
  ),
  StoryAvatar(
    id: 'sakine',
    width: 666,
    chapter: 'y_merkut_2',
    background: 'bg_p1_cadir.jpg',
    crop: (0.502, 0.215, 0.57),
    nameTr: 'Sakine',
    nameEn: 'Sakine',
  ),
  StoryAvatar(
    id: 'bosadam',
    width: 724,
    chapter: 'y_merkut_2',
    background: 'bg_p1_cadir.jpg',
    crop: (0.507, 0.184, 0.49),
    nameTr: 'Boş bakan adam',
    nameEn: 'The Empty-Eyed Man',
  ),
  StoryAvatar(
    id: 'atli',
    width: 691,
    chapter: 'y_sahmeran_1',
    background: 'bg_b2_kayali_bozkir.jpg',
    crop: (0.501, 0.244, 0.43),
    nameTr: 'Atlı',
    nameEn: 'Rider',
  ),
  StoryAvatar(
    id: 'camasb',
    width: 602,
    chapter: 'y_sahmeran_2',
    background: 'bg_kuyu.jpg',
    crop: (0.500, 0.202, 0.58),
    nameTr: 'Camasb',
    nameEn: 'Jamasb',
  ),
  StoryAvatar(
    id: 'vezir',
    width: 673,
    chapter: 'y_sahmeran_2',
    background: 'bg_kuyu.jpg',
    crop: (0.495, 0.246, 0.46),
    nameTr: 'Vezir',
    nameEn: 'The Vizier',
  ),
  StoryAvatar(
    id: 'pehlivan',
    width: 640,
    chapter: 'y_sahmeran_3',
    background: 'bg_b2_kayali_bozkir.jpg',
    crop: (0.500, 0.242, 0.59),
    nameTr: 'Beyin pehlivanı',
    nameEn: 'The Bey’s Champion',
  ),
  StoryAvatar(
    id: 'cirak',
    width: 607,
    chapter: 'y_semruk_3',
    background: 'bg_b1_tamag_yarik.jpg',
    crop: (0.483, 0.213, 0.61),
    nameTr: 'Çırak',
    nameEn: 'The Apprentice',
  ),
  StoryAvatar(
    id: 'balikci',
    width: 686,
    chapter: 'y_talayHan_1',
    background: 'bg_gol_firtina.jpg',
    crop: (0.512, 0.176, 0.51),
    nameTr: 'Balıkçı',
    nameEn: 'Fisherman',
  ),
  StoryAvatar(
    id: 'balikcikiz',
    width: 651,
    chapter: 'y_talayHan_1',
    background: 'bg_gol_firtina.jpg',
    crop: (0.483, 0.215, 0.63),
    nameTr: 'Kız',
    nameEn: 'The Girl',
  ),
  StoryAvatar(
    id: 'reis',
    width: 646,
    chapter: 'y_talayHan_2',
    background: 'bg_b2_kurak_bozkir.jpg',
    crop: (0.514, 0.178, 0.53),
    nameTr: 'Reis',
    nameEn: 'The Skipper',
  ),
  StoryAvatar(
    id: 'talaybey',
    width: 768,
    chapter: 'y_talayHan_3',
    background: 'bg_gol_gunduz.jpg',
    crop: (0.514, 0.257, 0.50),
    nameTr: 'Bey',
    nameEn: 'The Bey',
  ),
  StoryAvatar(
    id: 'kirbacci',
    width: 759,
    chapter: 'y_talayHan_3',
    background: 'bg_gol_firtina.jpg',
    crop: (0.507, 0.181, 0.49),
    nameTr: 'Kırbaççı',
    nameEn: 'The Flogger',
  ),
  StoryAvatar(
    id: 'beyoglu',
    width: 748,
    chapter: 'y_talayHan_3',
    background: 'bg_gol_gunduz.jpg',
    crop: (0.490, 0.218, 0.53),
    nameTr: 'Beyin oğlu',
    nameEn: 'The Bey’s Son',
  ),
  StoryAvatar(
    id: 'tepegozoglan',
    width: 661,
    chapter: 'y_tepegoz_1',
    background: 'bg_b1_magara.jpg',
    crop: (0.476, 0.292, 0.50),
    nameTr: 'Oğlan',
    nameEn: 'The Boy',
  ),
  StoryAvatar(
    id: 'koyuncu',
    width: 629,
    chapter: 'y_tepegoz_2',
    background: 'bg_b1_magara.jpg',
    crop: (0.468, 0.217, 0.55),
    nameTr: 'Koyuncu',
    nameEn: 'Shepherd',
  ),
  StoryAvatar(
    id: 'kuguperi',
    width: 754,
    chapter: 'y_tepegoz_3',
    background: 'bg_b1_magara.jpg',
    crop: (0.501, 0.170, 0.41),
    nameTr: 'Kuğu kadın',
    nameEn: 'The Swan Woman',
  ),
  StoryAvatar(
    id: 'avcibasi',
    width: 809,
    chapter: 'y_tepegoz_3',
    background: 'bg_b1_magara.jpg',
    crop: (0.484, 0.187, 0.43),
    nameTr: 'Avcıların başı',
    nameEn: 'The Head Hunter',
  ),
  StoryAvatar(
    id: 'ulakkiz',
    width: 643,
    chapter: 'y_tulpar_3',
    background: 'bg_b2_yanan_oba.jpg',
    crop: (0.504, 0.277, 0.55),
    nameTr: 'Ulak kız',
    nameEn: 'The Messenger Girl',
  ),
  StoryAvatar(
    id: 'gebe',
    width: 581,
    chapter: 'y_yalcuk_1',
    background: 'bg_b1_kamp_atesi.jpg',
    crop: (0.512, 0.182, 0.53),
    nameTr: 'Gebe kadın',
    nameEn: 'The Expectant Mother',
  ),
  StoryAvatar(
    id: 'yaliana',
    width: 634,
    chapter: 'y_yalcuk_2',
    background: 'bg_b3_kaya_tepe.jpg',
    crop: (0.497, 0.216, 0.63),
    nameTr: 'Yaşlı ana',
    nameEn: 'The Old Mother',
  ),
  StoryAvatar(
    id: 'yaralikiz',
    width: 760,
    chapter: 'y_yalcuk_3',
    background: 'bg_p1_cadir.jpg',
    crop: (0.476, 0.228, 0.53),
    nameTr: 'Yaralı kız',
    nameEn: 'The Wounded Girl',
  ),
  StoryAvatar(
    id: 'yelbegenkiz',
    width: 543,
    chapter: 'y_yelbegen_1',
    background: 'bg_b3_eriyen_yol.jpg',
    crop: (0.505, 0.225, 0.74),
    nameTr: 'Küçük kız',
    nameEn: 'Little Girl',
  ),
  StoryAvatar(
    id: 'damat',
    width: 623,
    chapter: 'y_yelbegen_3',
    background: 'bg_b3_irmak.jpg',
    crop: (0.455, 0.226, 0.43),
    nameTr: 'Damat',
    nameEn: 'The Bridegroom',
  ),
  StoryAvatar(
    id: 'okcubasi',
    width: 691,
    chapter: 'y_yutpa_3',
    background: 'bg_b2_kurak_bozkir.jpg',
    crop: (0.476, 0.224, 0.48),
    nameTr: 'Okçubaşı',
    nameEn: 'The Archer Captain',
  ),
];
