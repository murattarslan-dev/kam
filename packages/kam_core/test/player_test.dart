import 'dart:convert';
import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// Kahramana sahip, verilen parçalı oyuncu.
PlayerData rich({Map<String, int> shards = const {}}) => PlayerData()
  ..akce = 1000000
  ..ore.addAll({for (final e in HeroElement.values) e: 500})
  ..shards.addAll(shards);

/// Hikayeyi bitirmiş, [nodes] araştırmalarını almış oyuncu.
PlayerData treeOpen(PlayerData d, [List<String> nodes = const []]) => d
  ..storyDone = storyChapterIds.length
  ..research.addAll(nodes);

void main() {
  test('yıldız bedelleri: 5×10, 5×20, 5×30 parça (toplam 300)', () {
    var total = 0;
    for (var s = 1; s <= EconomyRules.maxStars; s++) {
      total += EconomyRules.starShardCost(s);
    }
    expect(total, 300);
    expect(EconomyRules.starShardCost(5), 10);
    expect(EconomyRules.starShardCost(6), 20);
    expect(EconomyRules.starShardCost(11), 30);
  });

  test('kademe statı yıldızdan: 2. kademe +%20, 3. +%40, ek yıldız +%4', () {
    expect(Rules.tierStatFactor(1), 1);
    expect(Rules.tierStatFactor(2), closeTo(1.2, 1e-9));
    expect(Rules.tierStatFactor(3), closeTo(1.4, 1e-9));
    expect(Rules.tierStatFactor(3, bonusStars: 5), closeTo(1.6, 1e-9));
  });

  test('her dolan yıldız gücü hemen artırır (kademe atlamadan)', () {
    final d = PlayerData()..granted.add('bozkurt');
    final def = coreHeroById['bozkurt']!;
    final p0 = d.heroPower(def, 0);
    d.stars['bozkurt'] = 1;
    final p1 = d.heroPower(def, 0);
    d.stars['bozkurt'] = 3;
    final p3 = d.heroPower(def, 0);
    expect(p1, greaterThan(p0));
    expect(p3, greaterThan(p1));
    expect(d.bonusStarsOf('bozkurt'), 3);
    // Savaşta 1. kademe (sahip kademe) yıldızlı statla girer.
    final u = d.unitSetup(def, 0);
    expect(u.ownedTier, 1);
    expect(u.bonusStars, 3);
    // 2. kademeye çıkınca 2. kademe yolu kademenin kendisine geçer.
    d.stars['bozkurt'] = 7;
    d.xp['bozkurt'] = xpForLevel(20);
    d.kamXp = kamXpForLevel(20);
    d.tiers['bozkurt'] = 2;
    expect(d.bonusStarsOf('bozkurt'), 2);
  });

  test('kademe için yıldız + seviye + kam kapısı birlikte', () {
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 4), 1);
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 5), 2);
    expect(ownedTierFor(heroLevel: 19, kamLevel: 99, stars: 5), 1);
    expect(ownedTierFor(heroLevel: 50, kamLevel: 99, stars: 10), 3);
    expect(ownedTierFor(heroLevel: 49, kamLevel: 99, stars: 15), 2);
  });

  test('10 parça ve hikaye bölümü kahramanı açar, artan elde kalır', () {
    // Kambar 1.4'te ekibe katılır: parça önce dolsa da bekler.
    final d = PlayerData()..storyDone = storyChapterIds.indexOf('b1_4');
    expect(d.addShards({'kambar': 12}), isNot(contains('kambar')));
    expect(d.owns('kambar'), isFalse);
    expect(d.shardsOf('kambar'), 13); // 12 + 1.3'teki karşılaşma
    final r = d.finishChapter(d.storyDone)!;
    expect(r.opened, contains('kambar'));
    expect(d.shardsOf('kambar'), 13); // 13 + bölümün 10'u - 10
  });

  test('yan hikayesi bitmeyen kahraman parçayla açılmaz', () {
    final d = PlayerData()..storyDone = storyChapterIds.length;
    for (final h in coreHeroes) {
      expect(readySideStoryOf(h.id), isNotNull, reason: h.id);
      if (joinChapterOf(h.id) != null) continue;
      expect(d.addShards({h.id: 40}), isNot(contains(h.id)), reason: h.id);
      expect(d.owns(h.id), isFalse, reason: h.id);
      expect(d.shardsOf(h.id), greaterThanOrEqualTo(40), reason: h.id);
    }
  });

  test('yazılmış son bölümden ötesi bitirilemez', () {
    final d = PlayerData()..storyDone = storyChapterIds.length;
    for (final s in sideStoryDefs) {
      d.side[s.id] = s.written;
      expect(
        () => d.finishSideEpisode(s.id, s.written),
        throwsA(isA<GameRuleError>()),
        reason: s.id,
      );
    }
  });

  test('eskiden açılmış kahraman ve atlanmış kademe geri alınmaz', () {
    final d = PlayerData.fromJson({
      'unlocked': ['tepegoz'],
      'tiers': {'tepegoz': 2},
      'stars': {'tepegoz': 5},
      'xp': {'tepegoz': xpForLevel(20)},
      'kamXp': kamXpForLevel(20),
    })..normalize();
    expect(d.owns('tepegoz'), isTrue);
    expect(d.revealed('tepegoz'), isTrue);
    expect(d.ownedTier('tepegoz'), 2);
    expect(d.starBlock('tepegoz'), StarBlock.shards); // 6. yıldız yolu açık
  });

  test('başka yoldan gelen parçalar (Oba pazarı) sonraki eylemde açar', () {
    final out = handleAction(
      state: {
        'shards': {'tulpar': 12},
        'story': {'done': 4, 'loot': 4},
      },
      action: 'state',
      args: const {},
      now: 0,
      seed: 1,
    );
    expect(out.data.owns('tulpar'), isTrue);
    expect(out.data.shardsOf('tulpar'), 2);
    expect(out.result['opened'], contains('tulpar'));
  });

  group('kahramanı oyuncu açar (Murat 25 Ara)', () {
    final kambarAt = storyChapterIds.indexOf('b1_4');
    ActionOutcome act(
      Map<String, Object?>? state,
      String action, [
      Map<String, Object?> args = const {},
      bool manual = true,
    ]) => handleAction(
      state: state,
      action: action,
      args: {...args, if (manual) 'manualOpen': true},
      now: 0,
      seed: 1,
    );

    test('şart dolunca bekler, "hero_open" ile 10 parça harcar', () {
      final before = act(
        {
          'manualOpen': true,
          'unlocked': ['dagHani', 'tulpar', 'arcura'],
          'story': {'done': kambarAt, 'loot': kambarAt},
        },
        'chapter_done',
        {'index': kambarAt},
      );
      expect(before.result['opened'], isEmpty);
      final d = before.data;
      expect(d.owns('kambar'), isFalse);
      expect(d.canOpen('kambar'), isTrue);
      expect(d.heroReady('kambar'), isTrue);
      expect(d.revealed('kambar'), isTrue); // silüet açılamazdı
      final had = d.shardsOf('kambar');

      final after = act(d.toJson(), 'hero_open', {'hero': 'kambar'});
      expect(after.error, isNull);
      expect(after.data.owns('kambar'), isTrue);
      expect(after.data.shardsOf('kambar'), had - 10);
      expect(after.data.heroReady('kambar'), isFalse);
      final again = act(after.data.toJson(), 'hero_open', {'hero': 'kambar'});
      expect(again.error, isNull);
      expect(again.data.shardsOf('kambar'), had - 10);
    });

    test('şartı dolmayan açılmaz', () {
      for (final (hero, n) in [('kambar', 40), ('tepegoz', 40), ('huma', 9)]) {
        final out = act(
          {
            'manualOpen': true,
            'shards': {hero: n},
            'story': {'done': kambarAt, 'loot': kambarAt},
          },
          'hero_open',
          {'hero': hero},
        );
        expect(out.error, 'cannot_open', reason: hero);
        expect(out.data.owns(hero), isFalse);
      }
    });

    test("Önsöz'dekiler kendiliğinden açılır", () {
      final out = act(
        {
          'manualOpen': true,
          'story': {'done': 3, 'loot': 3},
        },
        'chapter_done',
        {'index': 3},
      );
      expect(out.result['opened'], unorderedEquals(['dagHani', 'tulpar']));
      expect(out.data.readyHeroCount, 0);
    });

    test('eski kuralla kazanılmışlar geçişte yitmez', () {
      final out = act({
        'shards': {'dagHani': 5},
        'story': {
          'done': kambarAt + 1,
          'loot': kambarAt + 1,
          'side': {'itbarak': 3},
        },
      }, 'state');
      for (final id in ['dagHani', 'tulpar', 'arcura', 'kambar', 'itbarak']) {
        expect(out.data.owns(id), isTrue, reason: id);
      }
      expect(out.data.readyHeroCount, 0);
    });

    test('eski pakette kendiliğinden açılır; Edge eylemi modu bozmaz', () {
      final state = {
        'manualOpen': true,
        'shards': {'kambar': 12},
        'story': {'done': kambarAt + 1, 'loot': kambarAt + 1, 'lootV': 2},
        'unlocked': ['dagHani', 'tulpar', 'arcura'],
      };
      final grant = act(state, 'iap_grant', {
        'product': crystalPacks.first.id,
        'quantity': 1,
      }, false);
      expect(grant.error, isNull);
      expect(grant.data.owns('kambar'), isFalse);
      expect(grant.data.manualOpen, isTrue);
      final old = act(state, 'state', const {}, false);
      expect(old.data.owns('kambar'), isTrue);
      expect(old.data.shardsOf('kambar'), 2);
    });

    test('kademesi atlanabilen kahraman hazır sayılır', () {
      final d = PlayerData()
        ..manualOpen = true
        ..storyDone = storyChapterIds.length
        ..storyLooted = storyChapterIds.length
        ..unlocked.add('itbarak')
        ..stars['itbarak'] = 5
        ..xp['itbarak'] = xpForLevel(20)
        ..kamXp = kamXpForLevel(20)
        ..side['itbarak'] = 1;
      expect(d.heroReady('itbarak'), isFalse);
      d.side['itbarak'] = 2;
      expect(d.heroReady('itbarak'), isTrue);
      d.promote('itbarak');
      expect(d.heroReady('itbarak'), isFalse);
    });
  });

  test('yıldız parça + akçe harcar, kademe yolu sırayla açılır', () {
    final d = rich(shards: {'bozkurt': 70});
    d
      ..granted.add('bozkurt')
      ..shards['bozkurt'] = 60;
    for (var i = 0; i < 5; i++) {
      d.fillStar('bozkurt');
    }
    expect(d.starsOf('bozkurt'), 5);
    expect(d.shardsOf('bozkurt'), 10);
    // 6. yıldız 3. kademe yolu: 2. kademe gerekir (seviye 20 + kam 20 de).
    expect(d.starBlock('bozkurt'), StarBlock.tierLocked);
    expect(() => d.fillStar('bozkurt'), throwsA(isA<GameRuleError>()));
    expect(
      d.akce,
      1000000 -
          [1, 2, 3, 4, 5].fold(0, (a, i) => a + EconomyRules.starAkceCost(i)),
    );
  });

  test('kademe koşullar dolunca düğmeyle atlanır', () {
    final d = PlayerData()
      ..granted.add('bozkurt')
      ..stars['bozkurt'] = 5;
    expect(d.canPromote('bozkurt'), isFalse); // seviye/kam 20 değil
    d.xp['bozkurt'] = xpForLevel(20);
    d.kamXp = kamXpForLevel(20);
    expect(d.eligibleTier('bozkurt'), 2);
    // Yan hikayenin 2. bölümü de gerekir; bugün oyunda değil.
    expect(d.canPromote('bozkurt'), isFalse);
    expect(() => d.promote('bozkurt'), throwsA(isA<GameRuleError>()));
  });

  test('parça rolü ağırlıkla seçilir: Önder nadir', () {
    final rng = Random(7);
    final byRole = <Role, int>{};
    const n = 20000;
    for (var i = 0; i < n; i++) {
      final h = pickShardHero(rng, coreHeroes)!;
      byRole[h.role] = (byRole[h.role] ?? 0) + 1;
    }
    expect(byRole[Role.onder]! / n, closeTo(0.10, 0.02));
    expect(byRole[Role.vurucu]! / n, closeTo(0.30, 0.03));
  });

  test('ganimet: galibiyet daha çok, cevher yenilenin elementinden', () {
    final win = rollLoot(
      rng: Random(1),
      won: true,
      pool: coreHeroes,
      defeated: [HeroElement.od, HeroElement.od, HeroElement.yel],
    );
    expect(win.shards.values.fold(0, (a, b) => a + b), EconomyRules.winShards);
    expect(win.akce, EconomyRules.winAkce);
    expect(win.ore.keys.toSet(), {HeroElement.od, HeroElement.yel});
    final loss = rollLoot(
      rng: Random(1),
      won: false,
      pool: coreHeroes,
      defeated: [HeroElement.od],
    );
    expect(loss.akce, EconomyRules.lossAkce);
    expect(loss.ore, isEmpty);
    final pvp = rollLoot(
      rng: Random(1),
      won: true,
      pool: coreHeroes,
      defeated: [HeroElement.od],
      pvp: true,
    );
    expect(pvp.akce, 150);
  });

  test('yıldız akçe bedelleri denge tablosuyla', () {
    int sum(int a, int b) => [
      for (var i = a; i <= b; i++) EconomyRules.starAkceCost(i),
    ].fold(0, (x, y) => x + y);
    expect(sum(1, 5), 2000);
    expect(sum(6, 10), 6000);
    expect(sum(11, 15), 15000);
  });

  test('kristalle can doldurma dolacak can kadar, kristal düşer', () {
    const bozkurt = Roster.bozkurt;
    final d = PlayerData()..crystals = 10;
    var t = 1000000;
    final m = d.maxHp(bozkurt, t);
    expect(d.healCost([bozkurt], t), 0);
    d.health['bozkurt'] = (m - 150000, t);
    expect(d.healCost([bozkurt], t), 1);
    d.health['bozkurt'] = (0, t);
    final full = EconomyRules.crystalForHeal(
      m,
      regenPerSecond: HealthRules.regenPerSecond,
    );
    expect(d.healCost([bozkurt], t), full);
    t += 60 * 1000;
    expect(d.healCost([bozkurt], t), lessThan(full));
    final cost = d.healWithCrystals([bozkurt], t);
    expect(d.crystals, 10 - cost);
    expect(d.hpOf('bozkurt', m, t), m);
  });

  test('görünüş: alınca takılır, etkinlik çerçevesi satılmaz', () {
    final bad = throwsA(isA<GameRuleError>());
    final d = PlayerData()..crystals = 150;
    d.buyLook('frame_geyik');
    d.buyLook('title_kurt');
    expect(d.crystals, 10);
    expect(d.worn, {
      LookKind.frame: 'frame_geyik',
      LookKind.title: 'title_kurt',
    });
    expect(() => d.buyLook('frame_geyik'), bad);
    expect(() => d.buyLook('frame_kece'), bad);
    d.crystals = 1000;
    expect(() => d.buyLook('frame_tamag'), bad);
    expect(() => d.wearLook(LookKind.frame, 'frame_kece'), bad);
    expect(() => d.wearLook(LookKind.frame, 'title_kurt'), bad);
    d.wearLook(LookKind.title, null);
    final back = PlayerData.fromJson(
      jsonDecode(jsonEncode(d.toJson())) as Map<String, Object?>,
    );
    expect(back.looks, {'frame_geyik', 'title_kurt'});
    expect(back.worn, {LookKind.frame: 'frame_geyik'});
  });

  test('savaş sonu: XP, kam, uyum, can ve ganimet sunucuda', () {
    final d = PlayerData()..granted.add('bozkurt');
    final r = d.applyBattle(
      team: const [
        BattleUnitResult(
          heroId: 'bozkurt',
          score: 3000,
          fought: true,
          alive: true,
          hpRatio: 0.5,
        ),
      ],
      won: true,
      defeated: [HeroElement.od],
      pvp: false,
      rng: Random(3),
      now: 1000,
    );
    expect(d.xpOf('bozkurt'), r.heroes['bozkurt']!.gain.total);
    expect(d.kamXp, r.kamGain);
    expect(r.heroes['bozkurt']!.bondAfter, 53);
    expect(d.akce, EconomyRules.winAkce);
    expect(d.oreOf(HeroElement.od), inInclusiveRange(1, 2));
    final m = d.maxHp(Roster.bozkurt, 1000);
    expect(d.hpOf('bozkurt', m, 1000), closeTo(m / 2, 2));
    // JSON üstünden aynı sonuç (sunucu yanıtı).
    final back = BattleRewards.fromJson(
      jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>,
    );
    expect(back.loot.akce, r.loot.akce);
    expect(back.heroes['bozkurt']!.levelAfter, r.heroes['bozkurt']!.levelAfter);
  });

  test('veri JSON üstünden aynen döner', () {
    final d = rich(shards: {'bozkurt': 3})
      ..crystals = 7
      ..stars['tepegoz'] = 2
      ..granted.add('tepegoz')
      ..bond['tepegoz'] = (61.5, 1234)
      ..health['tepegoz'] = (900, 5678)
      ..tozCopies['gear_gok_oku'] = 1
      ..tozEquipped['tulpar'] = ['gear_gok_oku']
      ..storyDone = 5
      ..side['bozkurt'] = 1
      ..teams['pvp'] = ['bozkurt']
      ..settings['locale'] = 'tr';
    final back = PlayerData.fromJson(
      jsonDecode(jsonEncode(d.toJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
  });

  group('takılan Töz', () {
    test('üretim bedeli düşer, yetmezse üretilmez', () {
      final d = treeOpen(PlayerData(), ['kok_od']);
      expect(
        () => d.craftToz('gear_koz_yuregi'),
        throwsA(isA<GameRuleError>()),
      );
      d.akce = 1500;
      d.ore[HeroElement.od] = 25;
      d.craftToz('gear_koz_yuregi');
      expect(d.tozCopiesOf('gear_koz_yuregi'), 1);
      expect(d.akce, 500);
      expect(d.oreOf(HeroElement.od), 5);
    });

    test('yalnız uyan ve sahip olunan kahramana, kademe kadar yuvaya', () {
      final d = treeOpen(rich(), ['kok_od']);
      final ates = coreHeroes.firstWhere((h) => h.element == HeroElement.od);
      final notOd = coreHeroes.firstWhere((h) => h.element != HeroElement.od);
      d.granted.addAll([ates.id, notOd.id]);
      d.craftToz('gear_koz_yuregi');
      final od = gearById['gear_koz_yuregi']!;
      expect(d.canEquipToz(notOd, od), isFalse);
      d.equipToz(ates.id, od.id);
      expect(d.canEquipToz(ates, od), isFalse);
      expect(d.tozFreeOf(od.id), 0);
      final s = applyGearStats(
        const Stats(hp: 1000, attack: 100, defense: 10),
        d.tozActiveOn(ates.id, 1),
      );
      expect(s.attack, 106);
      d.unequipToz(ates.id, od.id);
      expect(d.tozFreeOf(od.id), 1);
    });
  });

  group('Hayat Ağacı', () {
    test('30 düğüm: 10 kök, 10 gövde, 10 filiz; her tarifi bir düğüm açar', () {
      expect(researchNodes.length, 30);
      for (final p in ResearchPart.values) {
        expect(researchNodes.where((n) => n.part == p).length, 10);
      }
      for (final r in gearRecipes) {
        expect(recipeResearch[r.id], isNotNull, reason: r.id);
      }
    });

    test('hikaye bitmeden araştırma ve Töz yok', () {
      final d = rich()..research.add('kok_od');
      expect(d.recipeOpen('gear_koz_yuregi'), isFalse);
      expect(
        () => d.craftToz('gear_koz_yuregi'),
        throwsA(isA<GameRuleError>()),
      );
      final e = PlayerData()
        ..akce = 1000000
        ..ore.addAll({for (final e in HeroElement.values) e: 500});
      expect(() => e.doResearch('kok_od', 0), throwsA(isA<GameRuleError>()));
    });

    test('bedel daldan bağımsız artar; element kendi cevherini ister', () {
      final d = treeOpen(rich());
      d.doResearch('kok_od', 0);
      expect(d.akce, 1000000 - 500);
      expect(d.oreOf(HeroElement.od), 490);
      d.doResearch('govde_akce', 0);
      // k=1: 575 akçe, 11 cevher → her cevherden 2
      expect(d.akce, 1000000 - 500 - 575);
      expect(d.oreOf(HeroElement.sub), 498);
      expect(d.recipeOpen('gear_koz_yuregi'), isTrue);
    });

    test('sıra: önceki düğüm ve tepe için 6 düğüm', () {
      final d = treeOpen(rich());
      expect(
        () => d.doResearch('govde_can_2', 0),
        throwsA(isA<GameRuleError>()),
      );
      expect(() => d.doResearch('kok_ana', 0), throwsA(isA<GameRuleError>()));
      for (final e in HeroElement.values) {
        d.doResearch('kok_${e.name}', 0);
      }
      d.doResearch('kok_ana', 0);
      expect(() => d.doResearch('kok_ana', 0), throwsA(isA<GameRuleError>()));
    });

    test('araştırma bilgisi bedeli düşürür, Pazar bedeli en az %10', () {
      final d = treeOpen(rich(), ['govde_bilgi_1', 'govde_bilgi_2']);
      final (a, _) = d.researchFx.costOf(researchById['kok_od']!);
      expect(a, (EconomyRules.researchAkce(2) * 0.9).round());
      expect(d.tradeFee, closeTo(0.30, 1e-9));
      d.research.addAll(['govde_pazar_1', 'govde_pazar_2']);
      expect(d.tradeFee, closeTo(0.10, 1e-9));
    });

    test('kök saldırısı, filiz savunması ve iyileşmesi kuruluma işlenir', () {
      final od = coreHeroes.firstWhere((h) => h.element == HeroElement.od);
      final d = treeOpen(rich(), [
        'kok_od',
        'filiz_od',
        'filiz_${od.team.name}',
        'filiz_tepe',
      ])..granted.add(od.id);
      final plain = PlayerData()..granted.add(od.id);
      final a = d.baseStats(od, 0), b = plain.baseStats(od, 0);
      expect(a.attack, (b.attack * 1.04).round());
      expect(a.defense, (b.defense * 1.04).round());
      final g = d.unitSetup(od, 0).gear;
      expect(g.siraHeal, closeTo(0.02, 1e-9));
      expect(g.healBoost, closeTo(0.10, 1e-9));
    });

    test('can dolumu hızlanınca önceki dolum eski hızla sayılır', () {
      final h = coreHeroes.first;
      final d = treeOpen(rich())..granted.add(h.id);
      d.health[h.id] = (0, 0);
      d.doResearch('govde_can_1', 1000); // 1 sn: 2500 can
      expect(d.health[h.id]!.$1, 2500);
      expect(d.regenPerSecond, closeTo(3000, 1e-9));
    });

    test('Ata Yadigârı her kahramana uyar, 3 yuva', () {
      final d = treeOpen(rich(), ['govde_yadigar']);
      final h = coreHeroes.first;
      d.granted.add(h.id);
      d.craftToz('gear_ata_yadigari');
      expect(d.canEquipToz(h, gearById['gear_ata_yadigari']!), isTrue);
    });
  });

  group('Pazar', () {
    test('takas bedeli %30, akçe cevhere', () {
      final d = PlayerData()..akce = 1000;
      d.trade(const TradeItem.akce(), const TradeItem.ore(HeroElement.od), 10);
      expect(d.oreOf(HeroElement.od), 10);
      expect(d.akce, 1000 - (10 * 30 / 0.7 - 1e-9).ceil());
      expect(
        () => d.trade(
          const TradeItem.akce(),
          const TradeItem.ore(HeroElement.od),
          1000,
        ),
        throwsA(isA<GameRuleError>()),
      );
    });

    test('raflar günlük sınırlı, Türkiye gece yarısı yenilenir', () {
      final d = PlayerData()..akce = 100000;
      // 20 Ara 2026 20:00 UTC = 23:00 TR.
      final t = DateTime.utc(2026, 12, 20, 20).millisecondsSinceEpoch;
      final offer = ShelfRules.offersFor(
        ShelfRules.dayOf(t),
      ).firstWhere((o) => o.id == 'ore0');
      for (var i = 0; i < offer.limit; i++) {
        d.buyShelf('ore0', t);
      }
      expect(() => d.buyShelf('ore0', t), throwsA(isA<GameRuleError>()));
      // 21:30 UTC = ertesi gün 00:30 TR.
      final next = t + const Duration(minutes: 90).inMilliseconds;
      expect(ShelfRules.dayOf(next), isNot(ShelfRules.dayOf(t)));
      d.buyShelf('ore0', next);
    });

    test('raf yenileme: 20 kristal, sınırsız, sandık hakkı değişmez', () {
      final t = DateTime.utc(2026, 12, 29, 9).millisecondsSinceEpoch;
      final d = PlayerData()
        ..akce = 100000
        ..crystals = 200;
      final before = d.shelfOffers(t);
      d
        ..buyShelf('hero', t)
        ..buyShelf('chestValuable', t)
        ..refreshShelves(t);
      expect(d.crystals, 200 - 100 - 20);
      final after = d.shelfOffers(t);
      ShelfOffer of(List<ShelfOffer> l, String id) =>
          l.firstWhere((o) => o.id == id);
      for (final id in ['hero', 'ore0', 'ore1', 'oreHero']) {
        final old = {for (final o in before) o.item};
        expect(old, isNot(contains(of(after, id).item)), reason: id);
      }
      expect(d.shelfLeft(of(after, 'hero'), t), 5);
      expect(d.shelfLeft(of(after, 'chestValuable'), t), 0);
      d.buyShelf('hero', t);
      expect(d.shardsOf(of(after, 'hero').item.heroId!), 1);
      // Kayıttan dönünce de aynı raflar.
      final again = PlayerData.fromJson(d.toJson());
      expect(of(again.shelfOffers(t), 'hero').item, of(after, 'hero').item);
      // Kristal bitene kadar yenilenir; kahraman hemen ardından yinelenmez.
      var last = of(after, 'hero').item;
      while (d.crystals >= 20) {
        d.refreshShelves(t);
        final now = of(d.shelfOffers(t), 'hero').item;
        expect(now, isNot(last));
        last = now;
      }
      expect(() => d.refreshShelves(t), throwsA(isA<GameRuleError>()));
      // Çok yenilemede de raflar kurulur, art arda aynı kahraman gelmez.
      final day = ShelfRules.dayOf(t);
      Set<TradeItem> shards(int r) => {
        for (final o in ShelfRules.offersFor(day, refresh: r))
          if (o.item.kind == TradeKind.shard) o.item,
      };
      for (var r = 1; r < 60; r++) {
        expect(shards(r), hasLength(2));
        expect(shards(r).intersection(shards(r - 1)), isEmpty, reason: '$r');
      }
    });

    test('parça keseleri: rastgele üç, takım ve sınıf, siluet yok', () {
      final t = DateTime.utc(2026, 12, 29, 9).millisecondsSinceEpoch;
      final d = PlayerData()
        ..crystals = 100000
        ..storyDone = 5
        ..storyLooted = 5
        ..setManualOpen(true);
      final seen = <PouchKind>{};
      for (var r = 0; r < 40; r++) {
        final shelf = d.shelfPouches(t);
        expect(shelf.toSet(), hasLength(3));
        for (final k in shelf) {
          seen.add(k);
          for (final h in d.pouchHeroes(k)) {
            expect(d.revealed(h.id), isTrue);
            expect(k.team == null || h.team == k.team, isTrue);
            expect(k.role == null || h.role == k.role, isTrue);
          }
        }
        d.refreshShelves(t);
      }
      for (final k in PouchKind.values) {
        expect(seen.contains(k), d.pouchHeroes(k).isNotEmpty, reason: k.name);
      }

      final k = d.shelfPouches(t).first;
      final h = d.pouchHeroes(k).first;
      final had = d.shardsOf(h.id), money = d.crystals;
      final hidden = coreHeroes.firstWhere((h) => !d.revealed(h.id));
      final off = PouchKind.values.firstWhere(
        (k) => !d.shelfPouches(t).contains(k),
      );
      final bad = throwsA(isA<GameRuleError>());
      expect(() => d.buyPouch(k, hidden, t), bad);
      expect(() => d.buyPouch(off, h, t), bad);
      d.buyPouch(k, h, t);
      expect(d.shardsOf(h.id), had + k.shardsOf(h));
      expect(d.crystals, money - 150);
      final again = PlayerData.fromJson(d.toJson());
      expect(again.pouchSold(k, t), isTrue);
      expect(() => again.buyPouch(k, h, t), bad);
      again.refreshShelves(t);
      expect(PouchKind.values.any((k) => again.pouchSold(k, t)), isFalse);
      for (final h in coreHeroes) {
        final lead = h.role == Role.onder;
        expect(PouchKind.any.shardsOf(h), lead ? 5 : 10);
        expect(PouchKind.gok.shardsOf(h), lead ? 6 : 12);
      }
    });

    test('kristal mağazası: günün üç kahramanı ve tecrübe', () {
      final t = DateTime.utc(2026, 12, 29, 9).millisecondsSinceEpoch;
      final d = PlayerData()
        ..crystals = 1000
        ..granted.addAll([for (final h in coreHeroes) h.id])
        ..setManualOpen(true);
      final seen = <String>{};
      for (var i = 0; i < coreHeroes.length ~/ 3; i++) {
        final day = d.shopHeroes(t + i * 86400000);
        expect(day, hasLength(3));
        seen.addAll([for (final h in day) h.id]);
      }
      expect(seen, hasLength(coreHeroes.length));

      final bad = throwsA(isA<GameRuleError>());
      final h = d.shopHeroes(t).first;
      final had = d.shardsOf(h.id);
      d.buyShopPack(h, t);
      expect(d.shardsOf(h.id), had + ShelfRules.shopShardsOf(h));
      expect(d.crystals, 760);
      expect(() => d.buyShopPack(h, t), bad);
      d.refreshShelves(t);
      expect(() => d.buyShopPack(h, t), bad);
      expect(() => d.buyShopPack(d.shopHeroes(t + 86400000).first, t), bad);

      d.buyXp(XpPack.small, h);
      expect(d.xpOf(h.id), 10000);
      expect(d.levelOf(h.id), 2);
      expect(d.crystals, 700);
      d.xp[h.id] = xpForLevel(50) - 1;
      d.buyXp(XpPack.small, h);
      expect(d.xpOf(h.id), xpForLevel(50));
      expect(() => d.buyXp(XpPack.small, h), bad);
      // Sekmeyi sunucunun yazdığı bayrak açar.
      expect(PlayerData.fromJson(const {}).shopOpen, isFalse);
      expect(
        PlayerData.fromJson(d.toJson()).shopOpen,
        EconomyRules.crystalShopOpen,
      );
      // Hiç kahramanı tanımayan yeni oyuncuda da çökmez.
      expect(PlayerData().shopHeroes(t).length, lessThanOrEqualTo(3));
    });

    test('kural hatası veriyi değiştirmez', () {
      final out = handleAction(
        state: {'akce': 10},
        action: 'trade',
        args: {'give': 'akce', 'take': 'ore:od', 'amount': 5},
        now: 0,
        seed: 1,
      );
      expect(out.error, 'not_enough');
      expect(out.data.akce, 10);
    });
  });

  test('hikaye: sıradaki bölüm ilerler ve ilk bitiriş ödülü bir kez', () {
    final d = PlayerData();
    expect(d.finishChapter(0)!.loot.shards, {
      'bozkurt': 1,
      'dagHani': 1,
      'itbarak': 1,
    });
    expect(d.finishChapter(0), isNull);
    expect(d.akce, EconomyRules.chapterAkce);
    expect(d.shardsOf('itbarak'), 1);
    expect(d.finishChapter(5), isNull);
    expect(d.storyDone, 1);
  });

  group('bölüm ganimeti', () {
    test('her bölüm akçe ve parça/cevher verir; kimlikler geçerli', () {
      expect(chapterLoot.keys.toList(), storyChapterIds);
      for (final l in chapterLoot.values) {
        expect(l.akce, greaterThan(0));
        expect(l.shards.isEmpty && l.ore.isEmpty, isFalse);
        for (final h in l.shards.keys) {
          expect(coreHeroById, contains(h));
        }
      }
    });

    test('katılan kahraman açılır, yalnız karşılaşılan açılmaz', () {
      final d = PlayerData();
      final opened = <String>{};
      for (var i = 0; i < storyChapterIds.length; i++) {
        opened.addAll(d.finishChapter(i)!.opened);
      }
      expect(opened, {for (final l in chapterJoins.values) ...l});
      expect(d.shardsOf('bayanay'), 3);
      // Gökbörü yalnız misafir: karşılaşma başına 1 parça, açılmaz.
      expect(opened, isNot(contains('bozkurt')));
      expect(d.shardsOf('bozkurt'), 6);
      for (final h in coreHeroes) {
        expect(d.owns(h.id), opened.contains(h.id), reason: h.id);
      }
    });

    test('Önsöz bitince Dağ Hanı ve Tulpar açılır', () {
      final d = PlayerData()..storyDone = 3;
      final r = d.finishChapter(3)!;
      expect(r.opened, {'dagHani', 'tulpar'});
      expect(r.loot.shards['dagHani'], 10);
    });

    test('sunucu yanıtı ganimeti ve açılan kahramanı taşır', () {
      final out = handleAction(
        state: {
          'story': {'done': 3, 'loot': 3},
        },
        action: 'chapter_done',
        args: {'index': 3},
        now: 0,
        seed: 1,
      );
      final r = ChapterReward.fromJson(out.result)!;
      expect(r.loot.akce, EconomyRules.chapterAkce);
      expect(r.opened, {'dagHani', 'tulpar'});

      final again = handleAction(
        state: out.data.toJson(),
        action: 'chapter_done',
        args: {'index': 3},
        now: 0,
        seed: 1,
      );
      expect(ChapterReward.fromJson(again.result), isNull);
      expect(again.data.akce, out.data.akce);
    });

    test('önceden bitmiş bölümlerin ganimeti bir kez, akçesiz verilir', () {
      final d = PlayerData.fromJson({
        'akce': 1500,
        'story': {'done': 4},
      });
      expect(d.normalize(), {'dagHani', 'tulpar'});
      expect(d.shardsOf('itbarak'), 2);
      expect(d.oreOf(HeroElement.agac), 15);
      expect(d.akce, 1500);
      final again = PlayerData.fromJson(d.toJson());
      expect(again.normalize(), isEmpty);
      expect(again.shardsOf('itbarak'), 2);
    });

    test('ganimeti eski tabloyla almış oyuncuya ekip yine açılır', () {
      final d = PlayerData.fromJson({
        'shards': {'dagHani': 5},
        'story': {'done': 5, 'loot': 5},
      });
      expect(d.normalize(), {'dagHani', 'tulpar', 'arcura'});
      // 5 + sonradan tabloya giren Ö1 ve Ö2 karşılaşmaları.
      expect(d.shardsOf('dagHani'), 7);
    });
  });

  group('sandık', () {
    test('günlük sandık ücretsiz, günde bir; açınca akçe ve 5+1 parça', () {
      final d = PlayerData();
      final t = DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch;
      d.buyShelf('chestDaily', t);
      expect(() => d.buyShelf('chestDaily', t), throwsA(isA<GameRuleError>()));
      expect(d.chestsOf(ChestKind.daily), 1);
      final r = d.openChest(ChestKind.daily, Random(3));
      expect(d.chestsOf(ChestKind.daily), 0);
      expect(d.akce, 300);
      expect(r.shards.values.fold(0, (a, b) => a + b), 5);
      expect(d.chestChoice, 1);
      d.chooseChestShards('tepegoz');
      expect(d.shardsOf('tepegoz'), (r.shards['tepegoz'] ?? 0) + 1);
      expect(d.chestChoice, 0);
      expect(
        () => d.chooseChestShards('tepegoz'),
        throwsA(isA<GameRuleError>()),
      );
      expect(
        () => d.openChest(ChestKind.daily, Random(1)),
        throwsA(isA<GameRuleError>()),
      );
    });

    test('değerli sandık kristalsiz alınamaz, kristalle alınır', () {
      final d = PlayerData();
      final t = DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch;
      expect(
        () => d.buyShelf('chestValuable', t),
        throwsA(isA<GameRuleError>()),
      );
      d.crystals = 150;
      d.buyShelf('chestValuable', t);
      expect(d.crystals, 50);
      expect(d.chestsOf(ChestKind.valuable), 1);
    });

    test('kristal ve sandık takasa girmez', () {
      final d = PlayerData()..crystals = 100;
      expect(
        () => d.trade(const TradeItem.crystal(), const TradeItem.akce(), 10),
        throwsA(isA<GameRuleError>()),
      );
    });
  });

  test('reklamla ikiye katlama: yalnız son bölüm, yalnız bir kez', () {
    ActionOutcome run(PlayerData d, String action, int index) => handleAction(
      state: d.toJson(),
      action: action,
      args: {'index': index},
      now: 0,
      seed: 1,
    );
    var d = PlayerData();
    expect(run(d, 'chapter_double', 0).error, 'bad_chapter');
    d = run(d, 'chapter_done', 0).data;
    final akce = d.akce;
    final o = run(d, 'chapter_double', 0);
    expect(o.error, isNull);
    expect(o.data.akce - akce, EconomyRules.chapterAkce);
    expect(o.data.shardsOf('bozkurt'), 2);
    expect(run(o.data, 'chapter_double', 0).error, 'doubled');
    d = run(o.data, 'chapter_done', 1).data;
    // Sıradaki bölüm bitti: eskisi artık katlanmaz, yenisi katlanır.
    expect(run(d, 'chapter_double', 0).error, 'bad_chapter');
    expect(run(d, 'chapter_double', 1).error, isNull);
  });
}
