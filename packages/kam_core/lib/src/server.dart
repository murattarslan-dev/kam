/// Sunucu eylemleri: `game` Edge Function'ı her istekte [handleAction]'ı
/// çağırır. Girdi: oyuncunun kayıtlı verisi, eylem, argümanlar, sunucu
/// saati ve rastgele tohum. Çıktı: yeni veri, eylemin sonucu ve herkesin
/// okuyacağı özet (savaş gücü vb.).
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'battle_session.dart';
import 'chests.dart';
import 'market.dart';
import 'player.dart';

class ActionOutcome {
  ActionOutcome(this.data, this.result, {this.error});

  final PlayerData data;
  final Map<String, Object?> result;

  /// Kurala takıldıysa nedeni (veri değişmez).
  final String? error;
}

/// Bir eylemi uygular. Kurala takılan eylem veriyi DEĞİŞTİRMEZ (girdi
/// yeniden açılıp döndürülür).
ActionOutcome handleAction({
  required Map<String, Object?>? state,
  required String action,
  required Map<String, Object?> args,
  required int now,
  required int seed,
}) {
  final data = PlayerData.fromJson(state);
  final opened = data.normalize();
  try {
    final result = _apply(data, action, args, now, Random(seed));
    if (opened.isNotEmpty) {
      result['opened'] = {...?(result['opened'] as List?), ...opened}.toList();
    }
    return ActionOutcome(data, result);
  } on GameRuleError catch (e) {
    final fresh = PlayerData.fromJson(state)..normalize();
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
    case 'trade':
      final give = TradeItem.parse(a['give'] as String?);
      final take = TradeItem.parse(a['take'] as String?);
      if (give == null || take == null) throw const GameRuleError('bad_args');
      return {'opened': d.trade(give, take, _i(a, 'amount')).toList()};
    case 'shelf_buy':
      return {'opened': d.buyShelf(_s(a, 'offer'), now).toList()};
    case 'chest_open':
      final k = ChestKind.values.asNameMap()[_s(a, 'kind')];
      if (k == null) throw const GameRuleError('bad_args');
      return d.openChest(k, rng).toJson();
    case 'chest_choice':
      return {'opened': d.chooseChestShards(_hero(a).id).toList()};
    case 'heal_crystals':
      final heroes = [
        for (final id in _ids(a, 'heroes'))
          if (coreHeroById[id] case final h?) h,
      ];
      return {'cost': d.healWithCrystals(heroes, now)};
    case 'heal_ad':
      d.healOne(_hero(a).id);
      return {};
    case 'bond_ensure':
      d.ensureBond(_ids(a, 'heroes'), now);
      return {};
    case 'chapter_done':
      return {'first': d.finishChapter(_i(a, 'index'))};
    case 'side_done':
      return {'first': d.finishSideEpisode(_s(a, 'side'), _i(a, 'episode'))};
    case 'set_team':
      d.setTeam(_s(a, 'kind'), _ids(a, 'heroes'));
      return {};
    case 'settings':
      d.setSettings(Map<String, Object?>.from(a['values'] as Map? ?? {}));
      return {};
    case 'battle_end':
      // Geçici (aşama 1): sonuç istemciden gelir, gelişim ve ganimet
      // sunucuda hesaplanır. Savaş sunucuya taşınınca bu eylem kalkar.
      final team = [
        for (final u in a['team'] as List? ?? const [])
          BattleUnitResult.fromJson(Map<String, Object?>.from(u as Map)),
      ];
      if (team.isEmpty || team.length > 10) {
        throw const GameRuleError('bad_args');
      }
      final defeated = <HeroElement>[
        for (final e in a['defeated'] as List? ?? const [])
          for (final el in HeroElement.values)
            if (el.name == '$e') el,
      ];
      if (defeated.length > 10) throw const GameRuleError('bad_args');
      final r = d.applyBattle(
        team: team,
        won: a['won'] == true,
        defeated: defeated,
        pvp: a['pvp'] == true,
        rng: rng,
        now: now,
      );
      return r.toJson();
    case 'battle_start':
      // Edge işlevi kaydı battles satırına yazar, kimliği döndürür.
      final rec = startBattle(d, a, now, rng);
      final open = openingMoves(rec);
      return {
        'record': rec.toJson(),
        'seed': rec.setup().seed,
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
      if (o != null && rec.rewards) {
        result['rewards'] = settleBattle(
          d,
          rec,
          [...log, for (final m in out.moves) m.action],
          me: rec.humans.first,
          pvp: false,
          rng: rng,
          now: now,
        ).toJson();
      }
      return result;
    default:
      throw const GameRuleError('unknown_action');
  }
}
