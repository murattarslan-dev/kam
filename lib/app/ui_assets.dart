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
const _tozSlice = Rect.fromLTRB(62, 58, 304, 152);
const _attackSlice = Rect.fromLTRB(78, 48, 322, 152);

/// Sıralamada ilk üçün kupası.
UiAsset trophyFor(int rank) => switch (rank) {
  1 => UiAsset.trophyGold,
  2 => UiAsset.trophySilver,
  _ => UiAsset.trophyBronze,
};

enum UiAsset {
  // 1. Açılış
  logoEmblem('logo_emblem.webp'), // 1.1
  logotype('logo_kam.webp'), // 1.2 (henüz yok, kodla yazılıyor)
  // 1.3: şimdilik ana sayfa görseli (Murat, 16 Ara); ayrı görsel gelirse
  // dosya adı değiştirilir.
  splashBackground('bg_home_s1.jpg'),
  // 1.4: Murat'ın çerçevesi 1600×211, uçlarda kemik; yüksekliğe oturur.
  // İç oyuk x 73-1527, y 52-142.
  loadBar('bar_housing.webp', slice: Rect.fromLTRB(80, 0, 1520, 211), scale: 0),
  dialogPanel(
    'panel.webp',
    slice: Rect.fromLTRB(72, 72, 696, 440),
    scale: 3,
  ), // 1.5
  textField(
    'input_field.webp',
    slice: Rect.fromLTRB(48, 30, 720, 82),
    scale: 2.5,
  ), // 1.6

  // 2. Ana sayfa
  // 2.1: Murat'ın Nano Banana görseli; kam, Kök Börü ve ak kuş içinde.
  homeBackgroundS1('bg_home_s1.jpg'),
  homeCharacter('home_character.webp'), // 2.2 (henüz yok)
  // 2.3: Murat'ın görseli 1600×269, uçlarda kemik dişler; deri bölge uzar.
  topBar('topbar.webp', slice: Rect.fromLTRB(150, 40, 1450, 150), scale: 4),
  // Alt menü zemini 1600×269, kilim üstte; deri bölge uzar.
  bottomBar(
    'bottombar.webp',
    slice: Rect.fromLTRB(130, 90, 1470, 200),
    scale: 3.5,
  ),
  avatarFrame('avatar_frame.webp'), // 2.4 (iç delik çapın %66'sı)
  // 2.5: 800×270, solda yuva, sağda ok ucu; yüksekliğe oturur.
  powerBadge(
    'badge_plate.webp',
    slice: Rect.fromLTRB(290, 0, 700, 270),
    scale: 0,
  ),
  iconCrystal('icon_crystal.webp'), // 2.6
  iconYada('icon_yada.webp'), // 2.6 (henüz yok)
  iconBitig('icon_bitig.webp'), // 2.6 (henüz yok)
  // Ekonomi (Murat 19 Ara, Nano Banana; yeşil zemin silindi, kaynaklar
  // /mnt/project-files/ui/v3/ekonomi/). Cevherler `assets/ui/icon_ore_<element>.webp`.
  iconAkce('icon_akce.webp'),
  iconShard('icon_shard.webp'),
  starEmpty('star_empty.webp'),
  starBronze('star_bronze.webp'),
  starGold('star_gold.webp'),
  starSpirit('star_spirit.webp'),
  shardFrame('shard_frame.webp'),
  chestDaily('chest_daily.webp'),
  chestValuable('chest_valuable.webp'),
  chestEvent('chest_event.webp'),
  // Etkinlikler (20 Ara): Yeni Yıl Turnuvası afişi, Murat'ın görseli,
  // 1600×686 (~2,33:1), yazısız. Kaynak: /mnt/project-files/ui/v3/etkinlik/.
  eventNewYear('event_new_year.jpg'),
  tozSocket('toz_socket.webp'),
  tozSocketLocked('toz_socket_locked.webp'),
  // 2.6: 800×270, solda yuva, sağda + düğmesi; yüksekliğe oturur.
  crystalCounter(
    'counter_plate_plus.webp',
    slice: Rect.fromLTRB(290, 0, 600, 270),
    scale: 0,
  ),
  iconStory('icon_story.webp'), // 2.7
  iconHeroes('icon_heroes.webp'), // 2.7
  iconBattle('icon_battle.webp'), // 2.7
  iconMiracles('icon_miracles.webp'), // 2.7
  iconMarket('icon_market.webp'), // 2.7 (henüz yok)
  iconInventory('icon_inventory.webp'), // 2.7 (henüz yok)
  // 2.11 Kenar ikonları: solda Etkinlikler ve altında Sıralama (genel güç
  // sıralaması); sağda Posta, Arkadaşlar. Zemin + ikon (henüz yok, kodla
  // yer tutucu). Sohbet ikonu alt menünün üstündeki şeritte.
  sideButton('side_button.webp'),
  iconEvents('icon_events.webp'),
  iconLeaderboard('icon_leaderboard.webp'),
  iconRefresh('icon_refresh.webp'), // henüz yok
  iconChat('icon_chat.webp'),
  iconFriends('icon_friends.webp'),
  iconMail('icon_mail.webp'),
  // Arkadaşlar (20 Ara): Murat'ın bronz düğme simgeleri (yeşil zemin
  // kodla silindi; büyütecin camı saydam).
  iconAccept('icon_accept.webp'),
  iconMessage('icon_message.webp'),
  iconAddFriend('icon_add_friend.webp'),
  iconSearch('icon_search.webp'),
  iconMore('icon_more.webp'),
  iconBlock('icon_block.webp'),
  iconReport('icon_report.webp'),
  // Posta (20 Ara, Murat'ın görselleri): okundu say,
  // sil, oba mesajı, duyuru; okunmamış postada kırmızı mum mühür.
  iconReadAll('icon_read_all.webp'),
  iconDelete('icon_delete.webp'),
  iconOba('icon_oba.webp'),
  iconAnnounce('icon_announce.webp'),
  mailSeal('mail_seal.webp'),
  // Düğme simgeleri (Murat 20 Ara: temaya uymayan ikonlar Nano Banana ile;
  // dosya gelene kadar Material simgesi).
  iconChallenge('icon_challenge.webp'),
  iconRandom('icon_random.webp'),
  iconReady('icon_ready.webp'),
  trophyGold('trophy_gold.webp'),
  trophySilver('trophy_silver.webp'),
  trophyBronze('trophy_bronze.webp'),
  iconTrade('icon_trade.webp'),
  iconPlay('icon_play.webp'),
  iconSort('icon_sort.webp'),
  iconPractice('icon_practice.webp'),
  iconYield('icon_yield.webp'),
  tab('tab_inactive.webp'), // 2.8
  tabActive('tab_active.webp'), // 2.8
  // 2.9: Murat'ın Nano Banana butonu (800×240, uçlar 220 px sabit,
  // yalnız yatayda esner).
  buttonPrimary(
    'button_primary_normal.webp',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
  ), // 2.9
  buttonPrimaryPressed(
    'button_primary_pressed.webp',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
  ), // 2.9
  buttonPrimaryDisabled(
    'button_primary_disabled.webp',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
  ), // 2.9
  buttonSecondary(
    'button_secondary_normal.webp',
    slice: Rect.fromLTRB(64, 40, 704, 120),
    scale: 2.85,
  ),
  buttonIcon('icon_button_normal.webp'), // 2.10
  buttonIconPressed('icon_button_pressed.webp'), // 2.10
  iconSettings('icon_settings.webp'), // 2.10
  iconBack('icon_back.webp'), // 2.10
  iconClose('icon_close.webp'), // 2.10
  iconEdit('icon_edit.webp'), // 2.10
  // Hikaye haritası (Murat'ın görseli, 3:4, yalnız arazi; pin ve yol kodla
  // çizilir) ve oyuncu varınca beliren önemli yer simgeleri (21 Ara).
  storyMap('map_story.jpg'),
  mapOba('map_oba.webp'),
  mapTepegoz('map_tepegoz_kaya.webp'),
  mapSemruk('map_semruk_yuva.webp'),
  mapTamagKapi('map_tamag_kapi.webp'),
  mapHuma('map_huma_kaya.webp'),
  mapSahmeran('map_sahmeran_ini.webp'),
  mapKutluTas('map_kutlu_tas.webp'),
  mapKutluTasKirik('map_kutlu_tas_kirik.webp'),
  mapUlgenBahce('map_ulgen_bahce.webp'),
  mapErgenekon('map_ergenekon_yamac.webp'),
  mapHayatAgaci('map_hayat_agaci.webp'),
  portraitBozkurt('portrait_bozkurt.jpg'),
  // Yan hikaye pinleri: kahramanın 1. kademe portresi.
  sideItbarak('heroes/portrait_itbarak_1.webp'),
  sideDagHani('heroes/portrait_dagHani_1.webp'),
  sideTulpar('heroes/portrait_tulpar_1.webp'),
  sideArcura('heroes/portrait_arcura_1.webp'),
  sideAbra('heroes/portrait_abra_1.webp'),
  sideKambar('heroes/portrait_kambar_1.webp'),
  sideHuma('heroes/portrait_huma_1.webp'),
  sideSemruk('heroes/portrait_semruk_1.webp'),
  sideTepegoz('heroes/portrait_tepegoz_1.webp'),
  sideSahmeran('heroes/portrait_sahmeran_1.webp'),
  sideBayanay('heroes/portrait_bayanay_1.webp'),
  sideMerkut('heroes/portrait_merkut_1.webp'),
  sideTalayHan('heroes/portrait_talayHan_1.webp'),
  sideAlKarisi('heroes/portrait_alKarisi_1.webp'),
  sideYalcuk('heroes/portrait_yalcuk_1.webp'),
  sideYutpa('heroes/portrait_yutpa_1.webp'),
  sideYelbegen('heroes/portrait_yelbegen_1.webp'),
  // Hikaye oynatıcı (Murat'ın Nano Banana görselleri, yeşil zemin silindi).
  // Konuşma kutusu: iki ucu kemik topuzlu rulo parşömen, 1600×598. Rulolar
  // ~100 px, üst/alt kilim şeritleri ~140 px; orta düz parşömen esner.
  dialogBox(
    'dialog_box.webp',
    slice: Rect.fromLTRB(110, 140, 1490, 458),
    scale: 4.0,
  ),
  // İsim etiketi: kırlangıç kuyruklu kırmızı deri, 800×145; uçlar ~100 px,
  // yalnız yatay esner.
  namePlate(
    'name_plate.webp',
    slice: Rect.fromLTRB(100, 30, 700, 115),
    scale: 0,
  ),

  // 4. Kahramanlar
  // Kahraman detay arka planı (Murat'ın Nano Banana görseli, 9:19,5): ortada
  // ritüel çemberi kahramanın durduğu yer, alt %35 koyu (statlar, Töz'ler).
  heroDetailBackground('bg_hero_detail.jpg'),
  // Takıma göre detay arka planı (Murat 17 Ara): Yer yukarıdaki bozkır,
  // Gök bulutların üstünde dağ yamacı, Yeraltı Tamag mağarası (9:16).
  heroDetailBackgroundGok('bg_hero_detail_gok.jpg'),
  heroDetailBackgroundYeralti('bg_hero_detail_yeralti.jpg'),
  // Kahraman kademe görselleri enumda değil: assets/ui/heroes/
  // hero_<id>_<kademe>.webp dosyası varsa kendiliğinden kullanılır
  // (HeroEntry.art).

  // 3. Profil
  // 3.1: Murat'ın Nano Banana görseli (17 Ara): gece kam yurdu, tepede
  // tündük, duvarda davul ve kopuz, ortada ocak. Profil ve ayarlar.
  profileBackground('bg_profile.jpg'),
  avatarFrameLarge('avatar_frame_large.webp'), // 3.2
  avatarDefault('avatar_default.webp'), // 3.3: delikanlı kam (Murat 20 Ara)
  statRow(
    'stat_row.webp',
    slice: Rect.fromLTRB(120, 30, 744, 82),
    scale: 2.15,
  ), // 3.4
  iconPower('icon_power.webp'), // 3.5
  iconHeroCount('icon_paw.webp'), // 3.5
  // Antrenman butonu ikonu (Murat'ın görseli bekleniyor; yoksa yalnız yazı).
  iconTraining('icon_training.webp'),
  iconStoryProgress('icon_story_progress.webp'), // 3.5
  iconPvp('icon_pvp.webp'), // 3.5
  iconLink('icon_link.webp'), // 3.5
  iconLanguage('icon_language.webp'), // 3.6
  // Ayarlar ekranı (Murat'ın görselleri bekleniyor; yoksa Material ikonu).
  iconMusic('icon_music.webp'),
  iconSfx('icon_sfx.webp'),
  iconAbout('icon_about.webp'),
  kilimBand('kilim_strip.webp'), // 3.8
  divider('divider.webp'),

  // 5. Savaş ekranı (Murat'ın Nano Banana görselleri, yeşil zemin silindi)
  // Alt panel 1600×694: bronz perçinli çerçeve, üstte kilim şeridi.
  battlePanel(
    'battle_panel.webp',
    slice: Rect.fromLTRB(112, 130, 1488, 580),
    scale: 5,
  ),
  // Rakip üst şeridi 1600×135: deri, uçlarda dikişli kenar, altta kilim ve
  // perçinli bronz şerit (~43 px).
  battleTopBar(
    'battle_topbar.webp',
    slice: Rect.fromLTRB(40, 20, 1560, 92),
    scale: 1.9,
  ),
  // Töz/evrim butonu 366×210 (çevresinde parıltı payı 12 px), 4 durum.
  tozButtonNormal('toz_button_normal.webp', slice: _tozSlice, scale: 4.6),
  tozButtonPressed('toz_button_pressed.webp', slice: _tozSlice, scale: 4.6),
  tozButtonGlow('toz_button_glow.webp', slice: _tozSlice, scale: 4.6),
  tozButtonLocked('toz_button_locked.webp', slice: _tozSlice, scale: 4.6),
  // Saldır butonu 400×199, 3 durum; uçlarda çapraz kılıçlı bronz köşe.
  attackNormal('attack_normal.webp', slice: _attackSlice, scale: 0),
  attackPressed('attack_pressed.webp', slice: _attackSlice, scale: 0),
  attackDisabled('attack_disabled.webp', slice: _attackSlice, scale: 0),
  // Hedef şeridi zemini 1200×112: deri, üst/alt bronz perçin, uçlar yıpranık.
  targetStrip(
    'target_strip.webp',
    slice: Rect.fromLTRB(172, 32, 1028, 81),
    scale: 0,
  ),
  kutOrb('kut_orb.webp'), // 256, ortası boş, sayı kodla
  miracleReady('miracle_ready.webp'), // 256×241
  miracleCharging('miracle_charging.webp'),
  benchSlotNormal('bench_slot_normal.webp'), // 200, ortası şeffaf
  benchSlotReady('bench_slot_ready.webp'),
  benchSlotResting('bench_slot_resting.webp'),
  portraitFrame('portrait_frame.webp'), // 320, kemik köşeli, ortası şeffaf
  timerRing('timer_ring.webp'), // 256, PvP sıra süresi (henüz kullanılmıyor)
  // Arena halkaları 400×~285 (siyah zemin parlaklıktan saydamlığa çevrildi).
  ringSelect('ring_select.webp'),
  ringTarget('ring_target.webp'),
  // Takım kart çerçeveleri 400×617 (Gök 638, tepesindeki amblem taşar).
  cardFrameYer('card_frame_yer.webp'),
  cardFrameGok('card_frame_gok.webp'),
  cardFrameYeralti('card_frame_yeralti.webp'),
  teamEmblemYer('team_emblem_yer.webp'),
  teamEmblemGok('team_emblem_gok.webp'),
  teamEmblemYeralti('team_emblem_yeralti.webp'),
  // Savaş ikonları 160 px bronz madalyon.
  battleIconSwap('battle_icon_swap.webp'),
  battleIconCards('battle_icon_cards.webp'),
  battleIconArena('battle_icon_arena.webp'),
  battleIconLog('battle_icon_log.webp'),
  battleIconRetreat('battle_icon_retreat.webp'),

  // Parşömen kapatma mührü (Murat 17 Ara: kılıçlı mum mühür).
  parchmentClose('parchment_close.webp'),
  // Hayat Ağacı (Murat 20 Ara): haritadaki ağaç, araştırma ekranı başlığı ve
  // gövde düğümlerinin simgeleri; dosya yoksa kodla çizilir.
  lifeTree('life_tree.webp'),
  researchBackground('bg_research.jpg'),
  iconRegen('icon_regen.webp'),
  iconLore('icon_lore.webp'),
  iconCrit('icon_crit.webp'),
  iconHealUp('icon_heal_up.webp');

  const UiAsset(this.file, {this.slice, this.scale = 1});

  final String file;
  final Rect? slice;

  /// Görsel pikseli / ekran noktası. 9-slice kenarları bu oranla küçülür
  /// (ör. 160 px yüksek buton 56 noktada: ~2,85).
  final double scale;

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

  /// Enumda olmayan bir dosya (ör. kahraman görseli) pakette var mı?
  bool hasPath(String path) => _present.contains(path);
}
