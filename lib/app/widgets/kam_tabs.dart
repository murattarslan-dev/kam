import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import 'kam_widgets.dart';

/// Temalı sekme şeridi: eşit genişlikte Töz çerçeveli (KamFrame) sekmeler,
/// seçili olan köz parıltılı. Dar ekranda yazı küçülür, alt satıra kaymaz.
class KamTabs<T> extends StatelessWidget {
  const KamTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });

  /// (değer, etiket, görsel yuvası, yedek simge).
  final List<(T, String, UiAsset?, IconData?)> tabs;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _tab(context, tabs[i])),
        ],
      ],
    );
  }

  Widget _tab(BuildContext context, (T, String, UiAsset?, IconData?) t) {
    final (value, label, asset, icon) = t;
    final on = value == selected;
    final color = on ? KamColors.gold : KamColors.boneDim;
    return KamFrame(
      selected: on,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      onTap: () {
        if (on) return;
        Sfx.instance.play(SfxSound.tiklama);
        onChanged(value);
      },
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (asset != null && UiAssets.instance.has(asset)) ...[
              SlotIcon(asset, icon ?? Icons.circle, size: 18),
              const SizedBox(width: 6),
            ] else if (icon != null) ...[
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
            ],
            Text(
              kamUpper(context, label),
              maxLines: 1,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 1.1,
                color: color,
                shadows: const [
                  Shadow(color: Color(0xCC000000), blurRadius: 4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Küçük temalı düğme: Töz çerçevesi + altın Cinzel. [primary] köz
/// parıltılı çerçeveyle öne çıkar; [onTap] null ise demir grisi (pasif).
class KamSmallButton extends StatelessWidget {
  const KamSmallButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = !enabled
        ? KamColors.boneDim
        : primary
        ? KamColors.gold
        : KamColors.bone;
    return KamFrame(
      onTap: enabled
          ? () {
              Sfx.instance.play(SfxSound.tiklama);
              onTap!();
            }
          : () {},
      enabled: enabled,
      selected: enabled && primary,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              kamUpper(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 1,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
