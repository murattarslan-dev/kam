import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'hero_catalog.dart';

/// Bir pasif etki satırı: solda bronz halkalı simge (ya da kilim/amblem
/// görseli), küçük etiket + ad, açıklama. Koyu zeminde Töz çerçevesi
/// (bronz perçinli deri), parşömende mürekkep yazı ve ince ayraç.
class TraitRow extends StatelessWidget {
  const TraitRow({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.body,
    this.name,
    this.image,
    this.note,
    this.parchment = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String? name;
  final String body;

  /// Simge yerine görsel (kilim element ikonu, takım amblemi).
  final String? image;

  /// Açıklamanın altındaki küçük vurgu (bedel, bekleme, kilit).
  final String? note;

  /// Parşömen üstünde (takım kuralları penceresi).
  final bool parchment;

  @override
  Widget build(BuildContext context) {
    final ink = parchment ? KamColors.ink : KamColors.bone;
    final dim = parchment ? KamColors.inkDim : KamColors.boneDim;
    final nameColor = parchment
        ? Color.lerp(color, KamColors.ink, 0.45)!
        : color;
    final leading = SizedBox.square(
      dimension: 30,
      child: image != null
          ? Image.asset(image!, cacheWidth: 96)
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: parchment
                    ? const Color(0x22000000)
                    : KamColors.leatherDeep,
                border: Border.all(color: KamColors.bronze, width: 1.6),
              ),
              child: Icon(icon, size: 17, color: parchment ? nameColor : color),
            ),
    );
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: label,
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontSize: 11,
                        color: dim,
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
                          color: nameColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: TextStyle(fontSize: 12.5, height: 1.3, color: ink),
              ),
              if (note != null) ...[
                const SizedBox(height: 3),
                Text(
                  note!,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    color: parchment ? KamColors.kilimRed : KamColors.gold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (parchment) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0x445E4630), width: 1),
          ),
        ),
        child: content,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: KamFrame(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        child: content,
      ),
    );
  }
}

const virtueColor = Color(0xFF6FBF8E);
const flawColor = Color(0xFFD9584E);

/// Takımın erdem ve kusur satırları.
class TeamTraits extends StatelessWidget {
  const TeamTraits({super.key, required this.team, this.parchment = false});

  final Team team;
  final bool parchment;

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
          parchment: parchment,
        ),
        TraitRow(
          icon: Icons.arrow_circle_down,
          color: flawColor,
          label: l.teamFlaw,
          name: t.flaw,
          body: t.flawDesc,
          parchment: parchment,
        ),
      ],
    );
  }
}

/// Üç takımın erdem/kusurları ve element döngüleri (Kahramanlar
/// ekranındaki bilgi butonundan).
void showTeamRulesSheet(BuildContext context) {
  final l = L.of(context);
  showParchmentSheet<void>(
    context,
    title: kamUpper(context, l.teamRulesTitle),
    maxHeightFactor: 0.85,
    builder: (context) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final team in const [Team.yer, Team.gok, Team.yeralti])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (UiAssets.instance.has(teamEmblemAsset(team))) ...[
                        Image.asset(
                          teamEmblemAsset(team).path,
                          width: 24,
                          height: 24,
                          cacheWidth: 64,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        kamUpper(context, teamLabel(l, team)),
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 1.5,
                          color: KamColors.kilimRed,
                        ),
                      ),
                    ],
                  ),
                  TeamTraits(team: team, parchment: true),
                ],
              ),
            ),
          TraitRow(
            icon: Icons.sync,
            color: KamColors.gold,
            label: l.elementTitle,
            parchment: true,
            body:
                '${elementCycleText(l)}\n\n'
                '${l.elementFeedCycle((Rules.elementFeedBonus * 100).round())}',
          ),
        ],
      ),
    ),
  );
}
