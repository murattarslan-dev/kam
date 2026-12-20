/// Hayat Ağacı araştırmaları (Murat 20 Ara, onaylı).
///
/// - Ağaç hikaye bitince haritanın ortasında belirir; o zamana dek
///   araştırma ve Töz yok.
/// - Kökler (yeraltı) saldırıyı, filizler (gök) savunma ve iyileşmeyi,
///   gövde dalları genel iyileştirmeleri (can dolumu, Pazar ve araştırma
///   bedeli, ganimet) artırır. 30 düğüm.
/// - Töz tarifleri kendi tarafındaki ilk düğümle açılır (saldırı Töz'leri
///   köklerde, savunma/iyileşme Töz'leri filizlerde, genel Töz gövdede).
/// - Bedel daldan bağımsızdır: k. araştırma 500×1,15^k akçe + 10×1,12^k
///   cevher. Element düğümleri kendi cevherini, diğerleri 6 cevherden eşit
///   payı ister. Araştırma Bilgisi bedeli düşürür.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'economy_rules.dart';

enum ResearchPart { kok, govde, filiz }

class ResearchNode {
  const ResearchNode({
    required this.id,
    required this.part,
    this.element,
    this.team,
    this.recipe,
    this.after,
    this.needCount = 0,
    this.attack = 0,
    this.defense = 0,
    this.crit = 0,
    this.siraHeal = 0,
    this.healBoost = 0,
    this.regen = 0,
    this.feeCut = 0,
    this.costCut = 0,
    this.akceBonus = 0,
    this.oreBonus = 0,
  });

  final String id;
  final ResearchPart part;

  /// Yalnız bu elementin (ya da takımın) kahramanlarına etki eder; ikisi de
  /// null ise herkese.
  final HeroElement? element;
  final Team? team;

  /// Açtığı Töz tarifi.
  final String? recipe;

  /// Önce alınması gereken düğüm.
  final String? after;

  /// Aynı taraftan (kök/filiz) en az bu kadar düğüm alınmış olmalı.
  final int needCount;

  final double attack;
  final double defense;
  final double crit;
  final double siraHeal;
  final double healBoost;
  final double regen;
  final double feeCut;
  final double costCut;
  final double akceBonus;
  final double oreBonus;

  bool appliesTo(HeroDef h) =>
      (element == null || h.element == element) &&
      (team == null || h.team == team);
}

const _elementRecipeKok = {
  HeroElement.od: 'gear_koz_yuregi',
  HeroElement.temur: 'gear_bilenmis_demir',
};
const _elementRecipeFiliz = {
  HeroElement.sub: 'gear_pinar_gozu',
  HeroElement.toprak: 'gear_kaya_sirti',
  HeroElement.agac: 'gear_kok_bagi',
  HeroElement.yel: 'gear_esinti',
};
const _teamRecipe = {
  Team.yer: 'gear_toprak_sesi',
  Team.gok: 'gear_gok_oku',
  Team.yeralti: 'gear_kara_su',
};

/// Ana Kök ve Tepe Filizi için kendi tarafından gereken düğüm sayısı.
const researchCrownNeed = 6;

final List<ResearchNode> researchNodes = [
  // Kökler: saldırı
  for (final e in HeroElement.values)
    ResearchNode(
      id: 'kok_${e.name}',
      part: ResearchPart.kok,
      element: e,
      attack: 0.04,
      recipe: _elementRecipeKok[e],
    ),
  for (final t in Team.values)
    ResearchNode(
      id: 'kok_${t.name}',
      part: ResearchPart.kok,
      team: t,
      attack: 0.03,
      recipe: _teamRecipe[t],
    ),
  const ResearchNode(
    id: 'kok_ana',
    part: ResearchPart.kok,
    needCount: researchCrownNeed,
    crit: 0.05,
  ),
  // Gövde: genel
  const ResearchNode(id: 'govde_can_1', part: ResearchPart.govde, regen: 0.2),
  const ResearchNode(
    id: 'govde_can_2',
    part: ResearchPart.govde,
    after: 'govde_can_1',
    regen: 0.2,
  ),
  const ResearchNode(
    id: 'govde_can_3',
    part: ResearchPart.govde,
    after: 'govde_can_2',
    regen: 0.2,
  ),
  const ResearchNode(
    id: 'govde_pazar_1',
    part: ResearchPart.govde,
    feeCut: 0.10,
  ),
  const ResearchNode(
    id: 'govde_pazar_2',
    part: ResearchPart.govde,
    after: 'govde_pazar_1',
    feeCut: 0.10,
  ),
  const ResearchNode(
    id: 'govde_bilgi_1',
    part: ResearchPart.govde,
    costCut: 0.05,
  ),
  const ResearchNode(
    id: 'govde_bilgi_2',
    part: ResearchPart.govde,
    after: 'govde_bilgi_1',
    costCut: 0.05,
  ),
  const ResearchNode(
    id: 'govde_akce',
    part: ResearchPart.govde,
    akceBonus: 0.10,
  ),
  const ResearchNode(
    id: 'govde_cevher',
    part: ResearchPart.govde,
    oreBonus: 0.10,
  ),
  const ResearchNode(
    id: 'govde_yadigar',
    part: ResearchPart.govde,
    recipe: 'gear_ata_yadigari',
  ),
  // Filizler: savunma ve iyileşme
  for (final e in HeroElement.values)
    ResearchNode(
      id: 'filiz_${e.name}',
      part: ResearchPart.filiz,
      element: e,
      defense: 0.04,
      recipe: _elementRecipeFiliz[e],
    ),
  for (final t in Team.values)
    ResearchNode(
      id: 'filiz_${t.name}',
      part: ResearchPart.filiz,
      team: t,
      siraHeal: 0.02,
    ),
  const ResearchNode(
    id: 'filiz_tepe',
    part: ResearchPart.filiz,
    needCount: researchCrownNeed,
    healBoost: 0.10,
  ),
];

final Map<String, ResearchNode> researchById = {
  for (final n in researchNodes) n.id: n,
};

/// Tarif → onu açan düğüm.
final Map<String, String> recipeResearch = {
  for (final n in researchNodes)
    if (n.recipe != null) n.recipe!: n.id,
};

enum ResearchBlock { done, storyLocked, needsPrev, needsCount, akce, ore }

/// Alınmış düğümlerin toplu etkisi (okuma yüzü).
class ResearchEffects {
  ResearchEffects(this.done);

  final Set<String> done;

  Iterable<ResearchNode> get _nodes => [
    for (final id in done)
      if (researchById[id] case final n?) n,
  ];

  double _sum(double Function(ResearchNode) f, [HeroDef? h]) {
    var s = 0.0;
    for (final n in _nodes) {
      if (h == null || n.appliesTo(h)) s += f(n);
    }
    return s;
  }

  double attackFor(HeroDef h) => _sum((n) => n.attack, h);
  double defenseFor(HeroDef h) => _sum((n) => n.defense, h);
  double critFor(HeroDef h) => _sum((n) => n.crit, h);
  double siraHealFor(HeroDef h) => _sum((n) => n.siraHeal, h);
  double healBoostFor(HeroDef h) => _sum((n) => n.healBoost, h);

  double get regen => _sum((n) => n.regen);
  double get feeCut => _sum((n) => n.feeCut);
  double get costCut => _sum((n) => n.costCut);
  double get akceBonus => _sum((n) => n.akceBonus);
  double get oreBonus => _sum((n) => n.oreBonus);

  /// Araştırma statları uygulanmış 1. kademe statları.
  Stats apply(HeroDef h, Stats s) {
    final atk = attackFor(h), def = defenseFor(h);
    if (atk == 0 && def == 0) return s;
    return Stats(
      hp: s.hp,
      attack: (s.attack * (1 + atk)).round(),
      defense: (s.defense * (1 + def)).round(),
    );
  }

  /// [node]'un şimdiki bedeli: [done] kadar araştırma yapılmışken.
  (int, Map<HeroElement, int>) costOf(ResearchNode node) {
    final k = done.length;
    final f = 1 - costCut;
    final akce = (EconomyRules.researchAkce(k) * f).round();
    final ore = (EconomyRules.researchOre(k) * f).round();
    if (node.element != null) return (akce, {node.element!: ore});
    final each = max(1, (ore / HeroElement.values.length).ceil());
    return (akce, {for (final e in HeroElement.values) e: each});
  }

  int countIn(ResearchPart p) =>
      _nodes.where((n) => n.part == p && n.needCount == 0).length;

  /// Kurala takılan neden; null ise alınabilir (bedel hariç).
  ResearchBlock? ruleBlock(ResearchNode n, {required bool storyDone}) {
    if (done.contains(n.id)) return ResearchBlock.done;
    if (!storyDone) return ResearchBlock.storyLocked;
    if (n.after != null && !done.contains(n.after)) {
      return ResearchBlock.needsPrev;
    }
    if (n.needCount > 0 && countIn(n.part) < n.needCount) {
      return ResearchBlock.needsCount;
    }
    return null;
  }
}
