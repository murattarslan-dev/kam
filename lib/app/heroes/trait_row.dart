import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../widgets/kam_widgets.dart';
import 'hero_catalog.dart';

/// Bir pasif etki satırı: ikon, küçük etiket + ad, açıklama.
class TraitRow extends StatelessWidget {
  const TraitRow({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.body,
    this.name,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String? name;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
      decoration: BoxDecoration(
        color: const Color(0xD9120D09),
        // Renkli sol şerit: kenarlar farklı renkte, köşe yuvarlatılamaz.
        border: Border(
          left: BorderSide(color: color, width: 3),
          top: const BorderSide(color: KamColors.bronzeDark, width: 0.8),
          right: const BorderSide(color: KamColors.bronzeDark, width: 0.8),
          bottom: const BorderSide(color: KamColors.bronzeDark, width: 0.8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: label,
                        style: const TextStyle(
                          fontSize: 11,
                          color: KamColors.boneDim,
                        ),
                      ),
                      if (name != null) ...[
                        const TextSpan(text: '  '),
                        TextSpan(
                          text: kamUpper(context, name!),
                          style: TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: color,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: KamColors.bone,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const virtueColor = Color(0xFF6FBF8E);
const flawColor = Color(0xFFD9584E);

/// Takımın erdem ve kusur satırları.
class TeamTraits extends StatelessWidget {
  const TeamTraits({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final t = teamTraits(l, team);
    return Column(
      children: [
        TraitRow(
          icon: Icons.arrow_circle_up,
          color: virtueColor,
          label: l.teamVirtue,
          name: t.virtue,
          body: t.virtueDesc,
        ),
        TraitRow(
          icon: Icons.arrow_circle_down,
          color: flawColor,
          label: l.teamFlaw,
          name: t.flaw,
          body: t.flawDesc,
        ),
      ],
    );
  }
}

/// Üç takımın erdem/kusurları ve element döngüleri (Kahramanlar
/// ekranındaki bilgi butonundan).
void showTeamRulesSheet(BuildContext context) {
  final l = L.of(context);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          maxWidth: 560,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: KamPanel(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(l.teamRulesTitle),
                  for (final team in const [Team.yer, Team.gok, Team.yeralti])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              kamUpper(context, teamLabel(l, team)),
                              style: TextStyle(
                                fontFamily: KamFonts.title,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                letterSpacing: 1.5,
                                color: teamTint(team),
                              ),
                            ),
                          ),
                          TeamTraits(team: team),
                        ],
                      ),
                    ),
                  TraitRow(
                    icon: Icons.sync,
                    color: KamColors.gold,
                    label: l.elementTitle,
                    body:
                        '${elementCycleText(l)}\n\n'
                        '${l.elementFeedCycle((Rules.elementFeedBonus * 100).round())}',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
