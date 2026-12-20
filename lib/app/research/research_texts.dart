/// Hayat Ağacı düğümlerinin adları ve etki metinleri (TR + EN).
library;

import 'package:kam_core/kam_core.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/toz_slots.dart' show gearName;
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';

const _roman = ['I', 'II', 'III'];

String _tierOf(String id) {
  final n = int.tryParse(id.split('_').last);
  return n == null ? '' : ' ${_roman[n - 1]}';
}

String researchPartLabel(ResearchPart p) => switch (p) {
  ResearchPart.kok => tx('Kökler', 'Roots'),
  ResearchPart.govde => tx('Gövde', 'Trunk'),
  ResearchPart.filiz => tx('Filizler', 'Sprouts'),
};

String researchPartHint(ResearchPart p) => switch (p) {
  ResearchPart.kok => tx(
    'Yeraltına inen kökler saldırıyı artırır.',
    'Roots reaching into the underworld raise attack.',
  ),
  ResearchPart.govde => tx(
    'Gövdedeki dallar genel iyileştirmeler verir.',
    'Branches on the trunk give general upgrades.',
  ),
  ResearchPart.filiz => tx(
    'Göğe uzanan filizler savunmayı ve iyileşmeyi artırır.',
    'Sprouts reaching for the sky raise defense and healing.',
  ),
};

String researchName(L l, ResearchNode n) {
  final el = n.element == null ? null : elementLabel(l, n.element!);
  final tm = n.team == null ? null : teamLabel(l, n.team!);
  final who = el ?? tm;
  return switch (n.id) {
    'kok_ana' => tx('Ana Kök', 'Taproot'),
    'filiz_tepe' => tx('Tepe Filizi', 'Crown Sprout'),
    'govde_akce' => tx('Akçe Bereketi', 'Akçe Bounty'),
    'govde_cevher' => tx('Cevher Bereketi', 'Ore Bounty'),
    'govde_yadigar' => tx('Ata Yadigârı', 'Ancestral Heirloom'),
    final id when id.startsWith('govde_can') =>
      tx('Can Yenileme', 'Regeneration') + _tierOf(id),
    final id when id.startsWith('govde_pazar') =>
      tx('Pazarlık', 'Bargaining') + _tierOf(id),
    final id when id.startsWith('govde_bilgi') =>
      tx('Araştırma Bilgisi', 'Lore') + _tierOf(id),
    _ when n.part == ResearchPart.kok => tx('$who Kökü', '$who Root'),
    _ => tx('$who Filizi', '$who Sprout'),
  };
}

/// Kime etki eder.
String researchWho(L l, ResearchNode n) {
  if (n.element != null) {
    final e = elementLabel(l, n.element!);
    return tx('$e kahramanları', '$e heroes');
  }
  if (n.team != null) {
    final t = teamLabel(l, n.team!);
    return tx('$t takımı', '$t team');
  }
  return tx('Tüm kahramanlar', 'All heroes');
}

String _pct(double v) => '+%${(v * 100).round()}';
String _pctEn(double v) => '${(v * 100).round()}%';

/// Etki satırları.
List<String> researchEffects(L l, ResearchNode n) {
  final who = researchWho(l, n);
  return [
    if (n.attack > 0)
      tx(
        '$who: ${_pct(n.attack)} saldırı',
        '$who: +${_pctEn(n.attack)} attack',
      ),
    if (n.defense > 0)
      tx(
        '$who: ${_pct(n.defense)} savunma',
        '$who: +${_pctEn(n.defense)} defense',
      ),
    if (n.crit > 0)
      tx(
        '$who: ${_pct(n.crit)} kritik şansı',
        '$who: +${_pctEn(n.crit)} critical chance',
      ),
    if (n.siraHeal > 0)
      tx(
        '$who: her sıra başında canının ${_pct(n.siraHeal).substring(1)}\'si kadar iyileşir',
        '$who: heal ${_pctEn(n.siraHeal)} of max HP at the start of each turn',
      ),
    if (n.healBoost > 0)
      tx(
        '$who: aldığı şifalar ${_pct(n.healBoost).substring(1)} daha güçlü',
        '$who: healing received is ${_pctEn(n.healBoost)} stronger',
      ),
    if (n.regen > 0)
      tx(
        'Savaş dışı can dolumu ${_pct(n.regen).substring(1)} hızlanır',
        'Out-of-battle HP refill is ${_pctEn(n.regen)} faster',
      ),
    if (n.feeCut > 0)
      tx(
        'Pazar takas bedeli ${_pct(n.feeCut).substring(1)} düşer (en az %10)',
        'Market trade fee drops by ${_pctEn(n.feeCut)} (min 10%)',
      ),
    if (n.costCut > 0)
      tx(
        'Sonraki araştırmalar ${_pct(n.costCut).substring(1)} ucuzlar',
        'Later research costs ${_pctEn(n.costCut)} less',
      ),
    if (n.akceBonus > 0)
      tx(
        'Savaştan ${_pct(n.akceBonus).substring(1)} fazla akçe',
        '${_pctEn(n.akceBonus)} more akçe from battles',
      ),
    if (n.oreBonus > 0)
      tx(
        'Savaştan ${_pct(n.oreBonus).substring(1)} fazla cevher',
        '${_pctEn(n.oreBonus)} more ore from battles',
      ),
    if (n.recipe case final r?)
      if (gearById[r] case final g?)
        tx(
          'Töz tarifini açar: ${gearName(l, g)}',
          'Unlocks the Töz recipe: ${gearName(l, g)}',
        ),
  ];
}

/// Kısa etki (düğüm kutusunda).
String researchShort(L l, ResearchNode n) {
  final list = researchEffects(l, n);
  if (list.isEmpty) return '';
  final first = list.first;
  final i = first.indexOf(': ');
  final short = i > 0 ? first.substring(i + 2) : first;
  if (n.recipe == null || list.length == 1) return short;
  return tx('$short · Töz tarifi', '$short · Töz recipe');
}

/// Tarifi açan düğümün adı.
String? recipeSourceName(L l, String recipe) {
  final id = recipeResearch[recipe];
  final n = id == null ? null : researchById[id];
  return n == null ? null : researchName(l, n);
}
