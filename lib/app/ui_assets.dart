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
  logoEmblem('logo_emblem.png'), // 1.1
  logotype('logo_kam.png'), // 1.2 (henüz yok, kodla yazılıyor)
  // 1.3: şimdilik ana sayfa görseli (Murat, 16 Ara); ayrı görsel gelirse
  // dosya adı değiştirilir.
  splashBackground('bg_home_s1.jpg'),
  // 1.4: Murat'ın çerçevesi 1600×211, uçlarda kemik; yüksekliğe oturur.
  // İç oyuk x 73-1527, y 52-142.
  loadBar('bar_housing.png', slice: Rect.fromLTRB(80, 0, 1520, 211), scale: 0),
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
  // 2.1: Murat'ın Nano Banana görseli; kam, Kök Börü ve ak kuş içinde.
  homeBackgroundS1('bg_home_s1.jpg'),
  homeCharacter('home_character.png'), // 2.2 (henüz yok)
  // 2.3: Murat'ın görseli 1600×269, uçlarda kemik dişler; deri bölge uzar.
  topBar('topbar.png', slice: Rect.fromLTRB(150, 40, 1450, 150), scale: 4),
  // Alt menü zemini 1600×269, kilim üstte; deri bölge uzar.
  bottomBar(
    'bottombar.png',
    slice: Rect.fromLTRB(130, 90, 1470, 200),
    scale: 3.5,
  ),
  avatarFrame('avatar_frame.png'), // 2.4 (iç delik çapın %66'sı)
  // 2.5: 800×270, solda yuva, sağda ok ucu; yüksekliğe oturur.
  powerBadge(
    'badge_plate.png',
    slice: Rect.fromLTRB(290, 0, 700, 270),
    scale: 0,
  ),
  iconCrystal('icon_crystal.png'), // 2.6
  iconYada('icon_yada.png'), // 2.6 (henüz yok)
  iconBitig('icon_bitig.png'), // 2.6 (henüz yok)
  // Ekonomi (Murat 19 Ara, Nano Banana; yeşil zemin silindi, kaynaklar
  // /mnt/project-files/ui/v3/ekonomi/). Cevherler `assets/ui/icon_ore_<element>.png`.
  iconAkce('icon_akce.png'),
  iconShard('icon_shard.png'),
  starEmpty('star_empty.png'),
  starBronze('star_bronze.png'),
  starGold('star_gold.png'),
  starSpirit('star_spirit.png'),
  shardFrame('shard_frame.png'),
  chestDaily('chest_daily.png'),
  chestValuable('chest_valuable.png'),
  chestEvent('chest_event.png'),
  // Etkinlikler (20 Ara): Yeni Yıl Turnuvası afişi, Murat'ın görseli,
  // 1600×686 (~2,33:1), yazısız. Kaynak: /mnt/project-files/ui/v3/etkinlik/.
  eventNewYear('event_new_year.jpg'),
  tozSocket('toz_socket.png'),
  tozSocketLocked('toz_socket_locked.png'),
  // 2.6: 800×270, solda yuva, sağda + düğmesi; yüksekliğe oturur.
  crystalCounter(
    'counter_plate_plus.png',
    slice: Rect.fromLTRB(290, 0, 600, 270),
    scale: 0,
  ),
  iconStory('icon_story.png'), // 2.7
  iconHeroes('icon_heroes.png'), // 2.7
  iconBattle('icon_battle.png'), // 2.7
  iconMiracles('icon_miracles.png'), // 2.7
  iconMarket('icon_market.png'), // 2.7 (henüz yok)
  iconInventory('icon_inventory.png'), // 2.7 (henüz yok)
  // 2.11 Kenar ikonları: solda Etkinlikler ve altında Sıralama (genel güç
  // sıralaması); sağda Posta, Arkadaşlar. Zemin + ikon (henüz yok, kodla
  // yer tutucu). Sohbet ikonu alt menünün üstündeki şeritte.
  sideButton('side_button.png'),
  iconEvents('icon_events.png'),
  iconLeaderboard('icon_leaderboard.png'),
  iconRefresh('icon_refresh.png'), // henüz yok
  iconChat('icon_chat.png'),
  iconFriends('icon_friends.png'),
  iconMail('icon_mail.png'),
  // Arkadaşlar (20 Ara): Murat'ın bronz düğme simgeleri (yeşil zemin
  // kodla silindi; büyütecin camı saydam).
  iconAccept('icon_accept.png'),
  iconMessage('icon_message.png'),
  iconAddFriend('icon_add_friend.png'),
  iconSearch('icon_search.png'),
  iconMore('icon_more.png'),
  iconBlock('icon_block.png'),
  iconReport('icon_report.png'),
  // Posta (20 Ara, Murat'ın görselleri): okundu say,
  // sil, oba mesajı, duyuru; okunmamış postada kırmızı mum mühür.
  iconReadAll('icon_read_all.png'),
  iconDelete('icon_delete.png'),
  iconOba('icon_oba.png'),
  iconAnnounce('icon_announce.png'),
  mailSeal('mail_seal.png'),
  // Düğme simgeleri (Murat 20 Ara: temaya uymayan ikonlar Nano Banana ile;
  // dosya gelene kadar Material simgesi).
  iconChallenge('icon_challenge.png'),
  iconRandom('icon_random.png'),
  iconReady('icon_ready.png'),
  trophyGold('trophy_gold.png'),
  trophySilver('trophy_silver.png'),
  trophyBronze('trophy_bronze.png'),
  iconTrade('icon_trade.png'),
  iconPlay('icon_play.png'),
  iconSort('icon_sort.png'),
  iconPractice('icon_practice.png'),
  iconYield('icon_yield.png'),
  tab('tab_inactive.png'), // 2.8
  tabActive('tab_active.png'), // 2.8
  // 2.9: Murat'ın Nano Banana butonu (800×240, uçlar 220 px sabit,
  // yalnız yatayda esner).
  buttonPrimary(
    'button_primary_normal.png',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
  ), // 2.9
  buttonPrimaryPressed(
    'button_primary_pressed.png',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
  ), // 2.9
  buttonPrimaryDisabled(
    'button_primary_disabled.png',
    slice: Rect.fromLTRB(220, 0, 580, 240),
    scale: 4.3,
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
  // Hikaye haritası (Murat'ın görseli, 3:4, yalnız arazi; pin ve yol kodla
  // çizilir) ve oyuncu varınca beliren önemli yer simgeleri (21 Ara).
  storyMap('map_story.jpg'),
  mapOba('map_oba.png'),
  mapTepegoz('map_tepegoz_kaya.png'),
  mapSemruk('map_semruk_yuva.png'),
  mapTamagKapi('map_tamag_kapi.png'),
  mapHuma('map_huma_kaya.png'),
  mapSahmeran('map_sahmeran_ini.png'),
  mapKutluTas('map_kutlu_tas.png'),
  mapKutluTasKirik('map_kutlu_tas_kirik.png'),
  mapUlgenBahce('map_ulgen_bahce.png'),
  mapErgenekon('map_ergenekon_yamac.png'),
  mapHayatAgaci('map_hayat_agaci.png'),
  portraitBozkurt('portrait_bozkurt.jpg'),
  // Hikaye oynatıcı (Murat'ın Nano Banana görselleri, yeşil zemin silindi).
  // Konuşma kutusu: iki ucu kemik topuzlu rulo parşömen, 1600×598. Rulolar
  // ~100 px, üst/alt kilim şeritleri ~140 px; orta düz parşömen esner.
  dialogBox(
    'dialog_box.png',
    slice: Rect.fromLTRB(110, 140, 1490, 458),
    scale: 4.0,
  ),
  // İsim etiketi: kırlangıç kuyruklu kırmızı deri, 800×145; uçlar ~100 px,
  // yalnız yatay esner.
  namePlate(
    'name_plate.png',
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
  avatarFrameLarge('avatar_frame_large.png'), // 3.2
  avatarDefault('avatar_default.png'), // 3.3: delikanlı kam (Murat 20 Ara)
  statRow(
    'stat_row.png',
    slice: Rect.fromLTRB(120, 30, 744, 82),
    scale: 2.15,
  ), // 3.4
  iconPower('icon_power.png'), // 3.5
  iconHeroCount('icon_paw.png'), // 3.5
  // Antrenman butonu ikonu (Murat'ın görseli bekleniyor; yoksa yalnız yazı).
  iconTraining('icon_training.png'),
  iconStoryProgress('icon_story_progress.png'), // 3.5
  iconPvp('icon_pvp.png'), // 3.5
  iconLink('icon_link.png'), // 3.5
  iconLanguage('icon_language.png'), // 3.6
  // Ayarlar ekranı (Murat'ın görselleri bekleniyor; yoksa Material ikonu).
  iconMusic('icon_music.png'),
  iconSfx('icon_sfx.png'),
  iconAbout('icon_about.png'),
  kilimBand('kilim_strip.png'), // 3.8
  divider('divider.png'),

  // 5. Savaş ekranı (Murat'ın Nano Banana görselleri, yeşil zemin silindi)
  // Alt panel 1600×694: bronz perçinli çerçeve, üstte kilim şeridi.
  battlePanel(
    'battle_panel.png',
    slice: Rect.fromLTRB(112, 130, 1488, 580),
    scale: 5,
  ),
  // Rakip üst şeridi 1600×135: deri, uçlarda dikişli kenar, altta kilim ve
  // perçinli bronz şerit (~43 px).
  battleTopBar(
    'battle_topbar.png',
    slice: Rect.fromLTRB(40, 20, 1560, 92),
    scale: 1.9,
  ),
  // Töz/evrim butonu 366×210 (çevresinde parıltı payı 12 px), 4 durum.
  tozButtonNormal('toz_button_normal.png', slice: _tozSlice, scale: 4.6),
  tozButtonPressed('toz_button_pressed.png', slice: _tozSlice, scale: 4.6),
  tozButtonGlow('toz_button_glow.png', slice: _tozSlice, scale: 4.6),
  tozButtonLocked('toz_button_locked.png', slice: _tozSlice, scale: 4.6),
  // Saldır butonu 400×199, 3 durum; uçlarda çapraz kılıçlı bronz köşe.
  attackNormal('attack_normal.png', slice: _attackSlice, scale: 0),
  attackPressed('attack_pressed.png', slice: _attackSlice, scale: 0),
  attackDisabled('attack_disabled.png', slice: _attackSlice, scale: 0),
  // Hedef şeridi zemini 1200×112: deri, üst/alt bronz perçin, uçlar yıpranık.
  targetStrip(
    'target_strip.png',
    slice: Rect.fromLTRB(172, 32, 1028, 81),
    scale: 0,
  ),
  kutOrb('kut_orb.png'), // 256, ortası boş, sayı kodla
  miracleReady('miracle_ready.png'), // 256×241
  miracleCharging('miracle_charging.png'),
  benchSlotNormal('bench_slot_normal.png'), // 200, ortası şeffaf
  benchSlotReady('bench_slot_ready.png'),
  benchSlotResting('bench_slot_resting.png'),
  portraitFrame('portrait_frame.png'), // 320, kemik köşeli, ortası şeffaf
  timerRing('timer_ring.png'), // 256, PvP sıra süresi (henüz kullanılmıyor)
  // Arena halkaları 400×~285 (siyah zemin parlaklıktan saydamlığa çevrildi).
  ringSelect('ring_select.png'),
  ringTarget('ring_target.png'),
  // Takım kart çerçeveleri 400×617 (Gök 638, tepesindeki amblem taşar).
  cardFrameYer('card_frame_yer.png'),
  cardFrameGok('card_frame_gok.png'),
  cardFrameYeralti('card_frame_yeralti.png'),
  teamEmblemYer('team_emblem_yer.png'),
  teamEmblemGok('team_emblem_gok.png'),
  teamEmblemYeralti('team_emblem_yeralti.png'),
  // Savaş ikonları 160 px bronz madalyon.
  battleIconSwap('battle_icon_swap.png'),
  battleIconCards('battle_icon_cards.png'),
  battleIconArena('battle_icon_arena.png'),
  battleIconLog('battle_icon_log.png'),
  battleIconRetreat('battle_icon_retreat.png'),

  // Parşömen kapatma mührü (Murat 17 Ara: kılıçlı mum mühür).
  parchmentClose('parchment_close.png'),
  // Hayat Ağacı (Murat 20 Ara): haritadaki ağaç, araştırma ekranı başlığı ve
  // gövde düğümlerinin simgeleri; dosya yoksa kodla çizilir.
  lifeTree('life_tree.png'),
  researchBackground('bg_research.jpg'),
  iconRegen('icon_regen.png'),
  iconLore('icon_lore.png'),
  iconCrit('icon_crit.png'),
  iconHealUp('icon_heal_up.png');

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
