import 'package:flutter/material.dart';

import '../theme.dart';

/// Kilim kırmızısı bildirim sayısı; [NoticeBadge.mark] sayı yerine "!".
class NoticeBadge extends StatelessWidget {
  const NoticeBadge(int this.count, {super.key});
  const NoticeBadge.mark({super.key}) : count = null;

  final int? count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: KamColors.kilimRed,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: KamColors.gold),
    ),
    child: Text(
      switch (count) {
        null => '!',
        > 99 => '99+',
        final n => '$n',
      },
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.w700,
        color: KamColors.bone,
      ),
    ),
  );
}
