import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../audio/sfx.dart';
import '../economy/economy_rules.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/notice_badge.dart';
import '../widgets/parchment.dart';
import 'hero_bond.dart';
import 'hero_catalog.dart';
import 'hero_detail_screen.dart';
import 'hero_progress.dart';
import 'hero_shards.dart';
import 'hero_xp.dart';
import 'trait_row.dart';
import '../../sandbox/battle_hud.dart' show HeroFrameCard;
import '../analytics/play_log.dart';

/// Kahramanlar sekmesi (ana kabuğun içinde): takım süzgeci ve 18 kahramanın
/// kart ızgarası. Karta basınca kahraman detay ekranı açılır; detayda sağa
/// sola kaydırarak süzülen listede gezilir.
class HeroesTab extends StatefulWidget {
  const HeroesTab({super.key});

  @override
  State<HeroesTab> createState() => _HeroesTabState();
}

/// Kahramanlar listesinin sıralaması (Murat 17 Ara).
enum HeroSort { team, name, power, level, hp, attack, defense, role, element }

class _HeroesTabState extends State<HeroesTab> {
  Team? _team;

  static const _sortKey = 'heroSort';

  /// Oyuncunun son seçimi; hiç seçmediyse güçlüden zayıfa (Murat 1 Ocak).
  HeroSort get _sort =>
      HeroSort.values.asNameMap()[GameServer.instance.setting(_sortKey)] ??
      HeroSort.power;

  String _sortLabel(L l, HeroSort s) => switch (s) {
    HeroSort.team => l.sortTeam,
    HeroSort.name => l.sortName,
    HeroSort.power => l.heroPower,
    HeroSort.level => l.sortLevel,
    HeroSort.hp => l.statHp,
    HeroSort.attack => l.statAttack,
    HeroSort.defense => l.statDefense,
    HeroSort.role => l.sortRole,
    HeroSort.element => l.sortElement,
  };

  /// Sıralanan değer kartın alt satırında görünsün (sayısal sıralamalarda).
  String? _sortValue(L l, HeroEntry h) {
    final tier = HeroProgress.ownedTier(h.id);
    final level = HeroProgress.level(h.id);
    final bond = HeroBond.instance.statFactorOf(h.id);
    Stats st() => h.stats(
      tier,
      level: level,
      bond: bond,
      bonusStars: HeroProgress.bonusStars(h.id),
    );
    return switch (_sort) {
      HeroSort.power =>
        '${l.heroPower} ${kamNum(h.power(tier, level: level, bond: bond, bonusStars: HeroProgress.bonusStars(h.id)))}',
      HeroSort.level => l.heroLevel(level),
      HeroSort.hp => '${l.statHp} ${kamNum(st().hp)}',
      HeroSort.attack => '${l.statAttack} ${kamNum(st().attack)}',
      HeroSort.defense => '${l.statDefense} ${st().defense}',
      HeroSort.element => elementLabel(l, h.element),
      _ => null,
    };
  }

  List<HeroEntry> _sorted(L l, List<HeroEntry> list) {
    num key(HeroEntry h) {
      final tier = HeroProgress.ownedTier(h.id);
      final level = HeroProgress.level(h.id);
      final bond = HeroBond.instance.statFactorOf(h.id);
      Stats st() => h.stats(
        tier,
        level: level,
        bond: bond,
        bonusStars: HeroProgress.bonusStars(h.id),
      );
      return switch (_sort) {
        HeroSort.power => h.power(
          tier,
          level: level,
          bond: bond,
          bonusStars: HeroProgress.bonusStars(h.id),
        ),
        HeroSort.level => HeroXp.instance.xpOf(h.id),
        HeroSort.hp => st().hp,
        HeroSort.attack => st().attack,
        HeroSort.defense => st().defense,
        HeroSort.role => h.role.index,
        HeroSort.element => h.element.index,
        _ => 0,
      };
    }

    final order = {for (final (i, h) in heroCatalog.indexed) h.id: i};
    final out = [...list];
    out.sort((a, b) {
      // Açılmayı bekleyenler en önde, gözden kaçmasın.
      final wa = HeroProgress.canOpen(a.id), wb = HeroProgress.canOpen(b.id);
      if (wa != wb) return wa ? -1 : 1;
      // Sahip olunanlar önde; hikayede kazanılacaklar arkada, kilitli.
      final oa = HeroProgress.owns(a.id), ob = HeroProgress.owns(b.id);
      if (oa != ob) return oa ? -1 : 1;
      // Tanınmayanlar en sonda, sabit sırada (sıralama bilgi sızdırmasın).
      final ra = HeroProgress.revealed(a.id), rb = HeroProgress.revealed(b.id);
      if (ra != rb) return ra ? -1 : 1;
      if (!ra) return order[a.id]!.compareTo(order[b.id]!);
      final c = switch (_sort) {
        HeroSort.team => 0,
        HeroSort.name => a.name(l).compareTo(b.name(l)),
        // Rol ve element gruplar: artan; statlar: güçlüden zayıfa.
        HeroSort.role || HeroSort.element => key(a).compareTo(key(b)),
        _ => key(b).compareTo(key(a)),
      };
      return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
    });
    return out;
  }

  Future<void> _pickSort() async {
    final l = L.of(context);
    Sfx.instance.play(SfxSound.tiklama);
    final picked = await showParchmentSheet<HeroSort>(
      context,
      title: kamUpper(context, l.sortTitle),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          for (final s in HeroSort.values)
            ParchmentRow(
              title: _sortLabel(l, s),
              leading: Icon(
                s == _sort
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: s == _sort ? KamColors.kilimRed : KamColors.inkDim,
              ),
              onTap: () => Navigator.of(ctx).pop(s),
            ),
        ],
      ),
    );
    if (picked == null || picked == _sort) return;
    unawaited(GameServer.instance.saveSetting(_sortKey, picked.name));
    if (mounted) setState(() {});
  }

  Widget _filter(L l, Team? t) {
    final selected = _team == t;
    final label = t == null ? l.filterAll : teamLabel(l, t);
    final emblem = t == null ? null : teamEmblemAsset(t);
    return KamFrame(
      selected: selected,
      semanticLabel: label,
      padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
      onTap: () {
        Sfx.instance.play(SfxSound.tiklama);
        setState(() => _team = t);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (emblem != null && UiAssets.instance.has(emblem)) ...[
            Image.asset(emblem.path, width: 20, height: 20, cacheWidth: 64),
            const SizedBox(width: 6),
          ],
          Text(
            kamUpper(context, label),
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 1.1,
              color: selected ? KamColors.gold : KamColors.boneDim,
              shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HeroProgress.listenable,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final l = L.of(context);
    final list = _sorted(l, [
      for (final h in heroCatalog)
        if (_team == null || h.team == _team) h,
    ]);
    final known = [
      for (final h in list)
        if (HeroProgress.revealed(h.id)) h,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Telefonda 3 sütun, genişledikçe artar; kart ~120-160 nokta.
        final columns = (box.maxWidth / 140).floor().clamp(3, 7);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in const <Team?>[
                      null,
                      Team.yer,
                      Team.gok,
                      Team.yeralti,
                    ]) ...[_filter(l, t), const SizedBox(width: 6)],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Sıralama: parşömenden seçilir.
                  Flexible(
                    child: KamFrame(
                      semanticLabel: l.sortTitle,
                      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                      onTap: _pickSort,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SlotIcon(
                            UiAsset.iconSort,
                            Icons.swap_vert,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${l.sortTitle}: ${_sortLabel(l, _sort)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: KamFonts.title,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: KamColors.bone,
                                shadows: [
                                  Shadow(
                                    color: Color(0xCC000000),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Takım erdem/kusurları ve element döngüleri.
                  KamFrame(
                    semanticLabel: l.teamRulesInfo,
                    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                    onTap: () {
                      Sfx.instance.play(SfxSound.tiklama);
                      showTeamRulesSheet(context);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.menu_book,
                          size: 17,
                          color: KamColors.gold,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l.rulesShort,
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: KamColors.bone,
                            shadows: [
                              Shadow(color: Color(0xCC000000), blurRadius: 4),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Seçili takımın erdemi ve kusuru.
            if (_team != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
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
                itemBuilder: (context, i) => !HeroProgress.revealed(list[i].id)
                    ? VeiledHeroCard(hero: list[i])
                    : HeroCard(
                        hero: list[i],
                        owned: HeroProgress.owns(list[i].id),
                        ready: HeroProgress.ready(list[i].id),
                        subtitle: HeroProgress.owns(list[i].id)
                            ? _sortValue(l, list[i])
                            : HeroProgress.canOpen(list[i].id)
                            ? tx('Açılmaya hazır', 'Ready to unlock')
                            : l.heroLocked,
                        onTap: () {
                          Sfx.instance.play(SfxSound.kartSec);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              settings: const Seen('kahraman'),
                              builder: (_) =>
                                  HeroDetailScreen(heroes: known, initial: i),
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

/// Yan hikayesi henüz açılmamış kahraman (Murat 24 Ara): karanlık siluet ve
/// "?"; adı, görseli ve bilgileri görünmez. Biriken parçası altta yazar ki
/// oyuncu parçanın kaybolmadığını görsün.
class VeiledHeroCard extends StatelessWidget {
  const VeiledHeroCard({super.key, required this.hero, this.compact = false});

  final HeroEntry hero;

  /// Envanterdeki küçük kart: parça sayısı kartın altında ayrıca yazar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final have = HeroShards.instance.shardsOf(hero.id);
    final art = hero.art(1);
    return Semantics(
      button: true,
      label: tx('Gizli kahraman', 'Hidden hero'),
      child: GestureDetector(
        onTap: () {
          Sfx.instance.play(SfxSound.tiklama);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              parchmentSnack(
                tx(
                  'Bu kahraman yan hikayesi açılınca ortaya çıkar.',
                  'This hero appears once their side story opens.',
                ),
              ),
            );
        },
        child: HeroFrameCard(
          team: hero.team,
          element: hero.element,
          role: hero.role,
          name: '?',
          art: art,
          focus: hero.cardFocus,
          compact: compact,
          veiled: true,
          subtitle: compact || have == 0
              ? null
              : L.of(context).heroShardsUnlock(have, EconomyRules.unlockShards),
        ),
      ),
    );
  }
}

/// Izgaradaki kahraman kartı: görsel (yoksa takım renginde yer tutucu),
/// ad, rol ve element; altta takım renginde şerit.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.hero,
    required this.onTap,
    this.subtitle,
    this.owned = true,
    this.ready = false,
  });

  final HeroEntry hero;
  final VoidCallback onTap;

  /// Sahip olunmayan kahraman soluk ve gri, kilitli gösterilir.
  final bool owned;

  /// Açılmayı ya da kademe atlamayı bekliyor: köşede rozet.
  final bool ready;

  /// Rol yerine alt satırda gösterilecek metin (ör. sıralanan stat).
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final tint = teamTint(hero.team);
    // Portre sahip olunan son kademenin görseli (Murat 18 Ara); kart odağı
    // 1. kademe görseline göre ayarlı, üst kademede görselin tamamı.
    final tier = owned ? HeroProgress.ownedTier(hero.id) : 1;
    final art = hero.art(tier);
    final focus = art == hero.art(1) ? hero.cardFocus : null;
    if (HeroFrameCard.available) {
      // Savaşın kart görünümüyle aynı tasarım (Murat 17 Ara).
      Widget card = HeroFrameCard(
        team: hero.team,
        element: hero.element,
        role: hero.role,
        name: hero.name(l),
        art: art,
        focus: art == null ? null : focus,
        subtitle: subtitle ?? roleLabel(l, hero.role),
        placeholder: _ArtPlaceholder(hero: hero, compact: true),
        locked: !owned,
      );
      if (!owned) card = _Locked(ready: ready, child: card);
      if (ready) {
        card = Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            card,
            const Positioned(top: -4, right: -4, child: NoticeBadge.mark()),
          ],
        );
      }
      return Semantics(
        button: true,
        label: [
          hero.name(l),
          if (ready)
            owned
                ? tx('Kademe atlamaya hazır', 'Ready to tier up')
                : tx('Açılmaya hazır', 'Ready to unlock')
          else if (!owned)
            l.heroLocked,
        ].join(', '),
        child: GestureDetector(onTap: onTap, child: card),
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
                          final f = focus;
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
                        fontFamily: KamFonts.title,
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

/// Kilitli kahraman: gri, soluk, ortada kilit; açılabiliyorsa kilit açık ve
/// altın.
class _Locked extends StatelessWidget {
  const _Locked({required this.child, this.ready = false});

  final bool ready;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: Center(
            child: Icon(
              ready ? Icons.lock_open : Icons.lock,
              size: ready ? 34 : 28,
              color: ready ? KamColors.gold : KamColors.boneDim,
            ),
          ),
        ),
      ],
    );
  }
}
