/// Takım seçiminde kahramanın ne yaptığı: pasifi ve iki Töz'ü.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/heroes/hero_catalog.dart';
import '../app/heroes/trait_row.dart';
import '../app/l10n/gen/app_localizations.dart';
import '../app/l10n/tx.dart';
import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'texts.dart';

/// [tier]: kahramanın savaşa gireceği kademe; pasifin değeri ona göre
/// yazılır, açılmamış Töz'ün hangi kademede geleceği söylenir.
Future<void> showHeroInfoSheet(
  BuildContext context,
  HeroDef def, {
  required int tier,
}) => showParchmentSheet<void>(
  context,
  title: kamUpper(context, heroDisplayName(def.id)),
  builder: (context) {
    final l = L.of(context);
    final passive = def.passive;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${teamName(def.team)} · ${elementName(def.element)} · '
            '${roleName(def.role)} · ${l.tierN(tier)}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontSize: 12,
              color: KamColors.inkDim,
            ),
          ),
          const SizedBox(height: 4),
          TraitRow(
            icon: Icons.auto_awesome,
            color: KamColors.kilimRed,
            label: tx('Pasif', 'Passive'),
            name: passive == null ? null : passiveLabel(l, passive.id),
            body: passive == null
                ? l.heroNoPassive
                : passiveDescription(l, passive, tier),
            parchment: true,
          ),
          for (final (i, toz) in [def.toz1, def.toz2].indexed)
            if (toz != null)
              TraitRow(
                icon: tier < i + 2
                    ? Icons.lock
                    : (i == 0 ? Icons.bolt : Icons.whatshot),
                color: KamColors.kilimRed,
                label: l.tozLabel(i + 1),
                name: tozLabel(l, toz.id),
                body: tozDescription(l, toz),
                note: [
                  l.kutCost(toz.kutCost),
                  l.cooldownSira(toz.cooldown),
                  if (tier < i + 2) l.unlocksAtTier(i + 2),
                  // Satır yalnız ayraçta kırılsın.
                ].map((p) => p.replaceAll(' ', '\u00a0')).join(' · '),
                parchment: true,
              ),
        ],
      ),
    );
  },
);

/// Kartın köşesindeki bilgi simgesi: bronz halkalı "i". Dokunma alanı
/// simgeden geniştir.
class HeroInfoButton extends StatelessWidget {
  const HeroInfoButton({super.key, required this.name, required this.onTap});

  static const double touch = 40;

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tx('$name: pasif ve Töz’ler', '$name: passive and Töz'),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: touch,
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xF2201209),
              border: Border.all(color: const Color(0xFFE3B65C), width: 1.6),
              boxShadow: const [
                BoxShadow(color: Colors.black87, blurRadius: 4),
              ],
            ),
            child: const Text(
              'i',
              style: TextStyle(
                // Cinzel küçük harfi büyük İ gibi çiziyor.
                fontFamily: 'NotoSans',
                fontWeight: FontWeight.w900,
                fontSize: 15,
                height: 1.1,
                color: KamColors.gold,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
