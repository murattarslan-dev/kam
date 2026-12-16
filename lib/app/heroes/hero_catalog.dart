/// Kahramanlar ekranının veri katmanı: 18 kahramanın adı, takımı, elementi,
/// rolü, kademe görselleri ve yetenek metinleri.
///
/// Şablonlar şimdilik motor test uygulamasındaki listeden gelir
/// (lib/sandbox/heroes.dart). Bozkurt dışındaki rol/stat/Töz'ler GEÇİCİ:
/// kahramanlar tasarlandıkça motorun Roster'ına taşınır ve buraya ad, kademe
/// adı, görsel eklenir.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/heroes.dart';
import '../../sandbox/texts.dart' as sandbox;
import '../l10n/gen/app_localizations.dart';
import '../ui_assets.dart';

/// Ekranlarda gösterilen kahraman.
class HeroEntry {
  const HeroEntry(this.source);

  final SandboxHero source;

  HeroDef get def => currentDef(source.def.id);
  String get id => source.def.id;
  Team get team => def.team;
  HeroElement get element => def.element;
  Role get role => def.role;

  /// Rol/stat/Töz'ü henüz tasarlanmadı mı?
  bool get draft => source.placeholder;

  String name(L l) => switch (id) {
    'bozkurt' => l.heroBozkurt,
    _ => source.name,
  };

  /// Kademe adları (1-3). Tasarlanmamış kahramanda yok.
  List<String>? get tierNames => switch (id) {
    'bozkurt' => const ['Börü', 'Bozkurt', 'Kök Börü'],
    _ => null,
  };

  /// Kademe görselleri (1-3). Görseli olmayan kademe yer tutucuyla çizilir.
  List<UiAsset>? get tierArt => switch (id) {
    'bozkurt' => const [
      UiAsset.heroBozkurt1,
      UiAsset.heroBozkurt2,
      UiAsset.heroBozkurt3,
    ],
    _ => null,
  };

  /// Kademenin görseli (yoksa en yakın alt kademeninki).
  UiAsset? art(int tier) {
    final list = tierArt;
    if (list == null) return null;
    for (var t = tier; t >= 1; t--) {
      final a = list[t - 1];
      if (UiAssets.instance.has(a)) return a;
    }
    return null;
  }

  Stats stats(int tier) =>
      def.baseStats.scaled(math.pow(Rules.tierStatGrowth, tier - 1).toDouble());

  /// Kahraman başına savaş gücü. GEÇİCİ formül (karar: son statların
  /// ağırlıklı toplamı + açık Töz/pasif başına sabit puan); ekonomi
  /// dengelenince değişecek.
  int power(int tier) {
    final s = stats(tier);
    final abilities =
        (def.passive != null ? 1 : 0) +
        (tier >= 2 ? 1 : 0) +
        (tier >= 3 ? 1 : 0);
    return (s.hp / 10 + s.attack * 2 + s.defense * 3 + abilities * 50).round();
  }
}

final List<HeroEntry> heroCatalog = [
  for (final h in sandboxHeroes) HeroEntry(h),
];

String teamLabel(L l, Team t) => switch (t) {
  Team.yer => l.teamYer,
  Team.gok => l.teamGok,
  Team.yeralti => l.teamYeralti,
};

Color teamTint(Team t) => sandbox.teamColor(t);

String elementLabel(L l, HeroElement e) => switch (e) {
  HeroElement.od => l.elementOd,
  HeroElement.sub => l.elementSub,
  HeroElement.toprak => l.elementToprak,
  HeroElement.agac => l.elementAgac,
  HeroElement.temur => l.elementTemur,
  HeroElement.yel => l.elementYel,
};

Color elementTint(HeroElement e) => sandbox.elementColor(e);

IconData elementIcon(HeroElement e) => switch (e) {
  HeroElement.od => Icons.local_fire_department,
  HeroElement.sub => Icons.water_drop,
  HeroElement.toprak => Icons.landscape,
  HeroElement.agac => Icons.park,
  HeroElement.temur => Icons.hardware,
  HeroElement.yel => Icons.air,
};

String roleLabel(L l, Role r) => switch (r) {
  Role.onder => l.roleOnder,
  Role.vurucu => l.roleVurucu,
  Role.kalkan => l.roleKalkan,
  Role.yardimci => l.roleYardimci,
};

IconData roleIcon(Role r) => switch (r) {
  Role.onder => Icons.workspace_premium,
  Role.vurucu => Icons.flash_on,
  Role.kalkan => Icons.shield,
  Role.yardimci => Icons.healing,
};

String tozLabel(L l, String id) => switch (id) {
  'uluma' => l.tozUluma,
  'boru_yuregi' => l.tozBoruYuregi,
  _ => sandbox.tozName(id),
};

String passiveLabel(L l, String id) => switch (id) {
  'disineKanDegen' => l.passiveDisineKanDegen,
  _ => id,
};

String _num(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

int _pct(double v) => (v * 100).round();

/// Töz'ün etkileri, motor verisinden.
String tozDescription(L l, TozDef t) => [
  for (final e in t.effects)
    switch (e) {
      TozDamage d => [
        l.effDamage(_num(d.multiplier)),
        if (d.ignoreDefense) l.effIgnoreDefense,
      ].join(' '),
      TozTeamAttackBuff b => l.effTeamAttack(_pct(b.percent), b.sira),
      TozTeamHeal h => l.effTeamHeal(_pct(h.percent)),
      TozSelfHeal h => l.effSelfHeal(_pct(h.percent)),
      TozSelfGuard g => [
        l.effSelfGuard(g.enemySira, _pct(g.reduction), _pct(g.reflect)),
        if (g.taunt) l.effTaunt,
      ].join(' '),
    },
].join(' ');

/// Pasifin verilen kademedeki etkisi.
String passiveDescription(L l, PassiveDef p, int tier) {
  final v = p.valuesFor(tier);
  return switch (p.kind) {
    PassiveKind.extraAttackOnKill => [
      l.passiveExtraAttack,
      if (v[0] > 0) l.passiveExtraAttackBonus(_pct(v[0])),
      if (v[1] > 0) l.passiveExtraAttackChain,
    ].join(' '),
    PassiveKind.allyAttackAura => l.passiveAllyAura(_pct(v[0])),
  };
}
