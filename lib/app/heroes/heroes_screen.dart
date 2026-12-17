import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'hero_catalog.dart';
import 'hero_detail_screen.dart';
import 'trait_row.dart';
import '../../sandbox/battle_hud.dart' show HeroFrameCard;

/// Kahramanlar sekmesi (ana kabuğun içinde): takım süzgeci ve 18 kahramanın
/// kart ızgarası. Karta basınca kahraman detay ekranı açılır; detayda sağa
/// sola kaydırarak süzülen listede gezilir.
class HeroesTab extends StatefulWidget {
  const HeroesTab({super.key});

  @override
  State<HeroesTab> createState() => _HeroesTabState();
}

class _HeroesTabState extends State<HeroesTab> {
  Team? _team;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final list = [
      for (final h in heroCatalog)
        if (_team == null || h.team == _team) h,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Telefonda 3 sütun, genişledikçe artar; kart ~120-160 nokta.
        final columns = (box.maxWidth / 140).floor().clamp(3, 7);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final t in const <Team?>[
                            null,
                            Team.yer,
                            Team.gok,
                            Team.yeralti,
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _FilterChip(
                                label: t == null
                                    ? l.filterAll
                                    : teamLabel(l, t),
                                color: t == null ? KamColors.gold : teamTint(t),
                                selected: _team == t,
                                onTap: () {
                                  Sfx.instance.play(SfxSound.tiklama);
                                  setState(() => _team = t);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // Takım erdem/kusurları ve element döngüleri.
                  IconButton(
                    tooltip: l.teamRulesInfo,
                    icon: const Icon(Icons.info_outline, color: KamColors.gold),
                    onPressed: () {
                      Sfx.instance.play(SfxSound.tiklama);
                      showTeamRulesSheet(context);
                    },
                  ),
                ],
              ),
            ),
            // Seçili takımın erdemi ve kusuru.
            if (_team != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 0),
                child: TeamTraits(team: _team!),
              ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  // Savaştaki takım çerçeveli kartla aynı oran.
                  childAspectRatio: HeroFrameCard.available
                      ? 1 / HeroFrameCard.ratio
                      : 0.72,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => HeroCard(
                  hero: list[i],
                  onTap: () {
                    Sfx.instance.play(SfxSound.kartSec);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            HeroDetailScreen(heroes: list, initial: i),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.28)
                : const Color(0xCC120D09),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected ? color : KamColors.bronzeDark,
              width: selected ? 1.8 : 1.2,
            ),
          ),
          child: Text(
            kamUpper(context, label),
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 1.2,
              color: selected ? KamColors.bone : KamColors.boneDim,
            ),
          ),
        ),
      ),
    );
  }
}

/// Izgaradaki kahraman kartı: görsel (yoksa takım renginde yer tutucu),
/// ad, rol ve element; altta takım renginde şerit.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.hero, required this.onTap});

  final HeroEntry hero;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final tint = teamTint(hero.team);
    final art = hero.art(1);
    if (HeroFrameCard.available) {
      // Savaşın kart görünümüyle aynı tasarım (Murat 17 Ara).
      return Semantics(
        button: true,
        label: hero.name(l),
        child: GestureDetector(
          onTap: onTap,
          child: HeroFrameCard(
            team: hero.team,
            element: hero.element,
            role: hero.role,
            name: hero.name(l),
            art: art,
            focus: art == null ? null : hero.cardFocus,
            subtitle: roleLabel(l, hero.role),
            placeholder: _ArtPlaceholder(hero: hero, compact: true),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: hero.name(l),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: KamColors.bronze, width: 1.6),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(KamColors.leatherLight, tint, 0.22)!,
                KamColors.leatherDeep,
              ],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Arkada hafif ruh ışığı.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, 0.3),
                          radius: 0.8,
                          colors: [
                            tint.withValues(alpha: 0.30),
                            tint.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                    if (art != null)
                      // 1. kademe görselinde kahramanın başına yakınlaşır
                      // (HeroEntry.cardFocus); odak yoksa görselin tamamı.
                      LayoutBuilder(
                        builder: (context, box) {
                          final f = hero.cardFocus;
                          if (f == null) {
                            return Image.asset(
                              art,
                              cacheWidth: 600,
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                            );
                          }
                          final ih = box.maxHeight * f.height;
                          final iw = ih * f.aspect;
                          return ClipRect(
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned(
                                  left: box.maxWidth * 0.5 - iw * f.x,
                                  top: box.maxHeight * f.anchor - ih * f.y,
                                  width: iw,
                                  height: ih,
                                  child: Image.asset(art, cacheWidth: 600),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    else
                      _ArtPlaceholder(hero: hero, compact: true),
                    Positioned(
                      left: 4,
                      top: 4,
                      child: _RoundBadge(
                        icon: elementIcon(hero.element),
                        color: elementTint(hero.element),
                        tooltip: elementLabel(l, hero.element),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: _RoundBadge(
                        icon: roleIcon(hero.role),
                        color: KamColors.gold,
                        tooltip: roleLabel(l, hero.role),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
                decoration: BoxDecoration(
                  color: const Color(0xE6120D09),
                  border: Border(top: BorderSide(color: tint, width: 2)),
                ),
                child: Column(
                  children: [
                    Text(
                      kamUpper(context, hero.name(l)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: KamColors.gold,
                      ),
                    ),
                    Text(
                      roleLabel(l, hero.role),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: KamColors.boneDim,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundBadge extends StatelessWidget {
  const _RoundBadge({
    required this.icon,
    required this.color,
    required this.tooltip,
  });

  final IconData icon;
  final Color color;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xDD120D09),
        border: Border.all(color: color.withValues(alpha: 0.9), width: 1.2),
      ),
      child: Icon(icon, size: 13, color: color),
    ),
  );
}

/// Görseli olmayan kahraman: takım renginde tamga halkası ve baş harf.
class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder({required this.hero, this.compact = false});

  final HeroEntry hero;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tint = teamTint(hero.team);
    final name = hero.name(L.of(context));
    return Center(
      child: FractionallySizedBox(
        widthFactor: compact ? 0.62 : 0.5,
        child: AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: tint.withValues(alpha: 0.7),
                width: compact ? 2 : 3,
              ),
              gradient: RadialGradient(
                colors: [tint.withValues(alpha: 0.25), const Color(0x00000000)],
              ),
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  kamUpper(context, name.characters.first),
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 40,
                    color: tint.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Detay ekranı da aynı yer tutucuyu kullanır.
class HeroArtPlaceholder extends StatelessWidget {
  const HeroArtPlaceholder({super.key, required this.hero});

  final HeroEntry hero;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: _ArtPlaceholder(hero: hero)),
        const SizedBox(height: 6),
        Text(
          l.heroArtSoon,
          style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
        ),
      ],
    );
  }
}
