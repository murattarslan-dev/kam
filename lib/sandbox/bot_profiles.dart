/// Hazırlık maçı rakibinin kişiliği: hazır kişiliklerin adları ve
/// açıklamaları, son seçimin saklanması ve rakip kurma ekranı.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/audio/sfx.dart';
import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/kam_widgets.dart';

String presetName(BotPreset p) => switch (p) {
  BotPreset.bilge => 'Bilge',
  BotPreset.akinci => 'Akıncı',
  BotPreset.avci => 'Avcı',
  BotPreset.temkinli => 'Temkinli',
};

String presetBlurb(BotPreset p) => switch (p) {
  BotPreset.bilge => 'Dengeli: hiçbir yöne yaslanmaz.',
  BotPreset.akinci =>
    'Önce saldırır, Kut\'u hemen evrime ve Töz\'e döker, yaralısını geri çekmez.',
  BotPreset.avci => 'Zayıfı avlar, hedefi ham hasara göre seçer.',
  BotPreset.temkinli =>
    'Önce iyileşir ve korunur, yaralıyı dinlendirir, en güçlüyü indirir.',
};

IconData presetIcon(BotPreset? p) => switch (p) {
  BotPreset.bilge => Icons.balance,
  BotPreset.akinci => Icons.bolt,
  BotPreset.avci => Icons.gps_fixed,
  BotPreset.temkinli => Icons.shield,
  null => Icons.tune,
};

String difficultyName(BotDifficulty d) => switch (d) {
  BotDifficulty.acemi => 'Acemi',
  BotDifficulty.orta => 'Orta',
  BotDifficulty.usta => 'Usta',
};

String difficultyBlurb(BotDifficulty d) => switch (d) {
  BotDifficulty.acemi =>
    'Hedef şaşırır, ara ara saldırmayı, Töz\'ü ya da evrimi unutur.',
  BotDifficulty.orta => 'Tarzını bilir ama arada hata yapar.',
  BotDifficulty.usta =>
    'Hata yapmaz: karşıt elemente vurmaz, Töz\'ü boşa harcamaz.',
};

/// Seçili rakip kişiliği: hazır biri ya da oyuncunun ayarladığı özel.
class BotChoice {
  const BotChoice(
    this.personality, {
    this.preset,
    this.difficulty = BotDifficulty.usta,
  });

  final BotPersonality personality;

  /// Null ise özel ayar.
  final BotPreset? preset;

  /// Aynı tarzı ne kadar iyi uyguladığı.
  final BotDifficulty difficulty;

  String get name => preset == null ? 'Özel' : presetName(preset!);

  BotChoice withDifficulty(BotDifficulty d) =>
      BotChoice(personality, preset: preset, difficulty: d);

  /// Varsayılan rakip: Usta Bilge.
  static const fallback = BotChoice(BotPersonality(), preset: BotPreset.bilge);

  static const _key = 'practice.bot.v3';

  static Future<BotChoice> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return fallback;
      final j = jsonDecode(raw) as Map<String, Object?>;
      final difficulty =
          BotDifficulty.values
              .where((d) => d.name == j['difficulty'])
              .firstOrNull ??
          BotDifficulty.usta;
      final preset = BotPreset.values
          .where((p) => p.name == j['preset'])
          .firstOrNull;
      if (preset != null) {
        return BotChoice(
          preset.personality,
          preset: preset,
          difficulty: difficulty,
        );
      }
      return BotChoice(
        BotPersonality.fromJson(j['custom']! as Map<String, Object?>),
        difficulty: difficulty,
      );
    } catch (_) {
      // Kaldırılan hazır kişilikler (Evrimci, Tözcü...) de buraya düşer.
      return fallback;
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'preset': preset?.name,
        'difficulty': difficulty.name,
        if (preset == null) 'custom': personality.toJson(),
      }),
    );
  }
}

/// Rakip kurma ekranı: hazır kişilikler, altı eksen, zorluk. Seçimi döndürür.
Future<BotChoice?> showBotPicker(BuildContext context, BotChoice current) =>
    Navigator.of(context).push<BotChoice>(
      MaterialPageRoute(builder: (_) => BotSetupScreen(current: current)),
    );

/// Bir eksen: sol uç ↔ sağ uç, ne işe yaradığı ve değeri.
class _Axis {
  const _Axis(this.left, this.right, this.hint, this.get, this.set);

  final String left;
  final String right;
  final String hint;
  final double Function(BotPersonality) get;
  final BotPersonality Function(BotPersonality, double) set;
}

final _kutAxes = [
  _Axis(
    'Evrimci',
    'Biriktiren',
    'Kut\'u hemen evrime mi harcar, Töz ve mucize için mi saklar?',
    (p) => p.evolveVsSave,
    (p, v) => p.copyWith(evolveVsSave: v),
  ),
  _Axis(
    'Tözcü',
    'Mucizeci',
    'Biriktirdiğini Töz\'e mi, büyük mucizeye mi döker?',
    (p) => p.tozVsMiracle,
    (p, v) => p.copyWith(tozVsMiracle: v),
  ),
];

final _targetAxes = [
  _Axis(
    'Zayıfı avlar',
    'Güçlüyü indirir',
    'Kimi hedef alır?',
    (p) => p.prey,
    (p, v) => p.copyWith(prey: v),
  ),
  _Axis(
    'Elemente bakar',
    'Statlara bakar',
    'Hedefi neye göre seçer?',
    (p) => p.basis,
    (p, v) => p.copyWith(basis: v),
  ),
];

final _stanceAxes = [
  _Axis(
    'Önce iyileşir',
    'Önce saldırır',
    'Şifa ve kalkan mı, hasar mı önde?',
    (p) => p.healVsAttack,
    (p, v) => p.copyWith(healVsAttack: v),
  ),
  _Axis(
    'Direnir',
    'Dinlendirir',
    'Yaralıyı sahada mı tutar, kenara mı çeker?',
    (p) => p.endureVsRest,
    (p, v) => p.copyWith(endureVsRest: v),
  ),
];

class BotSetupScreen extends StatefulWidget {
  const BotSetupScreen({super.key, required this.current});

  final BotChoice current;

  @override
  State<BotSetupScreen> createState() => _BotSetupScreenState();
}

class _BotSetupScreenState extends State<BotSetupScreen> {
  late BotChoice _c = widget.current;

  void _setPersonality(BotPersonality p) {
    // Hazır kişiliğe denk geliyorsa onun adıyla, değilse özel.
    final preset = BotPreset.values
        .where((x) => x.personality == p)
        .firstOrNull;
    setState(
      () => _c = BotChoice(p, preset: preset, difficulty: _c.difficulty),
    );
  }

  void _pickPreset(BotPreset p) {
    Sfx.instance.play(SfxSound.tiklama);
    setState(
      () => _c = BotChoice(p.personality, preset: p, difficulty: _c.difficulty),
    );
  }

  void _pickDifficulty(BotDifficulty d) {
    Sfx.instance.play(SfxSound.tiklama);
    setState(() => _c = _c.withDifficulty(d));
  }

  @override
  Widget build(BuildContext context) {
    final p = _c.personality;
    Widget axes(List<_Axis> list) => Column(
      children: [
        for (final a in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _AxisSlider(
              axis: a,
              value: a.get(p),
              onChanged: (v) => _setPersonality(a.set(p, v)),
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: KamColors.leatherDeep,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, 'Rakibini kur')),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: 'Geri',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.profileBackground,
            glow: Alignment(0, 0.9),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x330A0705), Color(0xCC0A0705)],
                stops: [0.1, 0.5],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      const maxWidth = 560.0;
                      final side = box.maxWidth > maxWidth + 32
                          ? (box.maxWidth - maxWidth) / 2
                          : 14.0;
                      return ListView(
                        padding: EdgeInsets.fromLTRB(side, 8, side, 16),
                        children: [
                          _Summary(choice: _c),
                          const SizedBox(height: 18),
                          const SectionTitle('Hazır kişilikler'),
                          _PresetGrid(selected: _c.preset, onPick: _pickPreset),
                          const SizedBox(height: 6),
                          const _Note(
                            'Çubukları oynatınca rakip "Özel" olur. Her çubuğun '
                            'ortası dengelidir; çift dokunuş ortaya alır.',
                          ),
                          const SizedBox(height: 18),
                          const SectionTitle('Kut nereye gider'),
                          axes(_kutAxes),
                          const SectionTitle('Hedef seçimi'),
                          axes(_targetAxes),
                          const SectionTitle('Savaş tavrı'),
                          axes(_stanceAxes),
                          const SectionTitle('Zorluk'),
                          _DifficultyPicker(
                            value: _c.difficulty,
                            onPick: _pickDifficulty,
                          ),
                          const SizedBox(height: 8),
                          _Note(difficultyBlurb(_c.difficulty)),
                        ],
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: const BoxDecoration(
                    color: Color(0xF00E0A07),
                    border: Border(
                      top: BorderSide(color: KamColors.bronzeDark, width: 1.5),
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: SizedBox(
                        width: double.infinity,
                        child: KamButton(
                          label:
                              'Rakip: ${_c.name} · ${difficultyName(_c.difficulty)}',
                          icon: Icons.check,
                          onPressed: () => Navigator.of(context).pop(_c),
                        ),
                      ),
                    ),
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

/// Üstte seçili rakibin özeti: madalyon, ad, zorluk ve kısa tarif.
class _Summary extends StatelessWidget {
  const _Summary({required this.choice});

  final BotChoice choice;

  @override
  Widget build(BuildContext context) {
    final blurb = choice.preset == null
        ? 'Kendi ayarladığın tarz.'
        : presetBlurb(choice.preset!);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          KamMedallion(
            size: 56,
            lit: true,
            child: Icon(
              presetIcon(choice.preset),
              size: 26,
              color: KamColors.ink,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kamUpper(context, choice.name),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    letterSpacing: 1.5,
                    color: KamColors.gold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${difficultyName(choice.difficulty)} rakip',
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    letterSpacing: 1,
                    color: KamColors.ember,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  blurb,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: KamColors.boneDim,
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

/// Dört hazır kişilik, ikişerli ızgara.
class _PresetGrid extends StatelessWidget {
  const _PresetGrid({required this.selected, required this.onPick});

  final BotPreset? selected;
  final ValueChanged<BotPreset> onPick;

  @override
  Widget build(BuildContext context) {
    Widget tile(BotPreset p) {
      final on = selected == p;
      return KamFrame(
        selected: on,
        onTap: () => onPick(p),
        semanticLabel: presetName(p),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Row(
          children: [
            KamMedallion(
              size: 34,
              lit: on,
              child: Icon(presetIcon(p), size: 17, color: KamColors.ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  kamUpper(context, presetName(p)),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    letterSpacing: 1.2,
                    color: on ? KamColors.gold : KamColors.bone,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final list = BotPreset.values;
    return Column(
      children: [
        for (var i = 0; i < list.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: tile(list[i])),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < list.length
                      ? tile(list[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Üç zorluk, yan yana çerçeveli düğmeler.
class _DifficultyPicker extends StatelessWidget {
  const _DifficultyPicker({required this.value, required this.onPick});

  final BotDifficulty value;
  final ValueChanged<BotDifficulty> onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, d) in BotDifficulty.values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 46,
              child: KamFrame(
                selected: value == d,
                onTap: () => onPick(d),
                semanticLabel: difficultyName(d),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      kamUpper(context, difficultyName(d)),
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        letterSpacing: 1.4,
                        color: value == d ? KamColors.gold : KamColors.boneDim,
                      ),
                    ),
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

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontSize: 12,
      height: 1.35,
      fontStyle: FontStyle.italic,
      color: KamColors.boneDim,
    ),
  );
}

/// İki kutuplu kaydırıcı: ortadan iki uca doğru köz dolgusu, bronz madalyon
/// topuz. Yaslandığı uç altınla yanar; çift dokunuş ortaya (dengeli) alır.
class _AxisSlider extends StatelessWidget {
  const _AxisSlider({
    required this.axis,
    required this.value,
    required this.onChanged,
  });

  final _Axis axis;
  final double value;
  final ValueChanged<double> onChanged;

  static const _knob = 30.0;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(-1.0, 1.0);
    final pct = (v * 100).round();
    TextStyle end(bool on) => TextStyle(
      fontFamily: KamFonts.title,
      fontWeight: FontWeight.w700,
      fontSize: 13,
      letterSpacing: 0.6,
      color: on ? KamColors.gold : KamColors.boneDim,
    );
    String leanOf(double x) {
      final n = (x.clamp(-1.0, 1.0) * 100).round();
      if (n == 0) return 'dengeli';
      return n < 0 ? '${axis.left} %${-n}' : '${axis.right} %$n';
    }

    final lean = leanOf(v);
    double snap(double x) => (x * 10).round() / 10;
    void step(double d) => onChanged(snap((v + d).clamp(-1.0, 1.0)));

    return Semantics(
      slider: true,
      label: '${axis.left} - ${axis.right}',
      value: lean,
      increasedValue: leanOf(v + 0.1),
      decreasedValue: leanOf(v - 0.1),
      onIncrease: () => step(0.1),
      onDecrease: () => step(-0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(axis.left, maxLines: 1, style: end(pct < 0)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(axis.right, maxLines: 1, style: end(pct > 0)),
                ),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, box) {
              final track = box.maxWidth - _knob;
              double at(Offset p) =>
                  snap(((p.dx - _knob / 2) / track * 2 - 1).clamp(-1.0, 1.0));
              final x = track * (v + 1) / 2;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) => onChanged(at(e.localPosition)),
                onDoubleTap: () => onChanged(0),
                onHorizontalDragUpdate: (e) => onChanged(at(e.localPosition)),
                child: SizedBox(
                  height: 40,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: _knob / 2,
                        ),
                        child: CustomPaint(
                          size: Size(track, 12),
                          painter: _BipolarTrackPainter(v),
                        ),
                      ),
                      Positioned(
                        left: x,
                        child: KamMedallion(size: _knob, lit: pct != 0),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  axis.hint,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.25,
                    color: KamColors.boneDim,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                lean,
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: pct == 0 ? KamColors.boneDim : KamColors.ember,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Oluk: koyu deri, bronz kenar, ortada altın çentik; ortadan değere doğru
/// köz dolgusu.
class _BipolarTrackPainter extends CustomPainter {
  _BipolarTrackPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final groove = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.drawRRect(groove, Paint()..color = const Color(0xE6140C07));
    final mid = size.width / 2;
    final end = mid + value * mid;
    if (value != 0) {
      final fill = Rect.fromLTRB(
        value < 0 ? end : mid,
        2,
        value < 0 ? mid : end,
        size.height - 2,
      );
      canvas.save();
      canvas.clipRRect(groove);
      canvas.drawRect(
        fill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF2A46A), KamColors.ember, KamColors.emberDark],
          ).createShader(fill),
      );
      canvas.restore();
    }
    canvas.drawRRect(
      groove,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = KamColors.bronze,
    );
    // Orta çentik (dengeli).
    canvas.drawLine(
      Offset(mid, -3),
      Offset(mid, size.height + 3),
      Paint()
        ..strokeWidth = 2
        ..color = KamColors.gold,
    );
  }

  @override
  bool shouldRepaint(_BipolarTrackPainter old) => old.value != value;
}
