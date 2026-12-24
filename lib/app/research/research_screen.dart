import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';

import '../audio/sfx.dart';
import '../heroes/hero_catalog.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'research_texts.dart';

/// Hayat Ağacı (Murat 20 Ara): hikaye bitince haritanın ortasında belirir.
/// Kökler saldırıyı, filizler savunma ve iyileşmeyi, gövde dalları genel
/// iyileştirmeleri artırır. Kurallar kam_core research.dart'ta, araştırmayı
/// sunucu yapar (game: research).
class ResearchScreen extends StatefulWidget {
  const ResearchScreen({super.key});

  @override
  State<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends State<ResearchScreen> {
  ResearchPart _part = ResearchPart.kok;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, tx('Hayat Ağacı', 'Tree of Life'))),
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: KamBackButton(),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          KamBackdrop(
            asset: UiAssets.instance.has(UiAsset.researchBackground)
                ? UiAsset.researchBackground
                : UiAsset.profileBackground,
            glow: const Alignment(0, 0.2),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x660A0705), Color(0xCC0A0705)],
                stops: [0.1, 0.6],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListenableBuilder(
                  listenable: GameServer.instance,
                  builder: (context, _) => _body(context, l),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, L l) {
    final d = GameServer.instance.data;
    final fx = d.researchFx;
    final nodes = [
      for (final n in researchNodes)
        if (n.part == _part) n,
    ];
    return Column(
      children: [
        const SizedBox(height: 6),
        SizedBox(
          height: 120,
          child: _TreeHeader(
            part: _part,
            done: {
              for (final p in ResearchPart.values)
                p: researchNodes
                    .where((n) => n.part == p && d.research.contains(n.id))
                    .length,
            },
            onPart: (p) => setState(() => _part = p),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: KamTabs<ResearchPart>(
            // Üstten alta ağacın sırası: filizler, gövde, kökler.
            tabs: [
              for (final p in ResearchPart.values.reversed)
                (p, researchPartLabel(p), null, null),
            ],
            selected: _part,
            onChanged: (p) => setState(() => _part = p),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
          child: Text(
            researchPartHint(_part),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
              color: KamColors.boneDim,
            ),
          ),
        ),
        Text(
          tx(
            '${fx.done.length}/${researchNodes.length} araştırma',
            '${fx.done.length}/${researchNodes.length} researched',
          ),
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontSize: 12,
            color: KamColors.gold,
          ),
        ),
        const OrhunStrip(size: 12, opacity: 0.45),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 520
                  ? 3
                  : c.maxWidth >= 360
                  ? 2
                  : 1;
              final w = (c.maxWidth - 24 - (cols - 1) * 8) / cols;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final n in nodes)
                      SizedBox(
                        width: w,
                        child: _NodeTile(
                          node: n,
                          onTap: () => _openNode(context, n),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _openNode(BuildContext context, ResearchNode n) {
    Sfx.instance.play(SfxSound.tiklama);
    final l = L.of(context);
    unawaited(
      showParchmentSheet<void>(
        context,
        title: researchName(l, n),
        builder: (ctx) => _NodeSheet(node: n),
      ),
    );
  }
}

/// Düğümün durumu: alındı, alınabilir, bedel yetmiyor, kilitli.
enum _NodeState { done, ready, poor, locked }

_NodeState _stateOf(PlayerData d, ResearchNode n) =>
    switch (d.researchBlock(n)) {
      null => _NodeState.ready,
      ResearchBlock.done => _NodeState.done,
      ResearchBlock.akce || ResearchBlock.ore => _NodeState.poor,
      _ => _NodeState.locked,
    };

class _NodeTile extends StatelessWidget {
  const _NodeTile({required this.node, required this.onTap});

  final ResearchNode node;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = GameServer.instance.data;
    final st = _stateOf(d, node);
    final dim = st == _NodeState.locked;
    return KamFrame(
      selected: st == _NodeState.done,
      semanticLabel: researchName(l, node),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      onTap: onTap,
      child: Opacity(
        opacity: dim ? 0.55 : 1,
        child: Row(
          children: [
            NodeGlyph(node: node, size: 40, lit: st == _NodeState.done),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    researchName(l, node),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: KamColors.gold,
                    ),
                  ),
                  Text(
                    researchShort(l, node),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: KamColors.bone),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    switch (st) {
                      _NodeState.done => tx('Alındı', 'Researched'),
                      _NodeState.ready => tx('Araştırılabilir', 'Available'),
                      _NodeState.poor => tx('Bedel yetmiyor', 'Not enough'),
                      _NodeState.locked => tx('Kilitli', 'Locked'),
                    },
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 10.5,
                      color: switch (st) {
                        _NodeState.done => KamColors.gold,
                        _NodeState.ready => KamColors.ember,
                        _ => KamColors.boneDim,
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NodeSheet extends StatefulWidget {
  const _NodeSheet({required this.node});

  final ResearchNode node;

  @override
  State<_NodeSheet> createState() => _NodeSheetState();
}

class _NodeSheetState extends State<_NodeSheet> {
  bool _busy = false;

  Future<void> _research() async {
    final l = L.of(context);
    final nav = Navigator.of(context);
    // Pencere kapanınca da yaşayan bağlam (ekranın kendisi).
    final messenger = nav.context;
    setState(() => _busy = true);
    final r = await GameServer.instance.call('research', {
      'node': widget.node.id,
    });
    if (!mounted || !messenger.mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      Sfx.instance.play(SfxSound.tiklama);
      nav.pop();
      showParchmentNote(
        messenger,
        tx(
          '${researchName(l, widget.node)} araştırıldı.',
          '${researchName(l, widget.node)} researched.',
        ),
      );
    } else {
      showParchmentNote(
        messenger,
        tx('Araştırma yapılamadı.', 'Research failed.'),
        warn: true,
      );
    }
  }

  String? _blockText(L l, PlayerData d, ResearchBlock? b) {
    final n = widget.node;
    return switch (b) {
      null => null,
      ResearchBlock.done => tx('Bu araştırma alındı.', 'Already researched.'),
      ResearchBlock.storyLocked => tx(
        'Hayat Ağacı hikaye bitince açılır.',
        'The Tree of Life opens when the story ends.',
      ),
      ResearchBlock.needsPrev => tx(
        'Önce: ${researchName(l, researchById[n.after]!)}',
        'First: ${researchName(l, researchById[n.after]!)}',
      ),
      ResearchBlock.needsCount => tx(
        '${researchPartLabel(n.part)} arasından ${n.needCount} araştırma '
            'gerekir (${d.researchFx.countIn(n.part)}/${n.needCount}).',
        'Needs ${n.needCount} research in ${researchPartLabel(n.part)} '
            '(${d.researchFx.countIn(n.part)}/${n.needCount}).',
      ),
      ResearchBlock.akce ||
      ResearchBlock.ore => tx('Bedel yetmiyor.', 'Not enough resources.'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final n = widget.node;
    return ListenableBuilder(
      listenable: GameServer.instance,
      builder: (context, _) {
        final d = GameServer.instance.data;
        final block = d.researchBlock(n);
        final (akce, ore) = d.researchFx.costOf(n);
        final done = block == ResearchBlock.done;
        final note = _blockText(l, d, block);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: NodeGlyph(node: n, size: 64, lit: done),
              ),
              const SizedBox(height: 8),
              Text(
                researchPartLabel(n.part),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontSize: 12,
                  color: KamColors.inkDim,
                ),
              ),
              const SizedBox(height: 6),
              for (final e in researchEffects(l, n))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    e,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: KamColors.ink),
                  ),
                ),
              if (!done) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _Cost(
                      icon: const SlotIcon(
                        UiAsset.iconAkce,
                        Icons.toll,
                        size: 18,
                      ),
                      need: akce,
                      have: d.akce,
                    ),
                    for (final e in ore.entries)
                      _Cost(
                        icon: _OreIcon(e.key),
                        need: e.value,
                        have: d.oreOf(e.key),
                      ),
                  ],
                ),
              ],
              if (note != null && !done) ...[
                const SizedBox(height: 8),
                Text(
                  note,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: KamColors.kilimRed,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (!done)
                Center(
                  child: KamButton(
                    label: kamUpper(context, tx('Araştır', 'Research')),
                    busy: _busy,
                    onPressed: block == null && !_busy ? _research : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Cost extends StatelessWidget {
  const _Cost({required this.icon, required this.need, required this.have});

  final Widget icon;
  final int need;
  final int have;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: 18, child: icon),
      const SizedBox(width: 3),
      Text(
        kamNum(need),
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: have >= need ? KamColors.ink : KamColors.kilimRed,
        ),
      ),
    ],
  );
}

class _OreIcon extends StatelessWidget {
  const _OreIcon(this.element);

  final HeroElement element;

  @override
  Widget build(BuildContext context) {
    final p = 'assets/ui/icon_ore_${element.name}.webp';
    return UiAssets.instance.hasPath(p)
        ? Image.asset(p)
        : CustomPaint(painter: _DiamondPainter(elementTint(element)));
  }
}

/// Düğüm simgesi: Töz yuvası içinde element simgesi, takım amblemi ya da
/// gövde düğümünün görseli; görsel yoksa kilim baklavası.
class NodeGlyph extends StatelessWidget {
  const NodeGlyph({
    super.key,
    required this.node,
    this.size = 40,
    this.lit = false,
  });

  final ResearchNode node;
  final double size;
  final bool lit;

  UiAsset? get _asset => switch (node.id) {
    final id when id.startsWith('govde_can') => UiAsset.iconRegen,
    final id when id.startsWith('govde_pazar') => UiAsset.iconTrade,
    final id when id.startsWith('govde_bilgi') => UiAsset.iconLore,
    'govde_akce' => UiAsset.iconAkce,
    'govde_yadigar' => UiAsset.tozSocket,
    'kok_ana' => UiAsset.iconCrit,
    'filiz_tepe' => UiAsset.iconHealUp,
    _ => null,
  };

  /// Kendi bronz madalyonu olan simgeler yuvasız, tam boy çizilir.
  static const _medallions = {
    UiAsset.iconRegen,
    UiAsset.iconLore,
    UiAsset.iconCrit,
    UiAsset.iconHealUp,
  };

  @override
  Widget build(BuildContext context) {
    final own = _asset;
    if (own != null &&
        _medallions.contains(own) &&
        UiAssets.instance.has(own)) {
      return SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: lit
                ? [
                    BoxShadow(
                      color: KamColors.gold.withValues(alpha: 0.55),
                      blurRadius: size * 0.3,
                    ),
                  ]
                : null,
          ),
          child: Image.asset(own.path, fit: BoxFit.contain),
        ),
      );
    }
    String? inner;
    if (node.element case final e?) {
      inner = elementIconPath(e);
    } else if (node.team case final t?) {
      final a = teamEmblemAsset(t);
      inner = UiAssets.instance.has(a) ? a.path : null;
    } else if (node.id == 'govde_cevher') {
      const p = 'assets/ui/icon_ore_od.webp';
      inner = UiAssets.instance.hasPath(p) ? p : null;
    } else if (_asset case final a? when UiAssets.instance.has(a)) {
      inner = a.path;
    }
    final tint = switch (node.part) {
      ResearchPart.kok => KamColors.kilimRed,
      ResearchPart.govde => KamColors.ochre,
      ResearchPart.filiz => KamColors.jade,
    };
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: lit
              ? [
                  BoxShadow(
                    color: KamColors.gold.withValues(alpha: 0.55),
                    blurRadius: size * 0.3,
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: UiAssets.instance.has(UiAsset.tozSocket)
                  ? Image.asset(UiAsset.tozSocket.path, fit: BoxFit.contain)
                  : CustomPaint(painter: _RingPainter(tint)),
            ),
            SizedBox.square(
              dimension: size * 0.52,
              child: inner != null
                  ? Image.asset(inner, fit: BoxFit.contain)
                  : CustomPaint(painter: _DiamondPainter(tint)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = KamColors.leatherDeep);
    canvas.drawCircle(
      c,
      r - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = KamColors.bronze,
    );
    canvas.drawCircle(
      c,
      r - 5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}

/// Kilim baklavası (görsel yokken).
class _DiamondPainter extends CustomPainter {
  _DiamondPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final outer = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w, h / 2)
      ..lineTo(w / 2, h)
      ..lineTo(0, h / 2)
      ..close();
    canvas.drawPath(outer, Paint()..color = color);
    final inner = Path()
      ..moveTo(w / 2, h * 0.28)
      ..lineTo(w * 0.72, h / 2)
      ..lineTo(w / 2, h * 0.72)
      ..lineTo(w * 0.28, h / 2)
      ..close();
    canvas.drawPath(inner, Paint()..color = KamColors.gold);
  }

  @override
  bool shouldRepaint(_DiamondPainter old) => old.color != color;
}

/// Başlıktaki ağaç: üstte filizler, ortada gövde, altta kökler. Bir
/// bölgeye dokunmak o sekmeye geçirir; seçili bölge parlar.
class _TreeHeader extends StatelessWidget {
  const _TreeHeader({
    required this.part,
    required this.done,
    required this.onPart,
  });

  final ResearchPart part;
  final Map<ResearchPart, int> done;
  final ValueChanged<ResearchPart> onPart;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (t) {
            final y = t.localPosition.dy / h;
            onPart(
              y < 0.36
                  ? ResearchPart.filiz
                  : y < 0.62
                  ? ResearchPart.govde
                  : ResearchPart.kok,
            );
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (UiAssets.instance.has(UiAsset.lifeTree))
                Image.asset(UiAsset.lifeTree.path, fit: BoxFit.contain)
              else
                CustomPaint(painter: LifeTreePainter(highlight: part)),
              for (final p in ResearchPart.values)
                Align(
                  alignment: Alignment(0.78, switch (p) {
                    ResearchPart.filiz => -0.75,
                    ResearchPart.govde => -0.05,
                    ResearchPart.kok => 0.75,
                  }),
                  child: Text(
                    '${researchPartLabel(p)} ${done[p] ?? 0}/10',
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 11,
                      color: p == part ? KamColors.gold : KamColors.boneDim,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Kodla çizilen Hayat Ağacı (görsel gelene kadar): altın dallar, kızıl
/// kökler, yeşil filizler. [highlight] seçili bölgeyi parlatır.
class LifeTreePainter extends CustomPainter {
  LifeTreePainter({this.highlight});

  final ResearchPart? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2;
    final s = math.min(w, h * 1.4);
    Paint stroke(Color c, double width, ResearchPart p) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = highlight == null || highlight == p
          ? c
          : c.withValues(alpha: 0.35);

    final groundY = h * 0.62;
    // Gövde
    final trunk = stroke(KamColors.ochre, s * 0.045, ResearchPart.govde);
    canvas.drawLine(Offset(cx, groundY), Offset(cx, h * 0.30), trunk);
    for (final (dx, y) in [(-1.0, 0.50), (1.0, 0.44), (-1.0, 0.38)]) {
      canvas.drawLine(
        Offset(cx, h * y),
        Offset(cx + dx * s * 0.12, h * (y - 0.07)),
        stroke(KamColors.ochre, s * 0.018, ResearchPart.govde),
      );
    }
    // Filizler
    final sprout = stroke(KamColors.jade, s * 0.016, ResearchPart.filiz);
    for (var i = -2; i <= 2; i++) {
      final end = Offset(cx + i * s * 0.09, h * (0.06 + (i.abs()) * 0.05));
      final path = Path()
        ..moveTo(cx, h * 0.30)
        ..quadraticBezierTo(cx + i * s * 0.03, h * 0.18, end.dx, end.dy);
      canvas.drawPath(path, sprout);
      canvas.drawCircle(end, s * 0.014, Paint()..color = sprout.color);
    }
    // Toprak çizgisi
    canvas.drawLine(
      Offset(cx - s * 0.3, groundY),
      Offset(cx + s * 0.3, groundY),
      Paint()
        ..strokeWidth = 1
        ..color = KamColors.bronzeDark,
    );
    // Kökler
    final root = stroke(KamColors.kilimRed, s * 0.016, ResearchPart.kok);
    for (var i = -2; i <= 2; i++) {
      final end = Offset(cx + i * s * 0.11, h * (0.96 - i.abs() * 0.05));
      final path = Path()
        ..moveTo(cx, groundY)
        ..quadraticBezierTo(cx + i * s * 0.02, h * 0.80, end.dx, end.dy);
      canvas.drawPath(path, root);
    }
  }

  @override
  bool shouldRepaint(LifeTreePainter old) => old.highlight != highlight;
}
