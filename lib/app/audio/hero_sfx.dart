import 'sfx.dart';

/// Kahramanların savaş sesleri: saldırı türü ve varsa kendi sesleri.
///
/// Saldırı türleri yaratığın doğasına göre GEÇİCİ seçildi; kahramanlar
/// tasarlandıkça burası güncellenmeli. Listede olmayan kahraman ısırık sesini
/// kullanır.
abstract final class HeroSfx {
  static const _attack = {
    // Yer
    'bozkurt': SfxSound.saldiriIsirik,
    'tepegoz': SfxSound.saldiriSopa,
    'dagHani': SfxSound.saldiriTas,
    'sahmeran': SfxSound.saldiriSihir,
    'arcura': SfxSound.saldiriSopa,
    'bayanay': SfxSound.saldiriIsirik,
    // Gök
    'merkut': SfxSound.saldiriIsirik,
    'tulpar': SfxSound.saldiriSopa,
    'huma': SfxSound.saldiriAtes,
    'abra': SfxSound.saldiriIsirik,
    'talayHan': SfxSound.saldiriSihir,
    'yutpa': SfxSound.saldiriAtes,
    // Yeraltı
    'yelbegen': SfxSound.saldiriAtes,
    'semruk': SfxSound.saldiriAtes,
    'yalcuk': SfxSound.saldiriTas,
    'alKarisi': SfxSound.saldiriSihir,
    'itbarak': SfxSound.saldiriIsirik,
    'kambar': SfxSound.saldiriSopa,
  };

  /// Kahramanın düz saldırı sesi.
  static SfxSound attack(String heroId) =>
      _attack[heroId] ?? SfxSound.saldiriIsirik;

  /// Kahraman sahaya sürülünce çıkardığı ses (yoksa null).
  static SfxSound? deploy(String heroId) => switch (heroId) {
    'bozkurt' => SfxSound.bozkurtHirlama,
    _ => null,
  };

  /// Töz'e özel ek ses (ortak Töz sesinin ardından çalar; yoksa null).
  static SfxSound? toz(String tozId) => switch (tozId) {
    'uluma' => SfxSound.bozkurtUluma,
    _ => null,
  };
}
