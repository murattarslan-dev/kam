import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Arayüz görsellerinin yuvaları.
///
/// Şimdilik geçici görseller (/mnt/project-files/ui/v3/gecici/png/); son
/// makyajda AYNI dosya adlarıyla değiştirilir, kod değişmez. Dosyası olmayan
/// yuvada kodla çizilen yer tutucu görünür. Numaralar
/// /mnt/project-files/ui/v3/acilis-anasayfa-profil-promptlari.md dosyasındaki
/// prompt numaralarıdır. Görsellere yazı gömülmez (TR + EN), tek istisna
/// "KAM" logotipi.
///
/// [slice]: 9-slice görsellerde ortadaki uzayan bölge (görsel pikseli),
/// geçici görsellerin README'sindeki paylara göre.
enum UiAsset {
  // 1. Açılış
  logoEmblem('logo_emblem.png'), // 1.1
  logotype('logo_kam.png'), // 1.2 (henüz yok, kodla yazılıyor)
  splashBackground('bg_splash.png'), // 1.3
  loadBar(
    'bar_housing.png',
    slice: Rect.fromLTRB(36, 20, 732, 52),
    scale: 4,
  ), // 1.4
  dialogPanel(
    'panel.png',
    slice: Rect.fromLTRB(72, 72, 696, 440),
    scale: 3,
  ), // 1.5
  textField(
    'input_field.png',
    slice: Rect.fromLTRB(48, 30, 720, 82),
    scale: 2.5,
  ), // 1.6

  // 2. Ana sayfa
  homeBackgroundS1('bg_home_s1.png'), // 2.1
  homeCharacter('home_character.png'), // 2.2 (henüz yok)
  topBar('topbar.png'), // 2.3
  bottomBar('bottombar.png'), // alt menü zemini
  avatarFrame('avatar_frame.png'), // 2.4
  powerBadge('badge_plate.png'), // 2.5
  iconCrystal('icon_crystal.png'), // 2.6
  crystalCounter('counter_plate_plus.png'), // 2.6
  iconStory('icon_story.png'), // 2.7
  iconHeroes('icon_heroes.png'), // 2.7
  iconBattle('icon_battle.png'), // 2.7
  iconMiracles('icon_miracles.png'), // 2.7
  tab('tab_inactive.png'), // 2.8
  tabActive('tab_active.png'), // 2.8
  buttonPrimary(
    'button_primary_normal.png',
    slice: Rect.fromLTRB(64, 40, 704, 120),
    scale: 2.85,
  ), // 2.9
  buttonPrimaryPressed(
    'button_primary_pressed.png',
    slice: Rect.fromLTRB(64, 40, 704, 120),
    scale: 2.85,
  ), // 2.9
  buttonPrimaryDisabled(
    'button_primary_disabled.png',
    slice: Rect.fromLTRB(64, 40, 704, 120),
    scale: 2.85,
  ), // 2.9
  buttonSecondary(
    'button_secondary_normal.png',
    slice: Rect.fromLTRB(64, 40, 704, 120),
    scale: 2.85,
  ),
  buttonIcon('icon_button_normal.png'), // 2.10
  buttonIconPressed('icon_button_pressed.png'), // 2.10
  iconSettings('icon_settings.png'), // 2.10
  iconBack('icon_back.png'), // 2.10
  iconClose('icon_close.png'), // 2.10
  iconEdit('icon_edit.png'), // 2.10

  // 3. Profil
  profileBackground('bg_profile.png'), // 3.1
  avatarFrameLarge('avatar_frame_large.png'), // 3.2
  avatarDefault('avatar_default.png'), // 3.3 (henüz yok)
  statRow(
    'stat_row.png',
    slice: Rect.fromLTRB(120, 30, 744, 82),
    scale: 2.15,
  ), // 3.4
  iconPower('icon_power.png'), // 3.5
  iconHeroCount('icon_paw.png'), // 3.5
  iconStoryProgress('icon_story_progress.png'), // 3.5
  iconPvp('icon_pvp.png'), // 3.5
  iconLink('icon_link.png'), // 3.5
  iconLanguage('icon_language.png'), // 3.6
  kilimBand('kilim_strip.png'), // 3.8
  divider('divider.png');

  const UiAsset(this.file, {this.slice, this.scale = 1});

  final String file;
  final Rect? slice;

  /// Görsel pikseli / ekran noktası. 9-slice kenarları bu oranla küçülür
  /// (ör. 160 px yüksek buton 56 noktada: ~2,85).
  final double scale;

  ImageProvider get image => ExactAssetImage(path, scale: scale);

  String get path => 'assets/ui/$file';
}

/// Pakette hangi yuvaların dosyası var, açılışta bir kez okunur.
class UiAssets {
  UiAssets._(this._present);

  final Set<String> _present;

  static UiAssets _instance = UiAssets._(const {});
  static UiAssets get instance => _instance;

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _instance = UiAssets._(manifest.listAssets().toSet());
    } catch (_) {
      _instance = UiAssets._(const {});
    }
  }

  bool has(UiAsset a) => _present.contains(a.path);
}
