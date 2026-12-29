/// Oyuncunun bütün kalıcı verisi ve onu değiştiren kurallar (Murat 20 Ara:
/// telefonda veri tutulmaz, her şey sunucuda).
///
/// Sunucuda `player_state.data` (jsonb) bu sınıfın [toJson] biçimidir. Tek
/// yazıcı `game` Edge Function'ıdır: satırı kilitler, [PlayerData.fromJson]
/// ile açar, bir eylemi uygular (bkz. server.dart), [toJson] ile yazar.
/// İstemci aynı sınıfı yalnız okumak (ekranda göstermek) için kullanır.
///
/// Zamanla değişen değerler (can dolumu, uyum düşüşü) saklanmaz; "şu anda
/// şu değer" kaydedilir, okuyan [now] (ms) ile hesaplar.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'arena.dart';
import 'chests.dart';
import 'economy_rules.dart';
import 'boss_event.dart';
import 'looks.dart';
import 'loot.dart';
import 'market.dart';
import 'progress_rules.dart';
import 'research.dart';
import 'stickers.dart';
import 'story.dart';
import 'story_loot.dart';
import 'toz.dart';

/// Bir eylemin kurala takıldığı durum; sunucu 400 ile döndürür.
class GameRuleError implements Exception {
  const GameRuleError(this.code);

  /// Makine okunur neden (ör. `not_enough`, `sold_out`, `tier_locked`).
  final String code;

  @override
  String toString() => 'GameRuleError($code)';
}

/// Yıldız doldurulamama nedeni.
enum StarBlock { maxed, tierLocked, shards, akce }

class PlayerData {
  PlayerData();

  /// Veri biçiminin sürümü.
  static const version = 1;

  int akce = 0;
  int crystals = 0;

  /// Gerçek parayla alınmış toplam kristal.
  int crystalsBought = 0;

  /// Hesap bağlama ödülü alındı mı (hesap başına bir kez).
  bool linkRewarded = false;
  final Map<HeroElement, int> ore = {};

  /// Elde duran (harcanmamış) parça.
  final Map<String, int> shards = {};

  /// Dolu yıldız (0-15).
  final Map<String, int> stars = {};

  /// Oyuncu kahramanı kendisi mi açar ([openHero]; Murat 25 Ara). Eski
  /// paketlerde "Aç" düğmesi yok; onlarda şartı dolan kahraman kendiliğinden
  /// açılır. Değeri istemcinin son eylemi belirler (bkz. [setManualOpen]).
  bool manualOpen = false;

  /// Parçayla açılmış kahramanlar.
  final Set<String> unlocked = {};

  /// "Kademe atlat" ile çıkılan kademe (1-3).
  final Map<String, int> tiers = {};

  /// Hikaye/etkinlikle verilen kahramanlar.
  final Set<String> granted = {};

  /// Kahraman başına toplam XP.
  final Map<String, int> xp = {};
  int kamXp = 0;

  /// Uyum: (puan, son savaşa götürülme anı ms).
  final Map<String, (double, int)> bond = {};

  /// Savaş dışı can: (o andaki can, an ms; ölümde diriliş anı).
  /// Kaydı olmayan kahraman tam canlı.
  final Map<String, (int, int)> health = {};

  /// Envanterdeki sandıklar ve açılan sandıklardan seçilmeyi bekleyen
  /// seçmeli parça.
  final Map<ChestKind, int> chests = {};
  int chestChoice = 0;

  /// Töz kopyaları (tarif → adet) ve takılı tarifler (kahraman → tarifler).
  final Map<String, int> tozCopies = {};
  final Map<String, List<String>> tozEquipped = {};

  /// Geçilen ana bölüm sayısı ve yan hikaye başına geçilen bölüm.
  int storyDone = 0;

  /// Ganimeti reklamla ikiye katlanan son bölümün sırası (1'den); 0: yok.
  int storyDoubled = 0;

  /// Parça/cevher ganimeti verilmiş bölüm sayısı (bkz. [_settleStoryLoot]).
  int storyLooted = 0;

  /// Verilmiş ganimetlerin tablo sürümü (bkz. [storyLootVersion]).
  int storyLootV = storyLootVersion;
  final Map<String, int> side = {};

  /// Alınmış Hayat Ağacı araştırmaları.
  final Set<String> research = {};

  /// Rafların günü (yyyymmdd) ve o gün alınanlar.
  int shelfDay = 0;
  final Map<String, int> shelfBought = {};

  /// Sunucu Kristal Mağazası'nı açık tutuyor mu; istemci sekmeyi buna göre
  /// gösterir. Değeri kaydedilmez, her yanıtta sunucunun kuralı yazılır.
  bool shopOpen = false;

  /// Arena sıralama savaşı: günlük haklar ve rakip listesi.
  ArenaState arena = ArenaState();

  /// Kayıtlı takımlar (ör. `pvp`, `tournament`).
  final Map<String, List<String>> teams = {};

  /// Oyuncu ayarları (dil, ses, hazırlık botu vb.); kurala tabi değil.
  final Map<String, Object?> settings = {};

  /// Kazanılmış/alınmış çıkartma setleri (varsayılan setler yazılmaz).
  final Set<String> stickers = {};

  /// Sahip olunan çerçeve ve unvanlar ([Look.id]) ve takılı olanlar.
  final Set<String> looks = {};
  final Map<LookKind, String> worn = {};

  /// Ödülü alınmış davet basamakları (bkz. invites.dart).
  final Set<int> inviteClaimed = {};

  /// Üç Dünya (bkz. worlds.dart): ilerlemenin haftası, o hafta geçilen
  /// bölüm ve bugüne dek ulaşılan en ileri bölüm (dünya adı → bölüm).
  int worldWeek = 0;
  final Map<String, int> worldFloors = {};
  final Map<String, int> worldBest = {};

  /// Süren etkinlikteki durum (bkz. boss_event.dart).
  final EventState event = EventState();

  // ---------------------------------------------------------------------
  // JSON

  factory PlayerData.fromJson(Map<String, Object?>? j) {
    final d = PlayerData();
    if (j == null) return d;
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    Map<String, int> ints(Object? v) => {
      for (final e in (v as Map? ?? const {}).entries)
        '${e.key}': (e.value as num?)?.toInt() ?? 0,
    };
    d.akce = i(j['akce']);
    d.crystals = i(j['crystals']);
    d.crystalsBought = i(j['crystalsBought']);
    d.linkRewarded = j['linkRewarded'] == true;
    for (final e in ints(j['ore']).entries) {
      final el = _element(e.key);
      if (el != null) d.ore[el] = e.value;
    }
    d.shards.addAll(ints(j['shards']));
    d.stars.addAll(ints(j['stars']));
    d.manualOpen = j['manualOpen'] == true;
    d.unlocked.addAll([for (final s in j['unlocked'] as List? ?? []) '$s']);
    d.tiers.addAll(ints(j['tiers']));
    d.granted.addAll([for (final s in j['granted'] as List? ?? []) '$s']);
    d.xp.addAll(ints(j['xp']));
    d.kamXp = i(j['kamXp']);
    for (final e in (j['bond'] as Map? ?? const {}).entries) {
      final l = e.value as List;
      d.bond['${e.key}'] = ((l[0] as num).toDouble(), (l[1] as num).toInt());
    }
    for (final e in (j['health'] as Map? ?? const {}).entries) {
      final l = e.value as List;
      d.health['${e.key}'] = ((l[0] as num).toInt(), (l[1] as num).toInt());
    }
    for (final e in ints(j['chests']).entries) {
      final k = ChestKind.values.asNameMap()[e.key];
      if (k != null) d.chests[k] = e.value;
    }
    d.chestChoice = i(j['chestChoice']);
    final toz = j['toz'] as Map? ?? const {};
    d.tozCopies.addAll(ints(toz['copies']));
    for (final e in (toz['equipped'] as Map? ?? const {}).entries) {
      d.tozEquipped['${e.key}'] = [
        for (final r in e.value as List)
          if (gearById.containsKey('$r')) '$r',
      ];
    }
    final story = j['story'] as Map? ?? const {};
    d.storyDone = i(story['done']).clamp(0, storyChapterIds.length);
    d.storyLooted = i(story['loot']).clamp(0, d.storyDone);
    d.storyLootV = i(story['lootV'] ?? 1);
    d.storyDoubled = i(story['doubled']).clamp(0, d.storyDone);
    d.side.addAll(ints(story['side']));
    d.research.addAll([
      for (final s in j['research'] as List? ?? [])
        if (researchById.containsKey('$s')) '$s',
    ]);
    final shelf = j['shelf'] as Map? ?? const {};
    d.shelfDay = i(shelf['day']);
    d.shelfBought.addAll(ints(shelf['bought']));
    d.shopOpen = j['shop'] == true;
    d.arena = ArenaState.fromJson(
      (j['arena'] as Map?)?.cast<String, Object?>(),
    );
    for (final e in (j['teams'] as Map? ?? const {}).entries) {
      d.teams['${e.key}'] = [for (final s in e.value as List) '$s'];
    }
    d.stickers.addAll([
      for (final s in j['stickers'] as List? ?? [])
        if (stickerSetById.containsKey('$s')) '$s',
    ]);
    final look = j['look'] as Map? ?? const {};
    d.looks.addAll([
      for (final s in look['owned'] as List? ?? [])
        if (lookById.containsKey('$s')) '$s',
    ]);
    for (final k in LookKind.values) {
      final id = look[k.name];
      if (id is String && d.looks.contains(id)) d.worn[k] = id;
    }
    d.inviteClaimed.addAll([
      for (final n in j['invites'] as List? ?? []) (n as num).toInt(),
    ]);
    final worlds = j['worlds'] as Map? ?? const {};
    d.worldWeek = i(worlds['week']);
    d.worldFloors.addAll(ints(worlds['floors']));
    d.worldBest.addAll(ints(worlds['best']));
    if (j['event'] case final Map e) d.event.read(e);
    d.settings.addAll({
      for (final e in (j['settings'] as Map? ?? const {}).entries)
        '${e.key}': e.value,
    });
    return d;
  }

  Map<String, Object?> toJson() => {
    'v': version,
    'akce': akce,
    'crystals': crystals,
    'crystalsBought': crystalsBought,
    if (linkRewarded) 'linkRewarded': true,
    'ore': {for (final e in ore.entries) e.key.name: e.value},
    'shards': shards,
    'stars': stars,
    if (manualOpen) 'manualOpen': true,
    'unlocked': unlocked.toList()..sort(),
    'tiers': tiers,
    'granted': granted.toList()..sort(),
    'xp': xp,
    'kamXp': kamXp,
    'bond': {
      for (final e in bond.entries)
        e.key: [double.parse(e.value.$1.toStringAsFixed(3)), e.value.$2],
    },
    'health': {
      for (final e in health.entries) e.key: [e.value.$1, e.value.$2],
    },
    'chests': {for (final e in chests.entries) e.key.name: e.value},
    'chestChoice': chestChoice,
    'toz': {'copies': tozCopies, 'equipped': tozEquipped},
    'story': {
      'done': storyDone,
      'loot': storyLooted,
      'lootV': storyLootV,
      'doubled': storyDoubled,
      'side': side,
    },
    'research': research.toList()..sort(),
    'shelf': {'day': shelfDay, 'bought': shelfBought},
    if (EconomyRules.crystalShopOpen) 'shop': true,
    'arena': arena.toJson(),
    'teams': teams,
    'settings': settings,
    'stickers': stickers.toList()..sort(),
    'look': {
      'owned': looks.toList()..sort(),
      for (final e in worn.entries) e.key.name: e.value,
    },
    'invites': inviteClaimed.toList()..sort(),
    'worlds': {'week': worldWeek, 'floors': worldFloors, 'best': worldBest},
    if (event.id.isNotEmpty) 'event': event.toJson(),
  };

  static HeroElement? _element(String name) {
    for (final e in HeroElement.values) {
      if (e.name == name) return e;
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Okuma

  int oreOf(HeroElement e) => ore[e] ?? 0;
  int shardsOf(String id) => shards[id] ?? 0;
  int starsOf(String id) => stars[id] ?? 0;
  int promotedOf(String id) => tiers[id] ?? 1;
  int xpOf(String id) => xp[id] ?? 0;
  int levelOf(String id) => levelForXp(xpOf(id));
  int get kamLevel => kamLevelForXp(kamXp);

  bool canAfford({int akce = 0, Map<HeroElement, int> ore = const {}}) =>
      this.akce >= akce && ore.entries.every((e) => oreOf(e.key) >= e.value);

  int sideDone(String sideId) => side[sideId] ?? 0;

  /// Sıradaki bölümün koşulu; hepsi bittiyse ya da sıradaki yazılmadıysa
  /// null.
  SideGate? nextGate(SideStoryDef s) => s.gates.elementAtOrNull(sideDone(s.id));

  /// Sıradaki bölüm açık mı. Yazılmamış bölüm açılmaz.
  SideStoryState sideState(SideStoryDef s) {
    if (sideDone(s.id) >= s.episodes) return SideStoryState.done;
    final g = nextGate(s);
    if (g == null || g.anchorIndex < 0 || storyDone <= g.anchorIndex) {
      return SideStoryState.hidden;
    }
    if (g.after case (final o, final n)? when sideDone(o) < n) {
      return SideStoryState.hidden;
    }
    return SideStoryState.open;
  }

  /// Açık ve yazılmış ama ana hikaye kapalı bir yayda mı
  /// ([sideStoriesPaused]).
  bool sideLocked(SideStoryDef s) =>
      sideState(s) == SideStoryState.open &&
      sideStoriesPaused(storyDone, away: nextGate(s)!.away);

  /// Sıradaki bölümü şimdi oynanabilir mi.
  bool sidePlayable(SideStoryDef s) =>
      sideState(s) == SideStoryState.open && !sideLocked(s);

  /// Savaşın geçtiği bölüm henüz geçilmemiş mi (gelişim yalnız o zaman
  /// kazanılır).
  bool firstPlay(String chapterId) {
    final i = storyChapterIds.indexOf(chapterId);
    if (i >= 0) return storyDone <= i;
    return sideStoryDefs.any(
      (s) => s.episodeId(sideDone(s.id)) == chapterId && sidePlayable(s),
    );
  }

  /// Kahramana sahip mi: verilmiş, 10 parçayla açılmış ya da (eski
  /// paketlerde) yan hikayesi bitmiş (Murat 18-19 Ara).
  bool owns(String id) {
    if (granted.contains(id) || unlocked.contains(id)) return true;
    return !manualOpen && _sideFinished(id);
  }

  bool _sideFinished(String id) => sideStoryDefs.any(
    (s) => s.id == id && sideState(s) == SideStoryState.done,
  );

  /// Oyuncu kahramanı şimdi açabilir mi: hikaye şartı ve 10 parça tamam
  /// (yan hikayesini sonuna dek oynayanda parça aranmaz).
  bool canOpen(String id) =>
      !owns(id) &&
      storyAllows(id, 1) &&
      (shardsOf(id) >= EconomyRules.unlockShards || _sideFinished(id));

  /// Kahraman oyuncuyu bekliyor mu: açılabilir ya da kademesi atlanabilir.
  bool heroReady(String id) => owns(id) ? canPromote(id) : canOpen(id);

  /// Kahramanlar sekmesindeki rozetin sayısı.
  int get readyHeroCount => coreHeroes.where((h) => heroReady(h.id)).length;

  /// Kahraman listede tanınır mı (Murat 24 Ara): sahip olunan, açılabilen,
  /// hikayede ekibe katılmış ya da yan hikayesi açılmış kahraman. Ötekiler
  /// karanlık siluet olarak durur.
  bool revealed(String id) {
    if (owns(id) || storyAllows(id, 1)) return true;
    final s = readySideStoryOf(id);
    return s != null &&
        (sideDone(id) > 0 || sideState(s) != SideStoryState.hidden);
  }

  int bonusStarsOf(String id) =>
      EconomyRules.bonusStars(starsOf(id), ownedTier(id));

  /// Koşulları (yıldız + kahraman seviyesi + kam kapısı) dolan en yüksek
  /// kademe.
  int eligibleTier(String id) => ownedTierFor(
    heroLevel: levelOf(id),
    kamLevel: kamLevel,
    stars: starsOf(id),
  );

  /// Sahip olunan kademe: koşullar dolunca "Kademe atlat" ile çıkılır.
  int ownedTier(String id) => eligibleTier(id).clamp(1, promotedOf(id));

  bool canPromote(String id) =>
      promotedOf(id) < eligibleTier(id) && storyAllows(id, promotedOf(id) + 1);

  /// [tier]. kademenin hikaye şartı (Murat 24 Ara): yan hikayenin
  /// 1. bölümü kahramanı, 2. bölümü 2. kademeyi, 3. bölümü 3. kademeyi açar.
  /// Ana hikayede ekibe katılan kahramanı katıldığı bölüm açar. Yan hikayesi
  /// oyunda olmayan kahraman açılmaz. Şart yalnız yeni açılış ve yeni kademede
  /// aranır; oyuncunun açtığı kahraman ve atladığı kademe geri alınmaz.
  bool storyAllows(String id, int tier) {
    if (tier == 1) {
      final join = joinChapterOf(id);
      if (join != null) return storyDone > storyChapterIds.indexOf(join);
    }
    return readySideStoryOf(id) != null && sideDone(id) >= tier;
  }

  /// Şu anki uyum (götürülmediği günlerin kaybı işlenmiş).
  double bondOf(String id, int now) {
    final r = bond[id];
    if (r == null) return BondRules.start;
    final days = max(0, now - r.$2) / Duration.millisecondsPerDay;
    if (days <= 0) return r.$1;
    return applyBondDelta(
      r.$1,
      -BondRules.idleLossPerDay * days,
      temperamentOf(id),
    );
  }

  // Töz

  int tozCopiesOf(String recipe) => tozCopies[recipe] ?? 0;

  int tozEquippedCount(String recipe) =>
      tozEquipped.values.where((l) => l.contains(recipe)).length;

  int tozFreeOf(String recipe) =>
      tozCopiesOf(recipe) - tozEquippedCount(recipe);

  List<GearRecipe> tozOn(String heroId) => [
    for (final id in tozEquipped[heroId] ?? const <String>[])
      if (gearById[id] case final r?) r,
  ];

  /// Yuva sayısı içinde kalan, tarifi açık (etkin) Töz'ler.
  List<GearRecipe> tozActiveOn(String heroId, int ownedTier) => tozOn(
    heroId,
  ).where((r) => recipeOpen(r.id)).take(tozSlotsFor(ownedTier)).toList();

  // Hayat Ağacı

  /// Ana hikaye bitti mi (ağaç ve Töz bununla açılır).
  bool get storyComplete => storyDone >= storyChapterIds.length;

  ResearchEffects get researchFx => ResearchEffects(research);

  /// Tarif Hayat Ağacı'nda açıldı mı.
  bool recipeOpen(String recipe) {
    final node = recipeResearch[recipe];
    return storyComplete && node != null && research.contains(node);
  }

  /// Araştırmayla hızlanan can dolumu (can/sn).
  double get regenPerSecond =>
      HealthRules.regenPerSecond * (1 + researchFx.regen);

  /// Araştırmayla düşen Pazar takas bedeli.
  double get tradeFee => TradeRules.feeWith(researchFx.feeCut);

  ResearchBlock? researchBlock(ResearchNode n) {
    final fx = researchFx;
    final rule = fx.ruleBlock(n, storyDone: storyComplete);
    if (rule != null) return rule;
    final (a, o) = fx.costOf(n);
    if (akce < a) return ResearchBlock.akce;
    if (!canAfford(ore: o)) return ResearchBlock.ore;
    return null;
  }

  /// Bir Hayat Ağacı düğümünü alır; anında biter.
  void doResearch(String id, int now) {
    final n = researchById[id];
    _need(n != null, 'bad_research');
    final block = researchBlock(n!);
    if (block != null) throw GameRuleError('research_${block.name}');
    final (a, o) = researchFx.costOf(n);
    // Dolum hızı değişecekse kayıtlar eski hızla bugüne taşınır.
    if (n.regen > 0) _settleHealth(now);
    spend(akce: a, ore: o);
    research.add(id);
  }

  void _settleHealth(int now) {
    for (final e in health.entries.toList()) {
      if (now < e.value.$2) continue;
      final def = coreHeroById[e.key];
      if (def == null) continue;
      health[e.key] = (hpOf(e.key, maxHp(def, now), now), now);
    }
  }

  // Statlar ve can

  /// Seviye, uyum ve takılı Töz'ler (saldırı/can) dahil 1. kademe statları.
  /// Hayat Ağacı saldırı/savunması da dahil.
  Stats baseStats(HeroDef def, int now, {int? tier}) => researchFx.apply(
    def,
    applyGearStats(
      def.baseStats
          .scaled(levelStatFactor(levelOf(def.id)))
          .scaled(bondStatFactor(bondOf(def.id, now))),
      tozActiveOn(def.id, tier ?? ownedTier(def.id)),
    ),
  );

  int maxHp(HeroDef def, int now) => baseStats(def, now).hp;

  /// [maxHp] üstünden şu anki can.
  int hpOf(String id, int maxHp, int now) {
    final r = health[id];
    if (r == null) return maxHp;
    if (now < r.$2) return 0; // diriliş bekleniyor
    final regen = (now - r.$2) / 1000 * regenPerSecond;
    return min(maxHp, r.$1 + regen.floor());
  }

  double hpRatio(HeroDef def, int now) {
    final m = maxHp(def, now);
    return m <= 0 ? 1 : hpOf(def.id, m, now) / m;
  }

  int missingHp(HeroDef def, int now) {
    final m = maxHp(def, now);
    return m - hpOf(def.id, m, now);
  }

  /// Tam dolmasına kalan süre.
  Duration timeToFull(String id, int maxHp, int now) {
    final r = health[id];
    if (r == null) return Duration.zero;
    final missing = maxHp - hpOf(id, maxHp, now);
    if (missing <= 0) return Duration.zero;
    final wait = max(0, r.$2 - now);
    return Duration(
      milliseconds: wait + (missing / regenPerSecond * 1000).ceil(),
    );
  }

  /// Kahramanların kristalle doldurma bedeli (dolacak can kadar).
  int healCost(Iterable<HeroDef> heroes, int now) {
    var missing = 0;
    for (final h in heroes) {
      missing += missingHp(h, now);
    }
    return EconomyRules.crystalForHeal(missing, regenPerSecond: regenPerSecond);
  }

  /// Oyuncunun kahramanının savaş kurulumu.
  UnitSetup unitSetup(HeroDef def, int now) {
    final tier = ownedTier(def.id);
    return UnitSetup(
      def: def,
      ownedTier: tier,
      bonusStars: bonusStarsOf(def.id),
      baseStats: baseStats(def, now),
      // Motor en az 1 canla başlatır; 0 canlı kahraman seçimde engellenir.
      hpRatio: hpRatio(def, now),
      disobeyChance: disobeyChanceFor(bondOf(def.id, now)),
      gear: _withResearch(def, gearFor(tozActiveOn(def.id, tier))),
    );
  }

  TozGear _withResearch(HeroDef def, TozGear g) {
    final fx = researchFx;
    final crit = fx.critFor(def), heal = fx.siraHealFor(def);
    final up = fx.healBoostFor(def);
    if (crit == 0 && heal == 0 && up == 0) return g;
    return TozGear(
      siraHeal: g.siraHeal + heal,
      damageTaken: g.damageTaken,
      critBonus: g.critBonus + crit,
      evade: g.evade,
      healBoost: g.healBoost + up,
      manual: g.manual,
    );
  }

  /// Kahraman başına savaş gücü (geçici formül; hero_catalog ile aynı).
  int heroPower(HeroDef def, int now) {
    final tier = ownedTier(def.id);
    final s = researchFx
        .apply(def, def.baseStats)
        .scaled(
          levelStatFactor(levelOf(def.id)) *
              bondStatFactor(bondOf(def.id, now)),
        )
        .scaled(Rules.tierStatFactor(tier, bonusStars: bonusStarsOf(def.id)));
    final abilities =
        (def.passive != null ? 1 : 0) +
        (tier >= 2 ? 1 : 0) +
        (tier >= 3 ? 1 : 0);
    return (s.hp / 10 + s.attack * 2 + s.defense * 300 + abilities * 5000)
        .round();
  }

  /// Hesabın savaş gücü: kam seviyesi + yalnız sahip olunan kahramanlar.
  int warPower(int now) {
    var total = kamLevel * kamPowerPerLevel;
    for (final h in coreHeroes) {
      if (owns(h.id)) total += heroPower(h, now);
    }
    return total;
  }

  /// Kam seviyesi başına hesap gücüne eklenen puan.
  static const kamPowerPerLevel = 10000;

  // ---------------------------------------------------------------------
  // Değişiklikler (yalnız sunucu çağırır; kurala takılırsa GameRuleError)

  void _need(bool ok, String code) {
    if (!ok) throw GameRuleError(code);
  }

  void addOre(Map<HeroElement, int> add) {
    for (final e in add.entries) {
      ore[e.key] = oreOf(e.key) + e.value;
    }
  }

  void spend({int akce = 0, Map<HeroElement, int> ore = const {}}) {
    _need(akce >= 0 && ore.values.every((v) => v >= 0), 'bad_amount');
    _need(canAfford(akce: akce, ore: ore), 'not_enough');
    this.akce -= akce;
    for (final e in ore.entries) {
      this.ore[e.key] = oreOf(e.key) - e.value;
    }
  }

  /// Parça ekler. Sahip olunmayan kahramanın parçaları oyuncu açana dek
  /// birikir; kendiliğinden açılanlar ([normalize]) döner.
  Set<String> addShards(Map<String, int> add) {
    final opened = <String>{};
    for (final e in add.entries) {
      if (e.value <= 0 || !coreHeroById.containsKey(e.key)) continue;
      shards[e.key] = shardsOf(e.key) + e.value;
    }
    opened.addAll(normalize());
    return opened;
  }

  /// İstemcinin "Aç" düğmesi olup olmadığını işler. İlk geçişte eski kuralla
  /// kazanılmış kahramanlar son kez kendiliğinden açılır ki kimse
  /// kahramanını yitirmesin.
  void setManualOpen(bool manual) {
    if (manual && !manualOpen) {
      normalize();
      unlocked.addAll([
        for (final h in coreHeroes)
          if (owns(h.id) && !granted.contains(h.id)) h.id,
      ]);
    }
    manualOpen = manual;
  }

  /// Oyuncu şartları dolan kahramanı açar; 10 parçası harcanır.
  void openHero(String id) {
    // Çift dokunuşta ikinci istek hata vermesin.
    if (owns(id)) return;
    _need(canOpen(id), 'cannot_open');
    shards[id] = max(0, shardsOf(id) - EconomyRules.unlockShards);
    unlocked.add(id);
  }

  /// Bekleyen hikaye ganimetini verir ve kendiliğinden açılan kahramanları
  /// açar: Önsöz'de katılanlar ([autoJoinChapter]) her zaman, ötekiler
  /// yalnız eski paketlerde ([manualOpen] kapalı). Her eylemden önce sunucu
  /// çağırır.
  Set<String> normalize() {
    _settleStoryLoot();
    final opened = <String>{};
    for (final h in coreHeroes) {
      if (manualOpen && joinChapterOf(h.id) != autoJoinChapter) continue;
      final n = shardsOf(h.id);
      if (n >= EconomyRules.unlockShards &&
          !owns(h.id) &&
          storyAllows(h.id, 1)) {
        shards[h.id] = n - EconomyRules.unlockShards;
        unlocked.add(h.id);
        opened.add(h.id);
      }
    }
    // Ekibe katılan kahraman her durumda oyuncunundur (ganimeti eski
    // tabloyla almış ya da parçasını takas etmiş olsa bile).
    for (final id in storyChapterIds.take(storyDone)) {
      if (manualOpen && id != autoJoinChapter) continue;
      for (final h in chapterJoins[id] ?? const <String>[]) {
        if (!owns(h)) {
          unlocked.add(h);
          opened.add(h);
        }
      }
    }
    return opened;
  }

  /// Ganimet gelmeden (22 Ara öncesi) bitirilmiş bölümlerin parça ve
  /// cevherini bir kez verir; akçeleri o gün verilmişti. Eski tabloyla ödül
  /// almış bölümlerin eksik parçası da bir kez eklenir.
  void _settleStoryLoot() {
    if (storyLootV < 2) {
      void add(String h, int n) => shards[h] = shardsOf(h) + n;
      for (final id in storyChapterIds.take(storyLooted)) {
        for (final h in chapterMeetsAdded2[id] ?? const <String>[]) {
          add(h, 1);
        }
      }
      for (final s in sideStoryDefs) {
        final n = sideDone(s.id);
        if (n > 0) {
          add(s.id, n * (EconomyRules.sideStoryShards - sideStoryShards1));
        }
      }
    }
    storyLootV = storyLootVersion;
    while (storyLooted < storyDone) {
      final loot = chapterLoot[storyChapterIds[storyLooted++]]!;
      for (final e in loot.shards.entries) {
        shards[e.key] = shardsOf(e.key) + e.value;
      }
      addOre(loot.ore);
    }
  }

  StarBlock? starBlock(String id) {
    final next = starsOf(id) + 1;
    if (next > EconomyRules.maxStars) return StarBlock.maxed;
    if (ownedTier(id) < EconomyRules.tierNeededForStar(next)) {
      return StarBlock.tierLocked;
    }
    if (shardsOf(id) < EconomyRules.starShardCost(next)) {
      return StarBlock.shards;
    }
    if (akce < EconomyRules.starAkceCost(next)) return StarBlock.akce;
    return null;
  }

  /// Sonraki yıldızı parça + akçe harcayarak doldurur.
  void fillStar(String id) {
    _need(owns(id), 'not_owned');
    final block = starBlock(id);
    if (block != null) throw GameRuleError('star_${block.name}');
    final next = starsOf(id) + 1;
    akce -= EconomyRules.starAkceCost(next);
    shards[id] = shardsOf(id) - EconomyRules.starShardCost(next);
    stars[id] = next;
  }

  void promote(String id) {
    _need(owns(id) && canPromote(id), 'cannot_promote');
    tiers[id] = (promotedOf(id) + 1).clamp(1, 3);
  }

  void craftToz(String recipe) {
    final r = gearById[recipe];
    _need(r != null, 'bad_recipe');
    _need(recipeOpen(recipe), 'recipe_locked');
    spend(akce: r!.akce, ore: r.ore);
    tozCopies[recipe] = tozCopiesOf(recipe) + 1;
  }

  bool canEquipToz(HeroDef hero, GearRecipe r) {
    final on = tozEquipped[hero.id] ?? const <String>[];
    return owns(hero.id) &&
        recipeOpen(r.id) &&
        r.fits(hero) &&
        on.length < tozSlotsFor(ownedTier(hero.id)) &&
        !on.contains(r.id) &&
        tozFreeOf(r.id) > 0;
  }

  void equipToz(String heroId, String recipe) {
    final h = coreHeroById[heroId];
    final r = gearById[recipe];
    _need(h != null && r != null && canEquipToz(h, r), 'cannot_equip');
    (tozEquipped[heroId] ??= []).add(recipe);
  }

  void unequipToz(String heroId, String recipe) {
    final on = tozEquipped[heroId];
    if (on == null || !on.remove(recipe)) return;
    if (on.isEmpty) tozEquipped.remove(heroId);
  }

  int chestsOf(ChestKind k) => chests[k] ?? 0;
  int get chestTotal => chests.values.fold(0, (a, b) => a + b);

  int ownedOf(TradeItem i) => switch (i.kind) {
    TradeKind.akce => akce,
    TradeKind.ore => oreOf(i.element!),
    TradeKind.shard => shardsOf(i.heroId!),
    TradeKind.crystal => crystals,
    TradeKind.chest => chestsOf(i.chest!),
  };

  /// [give]'den [giveN] verip [take]'ten [takeN] alır. Açılan kahramanlar
  /// döner.
  Set<String> exchange(TradeItem give, int giveN, TradeItem take, int takeN) {
    _need(giveN >= 0 && takeN >= 0, 'bad_amount');
    _need(ownedOf(give) >= giveN, 'not_enough');
    // Sandık bedel olarak verilmez; kristal yalnız satın almayla gelir.
    _need(give.kind != TradeKind.chest || giveN == 0, 'bad_item');
    _need(take.kind != TradeKind.crystal, 'bad_item');
    switch (give.kind) {
      case TradeKind.akce:
        akce -= giveN;
      case TradeKind.ore:
        ore[give.element!] = oreOf(give.element!) - giveN;
      case TradeKind.shard:
        shards[give.heroId!] = shardsOf(give.heroId!) - giveN;
      case TradeKind.crystal:
        crystals -= giveN;
      case TradeKind.chest:
        break;
    }
    switch (take.kind) {
      case TradeKind.akce:
        akce += takeN;
      case TradeKind.ore:
        addOre({take.element!: takeN});
      case TradeKind.shard:
        return addShards({take.heroId!: takeN});
      case TradeKind.chest:
        chests[take.chest!] = chestsOf(take.chest!) + takeN;
      case TradeKind.crystal:
        break;
    }
    return const {};
  }

  /// Pazar takası: oyuncu alacağı miktarı seçer, bedeli kural hesaplar.
  Set<String> trade(TradeItem give, TradeItem take, int amount) {
    _need(give != take, 'same');
    _need(give.tradable && take.tradable, 'bad_item');
    _need(amount > 0, 'nothing');
    return exchange(
      give,
      TradeRules.costFor(give, take, amount, fee: tradeFee),
      take,
      amount,
    );
  }

  void _rollShelfDay(int now) {
    final d = ShelfRules.dayOf(now);
    if (d == shelfDay) return;
    shelfDay = d;
    shelfBought.clear();
  }

  int shelfLeft(ShelfOffer o, int now) {
    final day = ShelfRules.dayOf(now);
    final bought = day == shelfDay ? (shelfBought[o.id] ?? 0) : 0;
    return max(0, o.limit - bought);
  }

  Set<String> buyShelf(String offerId, int now) {
    _rollShelfDay(now);
    final o = shelfOffers(now).where((o) => o.id == offerId).firstOrNull;
    _need(o != null, 'bad_offer');
    _need(shelfLeft(o!, now) > 0, 'sold_out');
    final opened = exchange(o.price, o.priceAmount, o.item, o.amount);
    shelfBought[o.id] = (shelfBought[o.id] ?? 0) + 1;
    return opened;
  }

  static const _refresh = 'refresh';

  /// Bugün kristalle yapılmış raf yenilemesi.
  int _refreshed(int now) =>
      ShelfRules.dayOf(now) == shelfDay ? (shelfBought[_refresh] ?? 0) : 0;

  /// Oyuncunun şu anki rafları.
  List<ShelfOffer> shelfOffers(int now) =>
      ShelfRules.offersFor(ShelfRules.dayOf(now), refresh: _refreshed(now));

  /// Rafları kristalle yeniler: kahraman, cevher, takas ve kese rafları
  /// değişir, hakları baştan başlar. Sandıkların hakkı değişmez. Sınırı yok.
  void refreshShelves(int now) {
    _rollShelfDay(now);
    _need(crystals >= EconomyRules.crystalShelfRefresh, 'not_enough');
    crystals -= EconomyRules.crystalShelfRefresh;
    for (final o in shelfOffers(now)) {
      if (ShelfRules.rotates(o.id)) shelfBought.remove(o.id);
    }
    for (final k in PouchKind.values) {
      shelfBought.remove(_pouchKey(k));
    }
    shelfBought[_refresh] = (shelfBought[_refresh] ?? 0) + 1;
  }

  static String _pouchKey(PouchKind k) => 'pouch_${k.name}';

  /// Raftaki keseler: karışık sıradan, içinde tanınan kahraman olan ilk
  /// birkaçı.
  List<PouchKind> shelfPouches(int now) =>
      ShelfRules.pouchOrder(ShelfRules.dayOf(now), refresh: _refreshed(now))
          .where((k) => pouchHeroes(k).isNotEmpty)
          .take(EconomyRules.shelfPouches)
          .toList();

  /// Keseden seçilebilen kahramanlar (siluet olanlar çıkmaz).
  Iterable<HeroDef> pouchHeroes(PouchKind k) =>
      coreHeroes.where((h) => k.allows(h) && revealed(h.id));

  /// Raftaki her kese bir kez alınır; yenilenince yenileri gelir.
  bool pouchSold(PouchKind k, int now) =>
      ShelfRules.dayOf(now) == shelfDay && (shelfBought[_pouchKey(k)] ?? 0) > 0;

  Set<String> buyPouch(PouchKind k, HeroDef h, int now) {
    _rollShelfDay(now);
    _need(shelfPouches(now).contains(k), 'bad_offer');
    _need(k.allows(h) && revealed(h.id), 'bad_hero');
    _need(!pouchSold(k, now), 'sold_out');
    _need(crystals >= EconomyRules.crystalPouch, 'not_enough');
    crystals -= EconomyRules.crystalPouch;
    shelfBought[_pouchKey(k)] = 1;
    return addShards({h.id: k.shardsOf(h)});
  }

  static final List<HeroDef> _shopOrder = [...coreHeroes]..shuffle(Random(29));

  /// Mağazada günün kahramanları: tanınanlar her gün üçer kayar, hepsi
  /// sırayla gelir.
  List<HeroDef> shopHeroes(int now) {
    final known = [
      for (final h in _shopOrder)
        if (revealed(h.id)) h,
    ];
    const n = EconomyRules.shopHeroes;
    final from = known.isEmpty ? 0 : ShelfRules.dayNumber(now) * n;
    return [
      for (var i = 0; i < min(n, known.length); i++)
        known[(from + i) % known.length],
    ];
  }

  static String _shopKey(HeroDef h) => 'shop_${h.id}';

  bool shopSold(HeroDef h, int now) =>
      ShelfRules.dayOf(now) == shelfDay && (shelfBought[_shopKey(h)] ?? 0) > 0;

  /// Günün kahramanının parça paketi: kahraman başına günde bir.
  Set<String> buyShopPack(HeroDef h, int now) {
    _need(EconomyRules.crystalShopOpen, 'closed');
    _rollShelfDay(now);
    _need(shopHeroes(now).contains(h), 'bad_offer');
    _need(!shopSold(h, now), 'sold_out');
    _need(crystals >= EconomyRules.shopPackPrice, 'not_enough');
    crystals -= EconomyRules.shopPackPrice;
    shelfBought[_shopKey(h)] = 1;
    return addShards({h.id: ShelfRules.shopShardsOf(h)});
  }

  /// Kahraman tecrübesi: sahip olunan, son seviyede olmayan kahramana.
  void buyXp(XpPack p, HeroDef h) {
    _need(EconomyRules.crystalShopOpen, 'closed');
    _need(owns(h.id), 'bad_hero');
    _need(levelOf(h.id) < XpRules.maxLevel, 'max_level');
    _need(crystals >= p.price, 'not_enough');
    crystals -= p.price;
    xp[h.id] = min(xpOf(h.id) + p.xp, xpForLevel(XpRules.maxLevel));
  }

  static const _adChest = 'adChest';

  /// Bugün reklamla alınabilecek günlük sandık.
  int adChestLeft(int now) => ShelfRules.dayOf(now) == shelfDay
      ? max(0, EconomyRules.adChestsPerDay - (shelfBought[_adChest] ?? 0))
      : EconomyRules.adChestsPerDay;

  /// Ödüllü reklamın sandığı. Reklamın izlendiğini telefon bildirir;
  /// kötüye kullanımı günlük sınır tutar.
  void takeAdChest(int now) {
    _rollShelfDay(now);
    _need(adChestLeft(now) > 0, 'sold_out');
    shelfBought[_adChest] = (shelfBought[_adChest] ?? 0) + 1;
    chests[ChestKind.daily] = chestsOf(ChestKind.daily) + 1;
  }

  /// Bir sandık açar: akçe, rastgele parça ve cevher hemen verilir;
  /// seçmeli parçalar oyuncu seçince ([chooseChestShards]).
  ChestReward openChest(ChestKind k, Random rng) {
    _need(chestsOf(k) > 0, 'no_chest');
    chests[k] = chestsOf(k) - 1;
    if (chests[k] == 0) chests.remove(k);
    final r = rollChest(k, rng, coreHeroes);
    akce += r.akce;
    addOre(r.ore);
    final opened = addShards(r.shards);
    chestChoice += r.choiceShards;
    return ChestReward(
      kind: r.kind,
      akce: r.akce,
      shards: r.shards,
      ore: r.ore,
      choiceShards: r.choiceShards,
      opened: opened,
    );
  }

  /// Bekleyen seçmeli parçaları seçilen kahramana verir.
  Set<String> chooseChestShards(String heroId) {
    _need(coreHeroById.containsKey(heroId), 'bad_hero');
    _need(chestChoice > 0, 'no_choice');
    final n = chestChoice;
    chestChoice = 0;
    return addShards({heroId: n});
  }

  /// Kristalle verilen kahramanların canını doldurur.
  int healWithCrystals(Iterable<HeroDef> heroes, int now) {
    final cost = healCost(heroes, now);
    _need(crystals >= cost, 'not_enough');
    crystals -= cost;
    for (final h in heroes) {
      health.remove(h.id);
    }
    return cost;
  }

  /// Hiç kaydı olmayan kahramanlar için uyum saati başlatılır.
  void ensureBond(Iterable<String> ids, int now) {
    for (final id in ids) {
      if (coreHeroById.containsKey(id))
        bond.putIfAbsent(id, () => (BondRules.start, now));
    }
  }

  /// Ana bölüm bitti: sıradaki bölümse ilerler ve ganimeti ([chapterLoot])
  /// bir kez verilir; değilse null.
  ChapterReward? finishChapter(int index) {
    _need(index >= 0 && index < storyChapterIds.length, 'bad_chapter');
    if (index != storyDone) return null;
    _settleStoryLoot();
    storyDone = storyLooted = index + 1;
    final loot = chapterLoot[storyChapterIds[index]]!;
    akce += loot.akce;
    addOre(loot.ore);
    return ChapterReward(loot: loot, opened: addShards(loot.shards));
  }

  /// Ödüllü reklam: en son bitirilen bölümün ganimetini bir kez daha verir.
  /// Bölüm başına bir kez, sıradaki bölüm bitmeden (Murat 22 Ara).
  ChapterReward doubleChapter(int index) {
    _need(index >= 0 && index == storyDone - 1, 'bad_chapter');
    _need(storyDoubled < storyDone, 'doubled');
    storyDoubled = storyDone;
    final loot = chapterLoot[storyChapterIds[index]]!;
    akce += loot.akce;
    addOre(loot.ore);
    return ChapterReward(loot: loot, opened: addShards(loot.shards));
  }

  /// Yan hikaye bölümü bitti: kahramanının parçası, son bölümde akçe. Bölüm
  /// aynı zamanda hikaye şartıdır ([canOpen], [canPromote]).
  /// Bölüm zaten bitmişse null.
  ChapterReward? finishSideEpisode(String sideId, int episode) {
    final s = sideStoryDefs.where((s) => s.id == sideId).firstOrNull;
    _need(s != null, 'bad_side');
    if (episode >= 0 && episode < sideDone(s!.id)) return null;
    _need(sidePlayable(s!) && episode == sideDone(s.id), 'side_closed');
    _settleStoryLoot();
    side[s.id] = episode + 1;
    final loot = sideLoot(s, episode);
    akce += loot.akce;
    return ChapterReward(loot: loot, opened: addShards(loot.shards));
  }

  /// Çıkartma seti açık mı (varsayılan setler herkese açık).
  bool ownsStickerSet(String id) {
    final set = stickerSetById[id];
    if (set == null) return false;
    return set.unlock == StickerUnlock.varsayilan || stickers.contains(id);
  }

  /// Kristalle çıkartma seti alır.
  void buyStickerSet(String id) {
    final set = stickerSetById[id];
    _need(set != null && set.unlock == StickerUnlock.satin, 'bad_sticker');
    _need(!stickers.contains(id), 'owned');
    _need(crystals >= set!.price, 'not_enough');
    crystals -= set.price;
    stickers.add(id);
  }

  /// Etkinlik ödülü olarak seti verir (sunucu içi; istemci eylemi yok).
  /// Zaten varsa false.
  bool grantStickerSet(String id) {
    final set = stickerSetById[id];
    _need(set != null && set.unlock != StickerUnlock.varsayilan, 'bad_sticker');
    return stickers.add(id);
  }

  /// Kristalle çerçeve ya da unvan alır ve takar.
  void buyLook(String id) {
    final look = lookById[id];
    _need(look != null && look.price > 0, 'bad_look');
    _need(!looks.contains(id), 'owned');
    _need(crystals >= look!.price, 'not_enough');
    crystals -= look.price;
    looks.add(id);
    worn[look.kind] = id;
  }

  /// Takar; [id] null ise sade görünüşe döner.
  void wearLook(LookKind kind, String? id) {
    if (id == null) {
      worn.remove(kind);
      return;
    }
    _need(looks.contains(id) && lookById[id]?.kind == kind, 'bad_look');
    worn[kind] = id;
  }

  void setTeam(String kind, List<String> ids) {
    _need(kind.length <= 32 && ids.length <= 10, 'bad_team');
    teams[kind] = [
      for (final id in ids)
        if (coreHeroById.containsKey(id)) id,
    ];
  }

  void setSettings(Map<String, Object?> values) {
    for (final e in values.entries) {
      if (e.key.length > 40) continue;
      if (e.value == null) {
        settings.remove(e.key);
      } else {
        settings[e.key] = e.value;
      }
    }
  }

  // ---------------------------------------------------------------------
  // Savaş sonu

  /// Savaş sonu gelişim ve ganimet. [team]: oyuncunun takımı (yedek dahil).
  /// Yalnız oyuncunun kendi takımı işlenir. [growthOnly] (hikaye): XP ve
  /// uyum işlenir, can ve ganimet işlenmez. [xpFactor]: XP havuzunun katı. [fixedLoot]: başka yerde
  /// verilmiş ganimet (Üç Dünya bölümü), yalnız rapora yazılır.
  BattleRewards applyBattle({
    required List<BattleUnitResult> team,
    required bool won,
    required List<HeroElement> defeated,
    required bool pvp,
    required Random rng,
    required int now,
    bool growthOnly = false,
    double xpFactor = 1,
    (Loot, Set<String>)? fixedLoot,
  }) {
    final ids = [
      for (final u in team)
        if (coreHeroById.containsKey(u.heroId)) u.heroId,
    ];
    final units = [
      for (final u in team)
        if (coreHeroById.containsKey(u.heroId)) u,
    ];

    final levelBefore = {for (final id in ids) id: levelOf(id)};
    final tierBefore = {for (final id in ids) id: ownedTier(id)};
    final kamBefore = kamLevel;
    // Can oranı eski en çok cana göre; yeni seviyenin canına aynı oranla.
    final ratios = {
      for (final u in units)
        u.heroId: u.sacrificed
            ? 1 / max(1, maxHp(coreHeroById[u.heroId]!, now))
            : (u.alive ? u.hpRatio.clamp(0.0, 1.0) : 0.0),
    };

    // XP
    final pool = (teamXpPool(units.map((u) => u.score)) * xpFactor).round();
    final gains = allocateXp([
      for (final u in units)
        XpEntrant(heroId: u.heroId, score: u.score, level: levelOf(u.heroId)),
    ], pool: pool);
    final cap = xpForLevel(XpRules.maxLevel);
    for (final e in gains.entries) {
      xp[e.key] = min(xpOf(e.key) + e.value.total, cap);
    }
    final kamGain = kamGainFromPool(pool);
    kamXp += kamGain;

    // Uyum: sahaya çıkan +2, kazanınca +1; takımdaki herkesin saati sıfırlanır.
    final bondResult = <String, (int, int)>{};
    for (final u in units) {
      final before = bondOf(u.heroId, now);
      var delta = 0.0;
      if (u.fought) {
        delta += BondRules.fieldGain;
        if (won) delta += BondRules.winGain;
      }
      final after = applyBondDelta(before, delta, temperamentOf(u.heroId));
      bond[u.heroId] = (after, now);
      bondResult[u.heroId] = (before.floor(), after.floor());
    }

    // Can: kalan oranla çıkılır; ölen 1 sn sonra 2500 canla döner.
    for (final u in growthOnly ? const <BattleUnitResult>[] : units) {
      final m = maxHp(coreHeroById[u.heroId]!, now);
      final hp = (m * ratios[u.heroId]!).round();
      health[u.heroId] = hp <= 0
          ? (min(HealthRules.reviveHp, m), now + HealthRules.reviveDelayMs)
          : (hp, now);
    }

    // Ganimet
    final loot = growthOnly
        ? const Loot()
        : rollLoot(
            rng: rng,
            won: won,
            pool: coreHeroes,
            pvp: pvp,
            defeated: defeated,
            akceBonus: researchFx.akceBonus,
            oreBonus: researchFx.oreBonus,
          );
    akce += loot.akce;
    addOre(loot.ore);
    final opened = addShards(loot.shards);

    return BattleRewards(
      heroes: {
        for (final id in ids)
          id: HeroBattleResult(
            gain: gains[id]!,
            levelBefore: levelBefore[id]!,
            levelAfter: levelOf(id),
            tierBefore: tierBefore[id]!,
            tierAfter: ownedTier(id),
            bondBefore: bondResult[id]?.$1,
            bondAfter: bondResult[id]?.$2,
          ),
      },
      kamGain: kamGain,
      kamBefore: kamBefore,
      kamAfter: kamLevel,
      loot: fixedLoot?.$1 ?? loot,
      opened: fixedLoot?.$2 ?? opened,
    );
  }
}

/// Savaşın sonunda oyuncunun bir kahramanının durumu.
class BattleUnitResult {
  const BattleUnitResult({
    required this.heroId,
    required this.score,
    required this.fought,
    required this.alive,
    required this.hpRatio,
    this.sacrificed = false,
  });

  final String heroId;

  /// Katkı puanı.
  final double score;

  /// Sahaya çıktı mı (yedekte hiç girmeyen false).
  final bool fought;
  final bool alive;
  final double hpRatio;
  final bool sacrificed;

  factory BattleUnitResult.fromJson(Map<String, Object?> j) => BattleUnitResult(
    heroId: '${j['hero']}',
    score: (j['score'] as num?)?.toDouble() ?? 0,
    fought: j['fought'] == true,
    alive: j['alive'] == true,
    hpRatio: (j['hp'] as num?)?.toDouble() ?? 0,
    sacrificed: j['sacrificed'] == true,
  );

  Map<String, Object?> toJson() => {
    'hero': heroId,
    'score': score,
    'fought': fought,
    'alive': alive,
    'hp': hpRatio,
    'sacrificed': sacrificed,
  };
}

class HeroBattleResult {
  const HeroBattleResult({
    required this.gain,
    required this.levelBefore,
    required this.levelAfter,
    required this.tierBefore,
    required this.tierAfter,
    this.bondBefore,
    this.bondAfter,
  });

  final XpGain gain;
  final int levelBefore;
  final int levelAfter;
  final int tierBefore;
  final int tierAfter;
  final int? bondBefore;
  final int? bondAfter;

  Map<String, Object?> toJson() => {
    'xp': [gain.equal, gain.contribution, gain.catchUp],
    'level': [levelBefore, levelAfter],
    'tier': [tierBefore, tierAfter],
    'bond': [bondBefore, bondAfter],
  };

  factory HeroBattleResult.fromJson(Map<String, Object?> j) {
    List<Object?> l(String k) => j[k] as List? ?? const [0, 0];
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    final x = l('xp');
    return HeroBattleResult(
      gain: XpGain(equal: i(x[0]), contribution: i(x[1]), catchUp: i(x[2])),
      levelBefore: i(l('level')[0]),
      levelAfter: i(l('level')[1]),
      tierBefore: i(l('tier')[0]),
      tierAfter: i(l('tier')[1]),
      bondBefore: (l('bond')[0] as num?)?.toInt(),
      bondAfter: (l('bond')[1] as num?)?.toInt(),
    );
  }
}

class BattleRewards {
  const BattleRewards({
    required this.heroes,
    required this.kamGain,
    required this.kamBefore,
    required this.kamAfter,
    required this.loot,
    required this.opened,
  });

  final Map<String, HeroBattleResult> heroes;
  final int kamGain;
  final int kamBefore;
  final int kamAfter;
  final Loot loot;
  final Set<String> opened;

  Map<String, Object?> toJson() => {
    'heroes': {for (final e in heroes.entries) e.key: e.value.toJson()},
    'kam': [kamGain, kamBefore, kamAfter],
    'loot': {
      'akce': loot.akce,
      'shards': loot.shards,
      'ore': {for (final e in loot.ore.entries) e.key.name: e.value},
    },
    'opened': opened.toList(),
  };

  factory BattleRewards.fromJson(Map<String, Object?> j) {
    final k = j['kam'] as List;
    final l = j['loot'] as Map;
    return BattleRewards(
      heroes: {
        for (final e in (j['heroes'] as Map).entries)
          '${e.key}': HeroBattleResult.fromJson(
            Map<String, Object?>.from(e.value as Map),
          ),
      },
      kamGain: (k[0] as num).toInt(),
      kamBefore: (k[1] as num).toInt(),
      kamAfter: (k[2] as num).toInt(),
      loot: Loot(
        akce: (l['akce'] as num).toInt(),
        shards: {
          for (final e in (l['shards'] as Map).entries)
            '${e.key}': (e.value as num).toInt(),
        },
        ore: {
          for (final e in (l['ore'] as Map).entries)
            if (PlayerData._element('${e.key}') case final el?)
              el: (e.value as num).toInt(),
        },
      ),
      opened: {for (final s in j['opened'] as List) '$s'},
    );
  }
}
