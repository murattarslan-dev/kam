import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'hero_catalog.dart';
import 'hero_bond.dart';
import 'hero_health.dart';
import 'hero_progress.dart';
import 'hero_xp.dart';
import 'kam_level.dart';
import 'heroes_screen.dart';
import 'trait_row.dart';
import '../widgets/parchment.dart';

/// Kahraman detay ekranı: arkada ritüel alanı, ortadaki çemberde kahraman,
/// altta kademe seçimi, statlar ve yetenek (pasif + 2 Töz) kartları.
/// Sağa sola kaydırınca listedeki diğer kahramana geçer.
///
/// Kademe seçimi şimdilik önizleme: savaş içi evrimde kahramanın hangi
/// görsel, stat ve yeteneklere ulaşacağını gösterir. Sahiplik ve antrenman
/// hesaba bağlanınca seçilebilen kademe sahip olunanla sınırlanacak.
class HeroDetailScreen extends StatefulWidget {
  const HeroDetailScreen({super.key, required this.heroes, this.initial = 0});

  final List<HeroEntry> heroes;
  final int initial;

  @override
  State<HeroDetailScreen> createState() => _HeroDetailScreenState();
}

class _HeroDetailScreenState extends State<HeroDetailScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initial,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      backgroundColor: KamColors.leatherDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.heroes.length,
            // Arka plan sayfayla birlikte kayar: her kahraman kendi
            // takımının sahnesinde durur.
            itemBuilder: (_, i) => Stack(
              fit: StackFit.expand,
              children: [
                _TeamBackdrop(team: widget.heroes[i].team),
                _HeroPage(hero: widget.heroes[i]),
              ],
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: KamIconButton(
                  asset: UiAsset.iconBack,
                  icon: Icons.arrow_back,
                  tooltip: l.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Takımın sahnesi ve üstte başlık okunsun diye hafif kararma. Takımın
/// görseli yoksa Yer'in bozkırı kullanılır.
class _TeamBackdrop extends StatelessWidget {
  const _TeamBackdrop({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final asset = switch (team) {
      Team.gok => UiAsset.heroDetailBackgroundGok,
      Team.yeralti => UiAsset.heroDetailBackgroundYeralti,
      _ => UiAsset.heroDetailBackground,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        AssetOr(
          UiAssets.instance.has(asset) ? asset : UiAsset.heroDetailBackground,
          fit: BoxFit.cover,
          fallback: const KamBackdrop(asset: UiAsset.homeBackgroundS1),
        ),
        // Üstte başlık okunsun diye hafif kararma.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xAA0A0705), Color(0x000A0705)],
              stops: [0, 0.2],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroPage extends StatefulWidget {
  const _HeroPage({required this.hero});

  final HeroEntry hero;

  @override
  State<_HeroPage> createState() => _HeroPageState();
}

class _HeroPageState extends State<_HeroPage> {
  int _tier = 1;

  @override
  void initState() {
    super.initState();
    HeroProgress.loadAll();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HeroProgress.listenable,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        final header = _Header(hero: widget.hero, tier: _tier);
        final stage = _Stage(hero: widget.hero, tier: _tier);
        final panel = _BottomPanel(
          hero: widget.hero,
          tier: _tier,
          onTier: (t) => setState(() => _tier = t),
        );
        // Kısa ekranda (yatay telefon, küçük telefon) her şey kayar.
        if (h < 640) {
          return SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    children: [
                      header,
                      SizedBox(height: 220, child: stage),
                      panel,
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        // Arka planın ritüel çemberi ekranın ~%55'inde: kahramanın ayakları
        // oraya basar, alttaki koyu bölgeye panel oturur.
        final panelH = (h * 0.42).clamp(280.0, 480.0);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                SafeArea(bottom: false, child: header),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: h * 0.025),
                    child: stage,
                  ),
                ),
                SizedBox(
                  height: panelH,
                  child: SingleChildScrollView(child: panel),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.hero, required this.tier});

  final HeroEntry hero;
  final int tier;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final tierName = hero.tierNames?[tier - 1];
    return Padding(
      // Solda geri butonu için yer.
      padding: const EdgeInsets.fromLTRB(60, 10, 60, 0),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              kamUpper(context, hero.name(l)),
              maxLines: 1,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 26,
                letterSpacing: 2,
                color: KamColors.gold,
                shadows: [Shadow(color: Color(0xCC000000), blurRadius: 8)],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            tierName == null
                ? l.tierN(tier)
                : '${['I', 'II', 'III'][tier - 1]} · $tierName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              letterSpacing: 1,
              color: KamColors.bone,
              shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6)],
            ),
          ),
          const SizedBox(height: 6),
          _LevelBar(heroId: hero.id),
          const SizedBox(height: 6),
          _BondHpBars(hero: hero),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              _Tag(
                icon: Icons.terrain,
                label: teamLabel(l, hero.team),
                color: teamTint(hero.team),
              ),
              _Tag(
                icon: elementIcon(hero.element),
                label: elementLabel(l, hero.element),
                color: elementTint(hero.element),
              ),
              _Tag(
                icon: roleIcon(hero.role),
                label: roleLabel(l, hero.role),
                color: KamColors.gold,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Seviye ve bir sonraki seviyeye XP ilerlemesi (ince köz çubuğu).
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.heroId});

  final String heroId;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final xp = HeroXp.instance.xpOf(heroId);
    final level = levelForXp(xp);
    final maxed = level >= XpRules.maxLevel;
    final into = maxed ? 1 : xp - xpForLevel(level);
    final need = maxed ? 1 : xpToNext(level);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.heroLevel(level),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: KamColors.gold,
                    shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6)],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  maxed ? l.heroMaxLevel : l.heroXpProgress(into, need),
                  style: const TextStyle(
                    fontSize: 11,
                    color: KamColors.bone,
                    shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6)],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: const Color(0xAA1A0F0A),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: KamColors.bronze, width: 0.8),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (into / need).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: KamColors.ember,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uyum, mizaç, savaş dışı can ve bir sonraki kademenin eşiği.
class _BondHpBars extends StatefulWidget {
  const _BondHpBars({required this.hero});

  final HeroEntry hero;

  @override
  State<_BondHpBars> createState() => _BondHpBarsState();
}

class _BondHpBarsState extends State<_BondHpBars> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Can saniyede 25 dolar: çubuk canlı aksın.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final def = widget.hero.def;
    final id = widget.hero.id;
    final bond = HeroBond.instance.displayOf(id);
    final temper = switch (temperamentOf(id)) {
      Temperament.sadik => l.temperamentLoyal,
      Temperament.dengeli => l.temperamentBalanced,
      Temperament.asi => l.temperamentRebel,
    };
    final maxHp = HeroProgress.maxHp(def);
    final hp = HeroProgress.hp(def);
    final full = hp >= maxHp;
    final owned = HeroProgress.ownedTier(id);
    const small = TextStyle(
      fontSize: 11,
      color: KamColors.bone,
      shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6)],
    );
    Widget bar(double v, Color c) => Container(
      height: 5,
      decoration: BoxDecoration(
        color: const Color(0xAA1A0F0A),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: KamColors.bronze, width: 0.8),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: v.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${l.heroBond(bond)} · $temper', style: small),
          ),
          const SizedBox(height: 2),
          bar(bond / BondRules.max, const Color(0xFF8A6BB0)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.heroHp(hp, maxHp), style: small),
                if (!full) ...[
                  const SizedBox(width: 8),
                  Text(
                    l.heroHpFullIn(
                      HeroHealth.instance.timeToFull(id, maxHp).inSeconds,
                    ),
                    style: small,
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => HeroHealth.instance.fill(id),
                    child: Text(
                      l.heroHpRefill,
                      style: small.copyWith(
                        color: KamColors.gold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 2),
          bar(maxHp == 0 ? 1 : hp / maxHp, KamColors.kilimRed),
          if (owned < 3) ...[
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                l.heroNextTier(
                  owned + 1,
                  XpRules.tierLevels[owned],
                  KamRules.tierGate[owned],
                ),
                style: small.copyWith(color: KamColors.gold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
    decoration: BoxDecoration(
      color: const Color(0xCC120D09),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.8)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: KamColors.bone),
        ),
      ],
    ),
  );
}

/// Ortadaki sahne: kahraman ayaklarıyla alttan hizalı, kademe değişince
/// yumuşak geçiş.
class _Stage extends StatelessWidget {
  const _Stage({required this.hero, required this.tier});

  final HeroEntry hero;
  final int tier;

  @override
  Widget build(BuildContext context) {
    final art = hero.art(tier);
    final Widget child = art == null
        ? HeroArtPlaceholder(key: ValueKey(hero.id), hero: hero)
        : Image.asset(
            art,
            key: ValueKey(art),
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            gaplessPlayback: true,
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        // Ayakların altında köz/ruh ışığı.
        Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            widthFactor: 0.8,
            heightFactor: 0.16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    teamTint(hero.team).withValues(alpha: 0.28),
                    teamTint(hero.team).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.94, end: 1.0).animate(a),
                alignment: Alignment.bottomCenter,
                child: c,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              alignment: Alignment.bottomCenter,
              children: [...previous, ?current],
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.hero,
    required this.tier,
    required this.onTier,
  });

  final HeroEntry hero;
  final int tier;
  final ValueChanged<int> onTier;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final level = HeroXp.instance.levelOf(hero.id);
    final s = hero.stats(
      tier,
      level: level,
      bond: HeroBond.instance.statFactorOf(hero.id),
    );
    final def = hero.def;
    void soon() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(l.heroTrainingSoon));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TierSelector(hero: hero, tier: tier, onTier: onTier),
          const SizedBox(height: 10),
          Row(
            children: [
              _StatTile(Icons.favorite, l.statHp, s.hp, KamColors.kilimRed),
              _StatTile(
                Icons.colorize,
                l.statAttack,
                s.attack,
                KamColors.ember,
              ),
              _StatTile(Icons.shield, l.statDefense, s.defense, KamColors.bone),
              _StatTile(
                Icons.shield_moon,
                l.heroPower,
                hero.power(
                  tier,
                  level: level,
                  bond: HeroBond.instance.statFactorOf(hero.id),
                ),
                KamColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionTitle(l.heroPassives),
          _PassiveEffects(hero: hero, tier: tier),
          const SizedBox(height: 12),
          SectionTitle(l.heroAbilities),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, t) in [def.toz1, def.toz2].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _AbilityCard(
                      slot: l.tozLabel(i + 1),
                      icon: i == 0 ? Icons.bolt : Icons.whatshot,
                      name: t == null ? '—' : tozLabel(l, t.id),
                      description: t == null ? null : tozDescription(l, t),
                      cost: t?.kutCost,
                      cooldown: t?.cooldown,
                      unlockTier: i + 2,
                      tier: tier,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hero.draft) ...[
            const SizedBox(height: 8),
            Text(
              l.heroDraft,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: KamColors.boneDim,
              ),
            ),
          ],
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: KamButton(
              label: l.heroTraining,
              icon: Icons.fitness_center,
              kind: KamButtonKind.secondary,
              onPressed: soon,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hep açık etkiler: kahramanın kendi pasifi, takımının erdemi ve kusuru,
/// elementinin üstünlük/zayıflık/besleme ilişkisi.
class _PassiveEffects extends StatelessWidget {
  const _PassiveEffects({required this.hero, required this.tier});

  final HeroEntry hero;
  final int tier;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = hero.def.passive;
    final el = elementTraits(l, hero.element);
    return Column(
      children: [
        TraitRow(
          icon: Icons.auto_awesome,
          color: KamColors.gold,
          label: l.heroOwnPassive,
          name: p == null ? null : passiveLabel(l, p.id),
          body: p == null ? l.heroNoPassive : passiveDescription(l, p, tier),
        ),
        TeamTraits(team: hero.team),
        TraitRow(
          icon: elementIcon(hero.element),
          color: elementTint(hero.element),
          label: l.elementTitle,
          name: elementLabel(l, hero.element),
          body: '${el.strong}\n${el.weak}\n${el.fed}',
        ),
      ],
    );
  }
}

class _TierSelector extends StatelessWidget {
  const _TierSelector({
    required this.hero,
    required this.tier,
    required this.onTier,
  });

  final HeroEntry hero;
  final int tier;
  final ValueChanged<int> onTier;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Row(
      children: [
        for (var t = 1; t <= 3; t++) ...[
          if (t > 1) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: t == tier,
              child: GestureDetector(
                onTap: () => onTier(t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: t == tier
                        ? KamColors.emberDark.withValues(alpha: 0.55)
                        : const Color(0xCC120D09),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: t == tier ? KamColors.ember : KamColors.bronzeDark,
                      width: t == tier ? 1.8 : 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        ['I', 'II', 'III'][t - 1],
                        style: TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: t == tier ? KamColors.gold : KamColors.boneDim,
                        ),
                      ),
                      Text(
                        hero.tierNames?[t - 1] ?? l.tierN(t),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: t == tier ? KamColors.bone : KamColors.boneDim,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.icon, this.label, this.value, this.color);

  final IconData icon;
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      decoration: BoxDecoration(
        color: const Color(0xD9120D09),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: KamColors.bronzeDark),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$value',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: KamColors.bone,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: KamColors.boneDim),
          ),
        ],
      ),
    ),
  );
}

/// Pasif ya da Töz kartı; basınca açıklaması açılır. Kademesi gelmeyen
/// kart sönük ve kilitli görünür.
class _AbilityCard extends StatelessWidget {
  const _AbilityCard({
    required this.slot,
    required this.icon,
    required this.name,
    required this.description,
    required this.unlockTier,
    required this.tier,
    this.cost,
    this.cooldown,
  });

  final String slot;
  final IconData icon;
  final String name;
  final String? description;
  final int unlockTier;
  final int tier;
  final int? cost;
  final int? cooldown;

  bool get _locked => tier < unlockTier;

  void _open(BuildContext context) {
    final l = L.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: KamPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: KamColors.gold, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot,
                            style: const TextStyle(
                              fontSize: 12,
                              color: KamColors.boneDim,
                            ),
                          ),
                          Text(
                            kamUpper(context, name),
                            style: const TextStyle(
                              fontFamily: KamFonts.title,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              color: KamColors.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (description != null)
                  Text(
                    description!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: KamColors.bone,
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (cost != null) _meta(Icons.blur_on, l.kutCost(cost!)),
                    if (cooldown != null)
                      _meta(Icons.hourglass_bottom, l.cooldownSira(cooldown!)),
                    _meta(
                      _locked ? Icons.lock : Icons.lock_open,
                      l.unlocksAtTier(unlockTier),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _mini(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: KamColors.gold),
      const SizedBox(width: 2),
      Text(text, style: const TextStyle(fontSize: 10.5, color: KamColors.bone)),
    ],
  );

  static Widget _meta(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: KamColors.gold),
      const SizedBox(width: 4),
      Text(text, style: const TextStyle(fontSize: 12.5, color: KamColors.bone)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Semantics(
      button: true,
      label: '$slot: $name',
      child: GestureDetector(
        onTap: description == null ? null : () => _open(context),
        child: Opacity(
          opacity: _locked ? 0.55 : 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: _locked ? KamColors.bronzeDark : KamColors.bronze,
                width: 1.5,
              ),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [KamColors.leatherLight, Color(0xF0120D09)],
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF120D09),
                    border: Border.all(color: KamColors.gold, width: 1.2),
                  ),
                  child: Icon(
                    _locked ? Icons.lock : icon,
                    size: 18,
                    color: _locked ? KamColors.boneDim : KamColors.ember,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  slot,
                  style: const TextStyle(
                    fontSize: 10,
                    color: KamColors.boneDim,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    height: 1.15,
                    color: KamColors.gold,
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 4),
                if (_locked)
                  Text(
                    l.unlocksAtTier(unlockTier),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: KamColors.bone),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      if (cost != null) _mini(Icons.blur_on, l.kutCost(cost!)),
                      if (cooldown != null)
                        _mini(Icons.hourglass_bottom, '$cooldown'),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
