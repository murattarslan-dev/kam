/// Hikaye savaşlarının ortak Kut hamleleri (Güçlü vuruş, Siper) ve rakibin
/// hazırladığı ağır darbenin ekrandaki yüzü.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/l10n/tx.dart';
import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'arena/arena_fx.dart';
import 'arena/arena_view.dart';
import 'battle_cues.dart';
import 'battle_hud.dart';
import 'texts.dart';

const _alarm = Color(0xFFE0604A);

/// Kuyruktaki ipucu: genel etki balonu ya da öğreticinin sözü.
class BattleTip {
  const BattleTip(this.kind, [this.coach])
    : source = null,
      title = null,
      text = null,
      icon = null;

  /// Etkinin ilk görüş ipucu; [source] yanığı zehirden ayırır.
  const BattleTip.status(this.kind, this.source)
    : coach = null,
      title = null,
      text = null,
      icon = null;

  /// Bir kuralın ilk görüş ipucu.
  const BattleTip.rule(this.title, this.text, this.icon)
    : kind = null,
      source = null,
      coach = null;

  final StatusKind? kind;
  final String? source;
  final String? coach;
  final String? title;
  final String? text;
  final IconData? icon;
}

String get _powerText => tx(
  '${Rules.powerStrikeCost} Kut harcar, o saldırı '
      '${cuePct(Rules.powerStrikeBonus)} fazla vurur.',
  'Spends ${Rules.powerStrikeCost} Kut and that attack hits '
      '${cuePct(Rules.powerStrikeBonus)} harder.',
);

String get _guardText => tx(
  '${Rules.guardCost} Kut harcar; kahraman bu tur saldırmaz, rakibin '
      'sırasında ${cuePct(Rules.guardReduction)} az hasar alır.',
  'Spends ${Rules.guardCost} Kut; the hero does not attack this turn '
      'and takes ${cuePct(Rules.guardReduction)} less damage on the rival\'s turn.',
);

String get _heavyText => tx(
  'Rakip her ${Rules.heavyEvery} turda bir ağır darbe hazırlar ve kime '
      'vuracağını önceden belli eder; darbe olağan saldırının '
      '${_times(Rules.heavyMultiplier)} katı vurur. Hazırlayana bu tur yeterince '
      'hasar verirsen darbe bozulur. Yetişmiyorsa hedefi sipere al ya da '
      'yedekle takas et.',
  'Every ${Rules.heavyEvery} rounds the rival readies a heavy blow and shows '
      'whom it will hit, for ${_times(Rules.heavyMultiplier)} times a normal '
      'attack. Deal enough damage to that enemy this turn and the blow breaks. '
      'If you cannot, guard the target or swap it with a reserve.',
);

String _times(double v) => appIsTurkish ? '$v'.replaceAll('.', ',') : '$v';

/// Kut hamleleri ilk kez kullanılabildiğinde.
List<BattleTip> tacticTips() => [
  BattleTip.rule(tx('Güçlü vuruş', 'Power strike'), _powerText, Icons.bolt),
  BattleTip.rule(tx('Siper', 'Guard'), _guardText, Icons.shield),
];

/// Rakip ilk kez ağır darbe hazırladığında.
BattleTip heavyTip() => BattleTip.rule(
  tx('Ağır darbe geliyor', 'A heavy blow is coming'),
  tx(
    'Rakip bir kahramanına çok sert vurmaya hazırlanıyor. Hazırlayana bu tur '
        'yeterince hasar ver, darbe bozulsun. Yetişmiyorsa hedefi sipere al '
        'ya da yedekle takas et.',
    'The rival is about to hit one of your heroes very hard. Deal enough '
        'damage to it this turn and the blow breaks. If you cannot, guard '
        'the target or swap it with a reserve.',
  ),
  Icons.warning_amber_rounded,
);

/// Eylem panelindeki iki Kut hamlesi.
class TacticRow extends StatelessWidget {
  const TacticRow({
    super.key,
    required this.battle,
    required this.unit,
    required this.enabled,
    required this.power,
    required this.onPower,
    required this.onGuard,
  });

  final Battle battle;

  /// Oyuncunun seçili kahramanı.
  final Unit? unit;
  final bool enabled;

  /// Güçlü vuruş açık.
  final bool power;
  final VoidCallback onPower;
  final VoidCallback onGuard;

  @override
  Widget build(BuildContext context) {
    final u = unit;
    final can = enabled && u != null && battle.canAttackVisible(u.id);
    final kut = battle.state.sideOf(battle.state.current).kut;
    // Hedefteki kahramana siper önerilir.
    final aimed =
        can &&
        !(battle.state.heavy?.broken ?? true) &&
        battle.heavyPreview?.target?.id == u.id;
    return Row(
      children: [
        Expanded(
          child: HudButton(
            onPressed: can && kut >= Rules.powerStrikeCost ? onPower : null,
            title: power
                ? tx('Güçlü vuruş açık', 'Power strike on')
                : tx('Güçlü vuruş', 'Power strike'),
            subtitle:
                '${Rules.powerStrikeCost} Kut · +${cuePct(Rules.powerStrikeBonus)}',
            glow: power,
            frames: HudFrames.toz,
            height: 56,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: HudButton(
            onPressed: can && kut >= Rules.guardCost ? onGuard : null,
            title: tx('Siper', 'Guard'),
            subtitle:
                '${Rules.guardCost} Kut · −${cuePct(Rules.guardReduction)} '
                '${tx('hasar', 'damage')}',
            glow: aimed,
            frames: HudFrames.toz,
            height: 56,
          ),
        ),
      ],
    );
  }
}

/// Arenanın üstünde duran ağır darbe uyarısı: kim, kime, ne kadar vuracak ve
/// bozmaya ne kadar hasar kaldı. Dokununca kural açıklanır.
class HeavyBar extends StatelessWidget {
  const HeavyBar(this.battle, {super.key});

  final Battle battle;

  static const height = 52.0;

  @override
  Widget build(BuildContext context) {
    final h = battle.state.heavy;
    final p = battle.heavyPreview;
    if (h == null || p == null) return const SizedBox.shrink();
    final done = h.broken ? h.need : h.dealt(p.striker);
    final edge = h.broken ? Hud.gold : _alarm;
    final who = heroDisplayName(p.striker.def.id);
    final target = p.target;
    final title = h.broken
        ? tx('Ağır darbe bozuldu', 'Heavy blow broken')
        : target == null
        ? tx('$who ağır darbe hazırlıyor', '$who readies a heavy blow')
        : tx(
            'Ağır darbe: ${heroDisplayName(target.def.id)} hedefte, '
                '−${kamNum(p.damage)} can',
            'Heavy blow at ${heroDisplayName(target.def.id)}, '
                '−${kamNum(p.damage)} health',
          );
    Widget face(Unit u, Color c) => Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Hud.leather,
        border: Border.all(color: c, width: 1.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: HeroFace(u),
    );
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: () => _explain(context),
        child: Container(
          height: height,
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Hud.leatherDeep.withValues(alpha: 0.93),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: edge, width: 1.6),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black87)],
          ),
          child: Row(
            children: [
              face(p.striker, _alarm),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: h.broken ? Hud.gold : const Color(0xFFFFA08A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _progress(done / h.need, edge),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        h.broken
                            ? tx(
                                '$who bu tur saldıramaz',
                                '$who cannot attack this round',
                              )
                            : tx(
                                'Bozmak için $who\'a hasar: '
                                    '${kamNum(done)} / ${kamNum(h.need)}',
                                'Damage $who to break it: '
                                    '${kamNum(done)} / ${kamNum(h.need)}',
                              ),
                        maxLines: 1,
                        style: const TextStyle(fontSize: 11, color: Hud.bone),
                      ),
                    ),
                  ],
                ),
              ),
              if (target != null && !h.broken) ...[
                const SizedBox(width: 8),
                face(target, Hud.gold),
              ],
              const SizedBox(width: 4),
              const Icon(Icons.info_outline, size: 15, color: Hud.boneDim),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _progress(double v, Color color) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: SizedBox(
      height: 5,
      child: LinearProgressIndicator(
        value: v.clamp(0, 1).toDouble(),
        backgroundColor: Colors.black54,
        color: color,
      ),
    ),
  );

  static void _explain(BuildContext context) => showParchmentSheet<void>(
    context,
    builder: (_) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tx('Ağır darbe', 'Heavy blow'),
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: KamColors.kilimRed,
          ),
        ),
        const SizedBox(height: 6),
        for (final t in [
          _heavyText,
          '${tx('Siper', 'Guard')}: $_guardText',
          '${tx('Güçlü vuruş', 'Power strike')}: $_powerText',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              t,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                color: KamColors.ink,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Ağır darbenin hedefindeki kahramanın üstünde yanıp sönen işaret.
class HeavyMark extends StatelessWidget {
  const HeavyMark({
    super.key,
    required this.fx,
    required this.clock,
    required this.unitId,
  });

  final ArenaFx fx;
  final ValueNotifier<double> clock;
  final String unitId;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => ValueListenableBuilder<double>(
          valueListenable: clock,
          builder: (context, t, child) {
            final r = arenaUnitBounds(fx, box.biggest, unitId);
            if (r == null) return const SizedBox.shrink();
            final pulse = 1 - ((t % 1.2) / 0.6 - 1).abs();
            return Stack(
              children: [
                Positioned(
                  left: r.center.dx - 40,
                  top: r.top - 22,
                  width: 80,
                  child: Opacity(opacity: 0.6 + 0.4 * pulse, child: child),
                ),
              ],
            );
          },
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF8E2415),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFFB49A)),
              ),
              child: Text(
                tx('HEDEF', 'TARGET'),
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
