/// Sandık açılışı (Murat 20 Ara): karanlık perdede sandık sallanır, köz
/// ışığıyla açılır, içindekiler tek tek belirir. Seçmeli parça varsa oyuncu
/// kahramanını seçer. Bütün öğeler tema bileşenleri (bronz panel, Kam
/// düğmeleri, Cinzel).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show TourPrize;
import 'package:kam_engine/kam_engine.dart';

import '../economy/chests.dart';
import '../economy/market.dart';
import '../heroes/hero_catalog.dart';
import '../server/game_server.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../widgets/reward_tile.dart';
import 'market_panel.dart';
import '../analytics/play_log.dart';

/// Bir [kind] sandığı açar ve açılış ekranını gösterir. Sandık yoksa
/// hiçbir şey yapmaz.
Future<void> openChestFlow(BuildContext context, ChestKind kind) async {
  final reward = await Chests.instance.open(kind);
  if (reward == null || !context.mounted) return;
  await showGeneralDialog<void>(
    routeSettings: const Seen('odul_acilisi'),
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xE6080503),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, _, _) => _ChestOpening(reward: reward),
  );
}

/// Postadan alınan ödül ([prize]): sandıkla aynı açılış, seçmeli parçalar
/// burada dağıtılır. Seçim yarım kaldıysa [prize] null ile yeniden açılır.
/// Hediye kodu ve hesap bağlama ödülü de bununla gösterilir; [opened] ödülle
/// açılan kahramanlar.
Future<void> showPrizeFlow(
  BuildContext context, {
  required String title,
  TourPrize? prize,
  Set<String> opened = const {},
}) => showGeneralDialog<void>(
  routeSettings: const Seen('odul_acilisi'),
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xE6080503),
  transitionDuration: const Duration(milliseconds: 250),
  pageBuilder: (_, _, _) => _ChestOpening(
    title: title,
    crystals: prize?.crystals ?? 0,
    reward: ChestReward(
      kind: ChestKind.event,
      akce: prize?.akce ?? 0,
      choiceShards: prize?.shards ?? 0,
      ore: const {},
      shards: prize?.heroes ?? const {},
      opened: opened,
    ),
  ),
);

class _ChestOpening extends StatefulWidget {
  const _ChestOpening({required this.reward, this.title, this.crystals = 0});

  final ChestReward reward;

  /// Boşsa sandığın adı.
  final String? title;
  final int crystals;

  @override
  State<_ChestOpening> createState() => _ChestOpeningState();
}

class _ChestOpeningState extends State<_ChestOpening>
    with SingleTickerProviderStateMixin {
  // 0-0,45 sallanma, 0,45-0,6 patlama, sonrası içerik.
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();
  // Yarım kalmış seçimden bekleyen parçalar da bu seçimle verilir.
  late final int _choice = math.max(
    widget.reward.choiceShards,
    GameServer.instance.data.chestChoice,
  );
  late int _choiceLeft = _choice;
  String? _choiceHero;
  final Set<String> _opened = {};

  @override
  void initState() {
    super.initState();
    _opened.addAll(widget.reward.opened);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  List<(TradeItem, int)> get _items {
    final r = widget.reward;
    return [
      if (widget.crystals > 0) (const TradeItem.crystal(), widget.crystals),
      if (r.akce > 0) (const TradeItem.akce(), r.akce),
      for (final e in HeroElement.values)
        if ((r.ore[e] ?? 0) > 0) (TradeItem.ore(e), r.ore[e]!),
      for (final h in heroCatalog)
        if ((r.shards[h.id] ?? 0) > 0) (TradeItem.shard(h.id), r.shards[h.id]!),
      if (_choiceHero != null) (TradeItem.shard(_choiceHero!), _choice),
    ];
  }

  Future<void> _pickChoice() async {
    final l = L.of(context);
    final picked = await showParchmentSheet<String>(
      context,
      title: l.chestPickHero,
      builder: (ctx) => SingleChildScrollView(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final h in heroCatalog)
              SizedBox(
                width: 78,
                child: KamFrame(
                  onTap: () => Navigator.of(ctx).pop(h.id),
                  semanticLabel: h.name(l),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TradeItemIcon(TradeItem.shard(h.id), size: 40),
                      const SizedBox(height: 2),
                      Text(
                        kamNum(TradeItem.shard(h.id).owned),
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: KamColors.bone,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          h.name(l),
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontSize: 10,
                            color: KamColors.boneDim,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final opened = await Chests.instance.grantChoice(picked);
    setState(() {
      _choiceHero = picked;
      _choiceLeft = 0;
      _opened.addAll(opened);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        kamUpper(
                          context,
                          widget.title ?? chestName(l, widget.reward.kind),
                        ),
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 22,
                          color: KamColors.gold,
                          shadows: [Shadow(color: Colors.black, blurRadius: 8)],
                        ),
                      ),
                      const SizedBox(height: 8),
                      _chest(t),
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: ((t - 0.55) / 0.2).clamp(0.0, 1.0),
                        child: _rewards(context, t),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Sandık: önce gittikçe sertleşen sallanma, sonra köz ışığı ve büyüme.
  Widget _chest(double t) {
    final shakeT = (t / 0.45).clamp(0.0, 1.0);
    final angle = t < 0.45
        ? math.sin(shakeT * math.pi * 10) * 0.05 * shakeT
        : 0.0;
    final burst = ((t - 0.45) / 0.15).clamp(0.0, 1.0);
    final scale = 1 + 0.12 * Curves.easeOutBack.transform(burst);
    final glow = t < 0.45 ? 0.0 : (1 - ((t - 0.6) / 0.4).clamp(0.0, 1.0));
    return SizedBox(
      width: 200,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (glow > 0)
            Container(
              width: 200,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    KamColors.ember.withValues(alpha: 0.75 * glow),
                    KamColors.ember.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: scale,
              child: SlotIcon(
                chestAsset(widget.reward.kind),
                Icons.inventory_2,
                size: 150,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rewards(BuildContext context, double t) {
    final l = L.of(context);
    final items = _items;
    final note = heroUnlockNote(
      l,
      opened: _opened,
      gained: [...widget.reward.shards.keys, ?_choiceHero],
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, (item, n)) in items.indexed)
              // İçerik sırayla belirir.
              Opacity(
                opacity: ((t - 0.6 - i * 0.03) / 0.1).clamp(0.0, 1.0),
                child: RewardTile(item: item, amount: n),
              ),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 10),
          Text(
            note,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: KamColors.gold,
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (_choiceLeft > 0)
          KamButton(
            label: l.chestPickChoice(_choiceLeft),
            icon: Icons.touch_app,
            asset: UiAsset.iconShard,
            onPressed: _pickChoice,
          )
        else
          KamButton(
            label: l.chestDone,
            onPressed: () => Navigator.of(context).pop(),
          ),
      ],
    );
    return UiAssets.instance.has(UiAsset.battlePanel)
        ? NineSlice(
            UiAsset.battlePanel,
            scale: 8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
              child: content,
            ),
          )
        : Padding(padding: const EdgeInsets.all(12), child: content);
  }
}
