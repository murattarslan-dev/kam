/// Takılan Töz'lerin arayüzü (Murat 19 Ara): kahraman detayında yuvalar,
/// Envanter'de tarif kartları ve üretim.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../economy/toz_gear.dart';
import '../economy/wallet.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../research/research_texts.dart' show recipeSourceName;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'hero_catalog.dart';
import 'hero_progress.dart';

String gearName(L l, GearRecipe r) => switch (r.id) {
  'gear_koz_yuregi' => l.gearKozYuregi,
  'gear_pinar_gozu' => l.gearPinarGozu,
  'gear_kaya_sirti' => l.gearKayaSirti,
  'gear_kok_bagi' => l.gearKokBagi,
  'gear_bilenmis_demir' => l.gearBilenmisDemir,
  'gear_esinti' => l.gearEsinti,
  'gear_toprak_sesi' => l.gearToprakSesi,
  'gear_gok_oku' => l.gearGokOku,
  'gear_kara_su' => l.gearKaraSu,
  'gear_ata_yadigari' => tx('Ata Yadigârı', 'Ancestral Heirloom'),
  _ => r.id,
};

String gearDesc(L l, GearRecipe r) => switch (r.id) {
  'gear_koz_yuregi' => l.gearKozYuregiDesc,
  'gear_pinar_gozu' => l.gearPinarGozuDesc,
  'gear_kaya_sirti' => l.gearKayaSirtiDesc,
  'gear_kok_bagi' => l.gearKokBagiDesc,
  'gear_bilenmis_demir' => l.gearBilenmisDemirDesc,
  'gear_esinti' => l.gearEsintiDesc,
  'gear_toprak_sesi' => l.gearToprakSesiDesc,
  'gear_gok_oku' => l.gearGokOkuDesc,
  'gear_kara_su' => l.gearKaraSuDesc,
  'gear_ata_yadigari' => tx(
    'Saldırı, can ve savunma +%4.',
    'Attack, HP and defense +4%.',
  ),
  _ => '',
};

/// "Pasif" ya da "Elle · 3 Kut · savaşta bir kez".
String gearKind(L l, GearRecipe r) =>
    r.manual != null ? l.tozManualTag(r.manual!.kutCost) : l.tozPassiveTag;

/// Kime takılır: element ya da takım adı.
String gearFits(L l, GearRecipe r) => r.isUniversal
    ? tx('Her kahramana takılır', 'Fits every hero')
    : l.tozFitsFor(
        r.element != null ? elementLabel(l, r.element!) : teamLabel(l, r.team!),
      );

/// Töz simgesi: yuva görselinin içinde element simgesi ya da takım amblemi.
class GearIcon extends StatelessWidget {
  const GearIcon(this.recipe, {super.key, this.size = 52, this.dim = false});

  final GearRecipe? recipe;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final r = recipe;
    String? inner;
    if (r?.element case final e?) {
      inner = elementIconPath(e);
    } else if (r?.team case final t?) {
      final a = teamEmblemAsset(t);
      inner = UiAssets.instance.has(a) ? a.path : null;
    }
    return Opacity(
      opacity: dim ? 0.45 : 1,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: SlotIcon(
                r == null ? UiAsset.tozSocketLocked : UiAsset.tozSocket,
                Icons.circle_outlined,
                size: size,
              ),
            ),
            if (inner != null)
              Image.asset(inner, width: size * 0.46, height: size * 0.46),
          ],
        ),
      ),
    );
  }
}

/// Kahraman detayında Töz yuvaları: sahip olunan kademe kadar açık yuva;
/// boşa dokununca uyan Töz'ler, doluya dokununca sökme.
class TozSlots extends StatelessWidget {
  const TozSlots({super.key, required this.hero});

  final HeroEntry hero;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final owned = HeroProgress.owns(hero.id);
    final tier = owned ? HeroProgress.ownedTier(hero.id) : 0;
    final slots = owned ? TozForge.slotsFor(tier) : 0;
    final on = TozForge.instance.equippedOn(hero.id);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: _Slot(
                recipe: i < on.length ? on[i] : null,
                open: i < slots,
                lockedLabel: l.tozSlotLocked(i + 1),
                onTap: i >= slots
                    ? null
                    : () => i < on.length
                          ? _remove(context, on[i])
                          : _pick(context, tier),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context, GearRecipe r) async {
    final l = L.of(context);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheet) => _Sheet(
        title: gearName(l, r),
        children: [
          _RecipeInfo(recipe: r),
          const SizedBox(height: 12),
          Center(
            child: KamFrame(
              onTap: () => Navigator.of(sheet).pop(true),
              child: Text(kamUpper(context, l.tozRemove), style: _btn),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await TozForge.instance.unequip(hero.id, r.id);
  }

  Future<void> _pick(BuildContext context, int tier) async {
    final l = L.of(context);
    final forge = TozForge.instance;
    final choices = [
      for (final r in gearRecipes)
        if (forge.canEquip(hero.def, r, ownedTier: tier)) r,
    ];
    final picked = await showModalBottomSheet<GearRecipe>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheet) => _Sheet(
        title: l.tozPick,
        children: [
          if (choices.isEmpty)
            Text(
              l.tozNoneFits,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: KamColors.ink),
            ),
          for (final r in choices)
            InkWell(
              onTap: () => Navigator.of(sheet).pop(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _RecipeInfo(recipe: r),
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      await forge.equip(hero.def, picked, ownedTier: tier);
    }
  }
}

const _btn = TextStyle(
  fontFamily: KamFonts.title,
  fontWeight: FontWeight.w700,
  fontSize: 15,
  letterSpacing: 1.5,
  color: KamColors.gold,
  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
);

class _Slot extends StatelessWidget {
  const _Slot({
    required this.recipe,
    required this.open,
    required this.lockedLabel,
    this.onTap,
  });

  final GearRecipe? recipe;
  final bool open;
  final String lockedLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final r = recipe;
    final label = !open
        ? lockedLabel
        : (r == null ? l.tozSlotEmpty : gearName(l, r));
    return Semantics(
      button: onTap != null,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            if (open)
              GearIcon(r, size: 58)
            else
              const Opacity(
                opacity: 0.45,
                child: SlotIcon(UiAsset.tozSocketLocked, Icons.lock, size: 58),
              ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontSize: 11,
                color: r != null ? KamColors.gold : KamColors.boneDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Parşömen alt sayfa.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: ParchmentBox(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  kamUpper(context, title),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: KamColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Parşömende tarifin simgesi, adı, türü ve etkisi.
class _RecipeInfo extends StatelessWidget {
  const _RecipeInfo({required this.recipe});

  final GearRecipe recipe;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Row(
      children: [
        GearIcon(recipe, size: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gearName(l, recipe),
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: KamColors.ink,
                ),
              ),
              Text(
                '${gearKind(l, recipe)} · ${gearFits(l, recipe)}',
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontSize: 11,
                  color: KamColors.inkDim,
                ),
              ),
              Text(
                gearDesc(l, recipe),
                style: const TextStyle(fontSize: 13, color: KamColors.ink),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Envanter'de tarif kartı: simge, ad, etki, elde/takılı sayısı, bedel ve
/// "Üret" düğmesi.
class GearRecipeTile extends StatelessWidget {
  const GearRecipeTile({super.key, required this.recipe});

  final GearRecipe recipe;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final forge = TozForge.instance;
    final r = recipe;
    final can = forge.canCraft(r);
    final open = forge.isOpen(r);
    final w = Wallet.instance;
    Widget cost(Widget icon, int need, int have) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(dimension: 16, child: icon),
          const SizedBox(width: 2),
          Text(
            kamNum(need),
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: have >= need ? KamColors.bone : KamColors.ember,
            ),
          ),
        ],
      ),
    );
    Widget oreIcon(HeroElement e) {
      final p = 'assets/ui/icon_ore_${e.name}.webp';
      return UiAssets.instance.hasPath(p)
          ? Image.asset(p)
          : Icon(elementIcon(e), size: 14, color: elementTint(e));
    }

    return KamFrame(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          GearIcon(r, size: 50),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gearName(l, r),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: KamColors.gold,
                  ),
                ),
                Text(
                  '${gearKind(l, r)} · ${gearFits(l, r)}',
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 10.5,
                    color: KamColors.boneDim,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  gearDesc(l, r),
                  style: const TextStyle(fontSize: 12, color: KamColors.bone),
                ),
                if (!open)
                  Text(
                    tx(
                      'Hayat Ağacı: ${recipeSourceName(l, r.id) ?? ''}',
                      'Tree of Life: ${recipeSourceName(l, r.id) ?? ''}',
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: KamColors.ember,
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    cost(
                      const SlotIcon(UiAsset.iconAkce, Icons.toll, size: 16),
                      r.akce,
                      w.akce,
                    ),
                    for (final e in r.ore.entries)
                      cost(oreIcon(e.key), e.value, w.oreOf(e.key)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Büyük yazı boyunda taşmasın: sağ sütun sabit genişlikte küçülür.
          SizedBox(
            width: 92,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.tozHaveCount(
                      forge.copiesOf(r.id),
                      forge.equippedCount(r.id),
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 10.5,
                      color: KamColors.bone,
                    ),
                  ),
                  const SizedBox(height: 4),
                  KamFrame(
                    enabled: can,
                    semanticLabel: '${l.tozCraft} ${gearName(l, r)}',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await forge.craft(r);
                      messenger
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          parchmentSnack(
                            ok ? l.tozCrafted(gearName(l, r)) : l.tozNotEnough,
                          ),
                        );
                    },
                    child: Text(
                      kamUpper(
                        context,
                        open ? l.tozCraft : tx('Kilitli', 'Locked'),
                      ),
                      style: _btn.copyWith(
                        fontSize: 13,
                        color: can ? KamColors.gold : KamColors.boneDim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
