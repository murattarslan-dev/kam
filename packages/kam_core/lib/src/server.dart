/// Sunucu eylemleri: `game` Edge Function'ı her istekte [handleAction]'ı
/// çağırır. Girdi: oyuncunun kayıtlı verisi, eylem, argümanlar, sunucu
/// saati ve rastgele tohum. Çıktı: yeni veri, eylemin sonucu ve herkesin
/// okuyacağı özet (savaş gücü vb.).
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'arena.dart';
import 'battle_session.dart';
import 'boss_event.dart';
import 'chests.dart';
import 'crystals.dart';
import 'invites.dart';
import 'looks.dart';
import 'market.dart';
import 'player.dart';
import 'tournament.dart';
import 'worlds.dart';

class ActionOutcome {
  ActionOutcome(this.data, this.result, {this.error});

  final PlayerData data;
  final Map<String, Object?> result;

  /// Kurala takıldıysa nedeni (veri değişmez).
  final String? error;
}

/// Yalnız Edge işlevinin çağırdığı eylemler: istemcinin ne bildiğini
/// taşımazlar, oyuncunun kayıtlı [PlayerData.manualOpen] değeri geçerlidir.
const _edgeActions = {
  'arena_quit',
  'battle_auto',
  'battle_settle',
  'event_gate',
  'iap_grant',
  'prize_grant',
  'pvp_move',
  'pvp_side',
  'tour_offers',
  'tour_prizes',
  'tour_refresh',
  'tour_side',
};

/// Bir eylemi uygular. Argümandaki `manualOpen`: istemcide kahramanı oyuncu
/// açar (eski paketler göndermez). Kurala takılan eylem veriyi DEĞİŞTİRMEZ (girdi
/// yeniden açılıp döndürülür).
ActionOutcome handleAction({
  required Map<String, Object?>? state,
  required String action,
  required Map<String, Object?> args,
  required int now,
  required int seed,
}) {
  PlayerData read() {
    final d = PlayerData.fromJson(state);
    if (!_edgeActions.contains(action)) {
      d.setManualOpen(args['manualOpen'] == true);
    }
    return d;
  }

  final data = read();
  final opened = data.normalize();
  data.rollEvent(now);
  try {
    final result = _apply(data, action, args, now, Random(seed));
    if (opened.isNotEmpty) {
      result['opened'] = {...?(result['opened'] as List?), ...opened}.toList();
    }
    return ActionOutcome(data, result);
  } on GameRuleError catch (e) {
    final fresh = read()
      ..normalize()
      ..rollEvent(now);
    return ActionOutcome(fresh, {}, error: e.code);
  }
}

/// Herkesin okuyabileceği özet (profiles tablosuna yazılır).
Map<String, Object?> publicSummary(PlayerData d, int now) => {
  'war_power': d.warPower(now),
  'kam_level': d.kamLevel,
  'heroes': [
    for (final h in coreHeroes)
      if (d.owns(h.id))
        {
          'hero': h.id,
          'tier': d.ownedTier(h.id),
          'level': d.levelOf(h.id),
          'stars': d.starsOf(h.id),
          'power': d.heroPower(h, now),
        },
  ],
};

String _s(Map<String, Object?> a, String k) {
  final v = a[k];
  if (v is! String || v.isEmpty) throw const GameRuleError('bad_args');
  return v;
}

int _i(Map<String, Object?> a, String k) {
  final v = a[k];
  if (v is! num) throw const GameRuleError('bad_args');
  return v.toInt();
}

HeroDef _hero(Map<String, Object?> a, [String k = 'hero']) {
  final h = coreHeroById[_s(a, k)];
  if (h == null) throw const GameRuleError('bad_hero');
  return h;
}

List<String> _ids(Map<String, Object?> a, String k) => [
  for (final v in a[k] as List? ?? const []) '$v',
];

/// Rakip adayları (Edge işlevi getirir): kimlik, ad ve oyuncu verisi.
List<ArenaCandidate> _candidates(Map<String, Object?> a) => [
  for (final c in a['candidates'] as List? ?? const [])
    if (c is Map && c['state'] is Map)
      (
        id: '${c['id']}',
        name: '${c['name'] ?? '?'}',
        data: PlayerData.fromJson(Map<String, Object?>.from(c['state'] as Map))
          ..normalize(),
      ),
];

Map<String, Object?> _apply(
  PlayerData d,
  String action,
  Map<String, Object?> a,
  int now,
  Random rng,
) {
  switch (action) {
    case 'state':
      return {};
    case 'fill_star':
      d.fillStar(_hero(a).id);
      return {};
    case 'hero_open':
      d.openHero(_hero(a).id);
      return {};
    case 'promote':
      d.promote(_hero(a).id);
      return {};
    case 'toz_craft':
      d.craftToz(_s(a, 'recipe'));
      return {};
    case 'toz_equip':
      d.equipToz(_hero(a).id, _s(a, 'recipe'));
      return {};
    case 'toz_unequip':
      d.unequipToz(_hero(a).id, _s(a, 'recipe'));
      return {};
    case 'research':
      d.doResearch(_s(a, 'node'), now);
      return {};
    case 'trade':
      final give = TradeItem.parse(a['give'] as String?);
      final take = TradeItem.parse(a['take'] as String?);
      if (give == null || take == null) throw const GameRuleError('bad_args');
      final opened = d.trade(give, take, _i(a, 'amount'));
      d.countTask(EventTask.market, now);
      return {'opened': opened.toList()};
    case 'shelf_buy':
      final opened = d.buyShelf(_s(a, 'offer'), now);
      d.countTask(EventTask.market, now);
      return {'opened': opened.toList()};
    case 'shelf_refresh':
      d.refreshShelves(now);
      return {};
    case 'pouch_buy':
      final k = PouchKind.values.asNameMap()[_s(a, 'pouch')];
      if (k == null) throw const GameRuleError('bad_args');
      return {'opened': d.buyPouch(k, _hero(a), now).toList()};
    case 'shop_hero':
      return {'opened': d.buyShopPack(_hero(a), now).toList()};
    case 'shop_xp':
      final p = XpPack.values.asNameMap()[_s(a, 'pack')];
      if (p == null) throw const GameRuleError('bad_args');
      d.buyXp(p, _hero(a));
      return {};
    case 'chest_open':
      final k = ChestKind.values.asNameMap()[_s(a, 'kind')];
      if (k == null) throw const GameRuleError('bad_args');
      final reward = d.openChest(k, rng);
      d.countTask(EventTask.chest, now);
      return reward.toJson();
    case 'chest_ad':
      d.takeAdChest(now);
      return {};
    case 'chest_choice':
      return {'opened': d.chooseChestShards(_hero(a).id).toList()};
    case 'heal_crystals':
      final heroes = [
        for (final id in _ids(a, 'heroes'))
          if (coreHeroById[id] case final h?) h,
      ];
      return {'cost': d.healWithCrystals(heroes, now)};
    case 'bond_ensure':
      d.ensureBond(_ids(a, 'heroes'), now);
      return {};
    case 'chapter_done':
      final reward = d.finishChapter(_i(a, 'index'));
      return {'first': reward != null, ...?reward?.toJson()};
    case 'chapter_double':
      return d.doubleChapter(_i(a, 'index')).toJson();
    case 'side_done':
      final reward = d.finishSideEpisode(_s(a, 'side'), _i(a, 'episode'));
      return {'first': reward != null, ...?reward?.toJson()};
    case 'set_team':
      d.setTeam(_s(a, 'kind'), _ids(a, 'heroes'));
      return {};
    case 'sticker_buy':
      d.buyStickerSet(_s(a, 'set'));
      return {};
    case 'look_buy':
      d.buyLook(_s(a, 'look'));
      return {};
    case 'look_wear':
      final kind = LookKind.values.asNameMap()[_s(a, 'kind')];
      if (kind == null) throw const GameRuleError('bad_args');
      d.wearLook(kind, a['look'] as String?);
      return {};
    case 'iap_grant':
      // Sunucu içi: imzası doğrulanmış satın alma (Edge iap.ts).
      final pack = crystalPackById[_s(a, 'product')];
      if (pack == null) throw const GameRuleError('bad_product');
      final n = pack.crystals * _i(a, 'quantity').clamp(1, 100);
      d.crystals += n;
      d.crystalsBought += n;
      return {'crystals': n};
    case 'settings':
      d.setSettings(Map<String, Object?>.from(a['values'] as Map? ?? {}));
      return {};
    case 'battle_start':
      // Edge işlevi kaydı battles satırına yazar, kimliği döndürür.
      final rec = startBattle(d, a, now, rng);
      final open = openingMoves(rec);
      return {
        'record': rec.toJson(),
        'seed': rec.setup().seed,
        // Savaş hakkı harcandı: Edge işlevi veriyi yazar.
        if (rec.boss != null) 'save': true,
        'moves': [for (final m in open.moves) m.toJson()],
      };
    case 'battle_move':
      // record ve log'u Edge işlevi battles/battle_moves'tan koyar;
      // istemcinin gönderdiği record/log yok sayılır.
      final rec = BattleRecord.fromJson(
        Map<String, Object?>.from(a['record'] as Map? ?? const {}),
      );
      final log = [
        for (final m in a['log'] as List? ?? const [])
          decodeAction(Map<String, Object?>.from(m as Map)),
      ];
      final BattleAction action;
      try {
        action = decodeAction(Map<String, Object?>.from(a['action'] as Map));
      } catch (_) {
        throw const GameRuleError('bad_args');
      }
      final out = playMove(rec, log, action, _i(a, 'n'));
      final o = out.outcome;
      final result = <String, Object?>{
        'moves': [for (final m in out.moves) m.toJson()],
        'over': o != null,
        if (o != null) 'winner': o.winner?.name,
        if (o != null) 'reason': o.reason.name,
      };
      if (rec.boss case final b?) {
        final more = d.addBossPoints(
          b,
          b.pointsOf(rec.setup(), [
            ...log,
            for (final m in out.moves) m.action,
          ]),
          now,
        );
        if (more > 0) result['save'] = true;
        result['boss'] = {'points': d.event.run, 'total': d.event.points};
      } else if (o != null && erlikGate.active(now)) {
        d.countTask(EventTask.battle, now);
        result['save'] = true;
      }
      final tour = rec.meta['tour'];
      if (o != null && tour is Map && tour['health'] == 'remaining') {
        // Kalan canla turnuva: yalnız can işlenir (ganimet yok).
        d.applyBattleHp(out.battle.state, rec.humans.first, now);
        result['hp'] = true;
      }
      // Hikayede yenilen de aynı gelişimi alır (Murat 25 Ara); geçilmiş
      // bölümde rec.rewards zaten kapalı. Üç Dünya'da yalnız kazanan alır.
      if (o != null &&
          rec.rewards &&
          (rec.world == null || o.winner == rec.humans.first)) {
        result['rewards'] = settleBattle(
          d,
          rec,
          [...log, for (final m in out.moves) m.action],
          me: rec.humans.first,
          // Sıralama savaşı PvP çarpanıyla ganimet verir.
          pvp: rec.meta['arena'] != null,
          rng: rng,
          now: now,
        ).toJson();
      }
      if (rec.world?.world.remainingHp == true) {
        // Bozkır: kalan can her hamlede yazılır; savaştan çıkmak ya da
        // uygulamayı kapatmak canı geri getirmez.
        d.applyBattleHp(out.battle.state, rec.humans.first, now);
        result['hp'] = true;
      }
      return result;
    case 'world_skip':
      final w = World.values.asNameMap()[_s(a, 'world')];
      if (w == null) throw const GameRuleError('bad_args');
      return d.skipWorld(w, now, rng);
    case 'event_task':
      d.claimTask(_s(a, 'task'), now);
      return {};
    case 'event_buy':
      d.buyGood(_s(a, 'good'), now);
      return {};
    case 'event_quarter':
      // gate Edge işlevinden gelir (istemcininki yok sayılır).
      return {
        'prize': d.claimQuarter(_i(a, 'quarter'), _i(a, 'gate')).toJson(),
      };
    case 'event_gate':
      // Sunucu içi: ortak toplamdan kapının durumu ve sıralama ödülleri.
      return {
        'event': erlikGate.id,
        'ended': erlikGate.ended(now),
        'gate': (BossRules.gateOpen(_i(a, 'total'), _i(a, 'players')) * 1000)
            .floor(),
        'prizes': [
          for (var r = 1; BossRules.rankPrize(r) != null; r++)
            BossRules.rankPrize(r)!.toJson(),
        ],
      };
    case 'arena_offers':
      d.ensureArenaOffers(_candidates(a), now, rng);
      return {};
    case 'arena_refresh':
      d.refreshArenaOffers(_candidates(a), now, rng);
      return {};
    case 'arena_buy':
      d.buyArenaFight(now);
      return {};
    case 'arena_quit':
      d.quitArena(
        BattleRecord.fromJson(Map<String, Object?>.from(a['record'] as Map)),
        [
          for (final m in a['log'] as List? ?? const [])
            decodeAction(Map<String, Object?>.from(m as Map)),
        ],
        now,
      );
      return {};
    case 'tour_prizes':
      // Bitiş ödülleri: basamak → ödül (Edge postaya yazar).
      final rules = TourRules.fromJson(
        (a['rules'] as Map?)?.cast<String, Object?>(),
      );
      return {
        for (final e in rules.prizes.entries) e.key.name: e.value.toJson(),
      };
    case 'mail_claim':
      // Ödül postanın satırından gelir (Edge koyar ve postayı kapatır).
      final prize = TourPrize.fromJson(
        Map<String, Object?>.from(a['prize'] as Map? ?? const {}),
      );
      final opened = d.grantPrize(prize);
      return {'prize': prize.toJson(), 'opened': opened.toList()};
    case 'invite_claim':
      // Sayılan davet (invited) Edge işlevinden gelir.
      return {'prize': d.claimInvite(_i(a, 'step'), _i(a, 'invited')).toJson()};
    case 'invite_gift':
      // hasInviter Edge işlevinden gelir.
      return {
        'prize': d
            .claimInviteGift(hasInviter: a['hasInviter'] == true)
            .toJson(),
      };
    case 'prize_grant':
      // Sunucu içi: ödül Edge'den gelir (ör. hediye kodu tablosu, gifts.ts).
      final prize = TourPrize.checked(a['prize']);
      final opened = d.grantPrize(prize);
      return {'prize': prize.toJson(), 'opened': opened.toList()};
    case 'link_reward':
      // `linked`: Google/Apple kimliği var mı; Edge oturumdan koyar.
      if (d.linkRewarded) throw const GameRuleError('claimed');
      if (a['linked'] != true) throw const GameRuleError('not_linked');
      d.linkRewarded = true;
      d.grantPrize(linkPrize);
      return {'prize': linkPrize.toJson()};
    case 'tour_side':
      // Turnuva katılımı: koşullar, kısıtlar; ilk katılımda giriş ücreti.
      final rules = TourRules.fromJson(
        (a['rules'] as Map?)?.cast<String, Object?>(),
      );
      checkTourEntry(d, rules, now);
      final side = tourSide(d, a['team'], rules, now, fullHp: true);
      if (a['first'] == true && rules.feeAkce > 0) {
        d.spend(akce: rules.feeAkce);
      }
      return {'side': encodeSide(side), 'v': wireVersion};
    case 'tour_refresh':
      // Rakip listesini yenileme: gün içinde artan akçe bedeli.
      final rules = TourRules.fromJson(
        (a['rules'] as Map?)?.cast<String, Object?>(),
      );
      final cost = rules.refreshCost(_i(a, 'n'));
      d.spend(akce: cost);
      return {'cost': cost};
    case 'tour_offers':
      // Bir biletle sunulan 5 rakip (veri değişmez).
      final others = [
        for (final o in a['others'] as List? ?? const [])
          if (o is Map)
            TourCandidate(
              o['id'] as String,
              (o['points'] as num?)?.toInt() ?? 0,
              (o['power'] as num?)?.toInt() ?? 0,
            ),
      ];
      return {
        'offers': [
          for (final (id, t) in pickOffers(
            me: _s(a, 'me'),
            myPoints: _i(a, 'points'),
            myPower: _i(a, 'power'),
            others: others,
            rng: rng,
          ))
            {'id': id, 'tier': t.name},
        ],
      };
    case 'battle_auto':
      // Bot-bot savaşı (turnuva finali, kimse gelmedi): setup Edge'den.
      final setup = decodeSetup(
        Map<String, Object?>.from(a['setup'] as Map),
        heroById: coreHeroOf,
        tozById: coreTozOf,
      );
      final out = autoBattle(setup, BotPreset.bilge.personality);
      final o = out.outcome;
      return {
        'moves': [for (final m in out.moves) m.toJson()],
        'over': o != null,
        if (o != null) 'winner': o.winner?.name,
        if (o != null) 'reason': o.reason.name,
      };
    case 'pvp_side':
      final side = a['maxed'] == true
          ? maxedSide(a['team'])
          : pvpSide(d, a['team'], fullHp: a['full'] == true, now: now);
      return {'side': encodeSide(side), 'v': wireVersion};
    case 'pvp_move':
      // setup ve log Edge işlevinden (battles/battle_moves); side oyuncunun
      // tarafı. timeoutOk: rakip sıra süresini aştı, bu oyuncu rakibin
      // süre aşımını yollayabilir.
      final mine = Side.values.byName(_s(a, 'side'));
      final BattleAction act;
      try {
        act = decodeAction(Map<String, Object?>.from(a['action'] as Map));
      } catch (_) {
        throw const GameRuleError('bad_args');
      }
      final claim =
          act is SiraTimeout && act.side != mine && a['timeoutOk'] == true;
      final rec = BattleRecord(
        kind: 'pvp',
        setupJson: Map<String, Object?>.from(a['setup'] as Map),
        humans: {claim ? act.side : mine},
      );
      final log = [
        for (final m in a['log'] as List? ?? const [])
          decodeAction(Map<String, Object?>.from(m as Map)),
      ];
      final out = playMove(rec, log, act, _i(a, 'n'));
      final o = out.outcome;
      return {
        'moves': [for (final m in out.moves) m.toJson()],
        'over': o != null,
        if (o != null) 'winner': o.winner?.name,
        if (o != null) 'reason': o.reason.name,
      };
    case 'battle_settle':
      // Biten ganimetli savaşın bu oyuncuya düşen gelişimi ve ganimeti.
      final rec = BattleRecord(
        kind: 'pvp',
        setupJson: Map<String, Object?>.from(a['setup'] as Map),
        humans: const {},
      );
      final log = [
        for (final m in a['log'] as List? ?? const [])
          decodeAction(Map<String, Object?>.from(m as Map)),
      ];
      d.countTask(EventTask.battle, now);
      return settleBattle(
        d,
        rec,
        log,
        me: Side.values.byName(_s(a, 'side')),
        pvp: a['pvp'] == true,
        rng: rng,
        now: now,
      ).toJson();
    default:
      throw const GameRuleError('unknown_action');
  }
}
