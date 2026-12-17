/// Element ve rol rozetleri: kartta, alt panelde ve arenada can çubuğunun
/// iki yanında. Şimdilik Material ikonlarıyla; Nano Banana ikonları gelince
/// görselle değişir.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import 'texts.dart';

IconData elementIcon(HeroElement e) => switch (e) {
  HeroElement.od => Icons.local_fire_department,
  HeroElement.sub => Icons.water_drop,
  HeroElement.toprak => Icons.landscape,
  HeroElement.agac => Icons.park,
  HeroElement.temur => Icons.hardware,
  HeroElement.yel => Icons.air,
};

IconData roleIcon(Role r) => switch (r) {
  Role.onder => Icons.workspace_premium,
  Role.vurucu => Icons.bolt,
  Role.kalkan => Icons.shield,
  Role.yardimci => Icons.healing,
};

/// Yuvarlak element rozeti: element renginde halka ve ikon.
class ElementBadge extends StatelessWidget {
  const ElementBadge(this.element, {super.key, this.size = 16});

  final HeroElement element;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = elementColor(element);
    return Tooltip(
      message: elementName(element),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xE61B140F),
          border: Border.all(color: c, width: size * 0.08),
        ),
        child: Icon(elementIcon(element), size: size * 0.66, color: c),
      ),
    );
  }
}

/// Köşeli rol rozeti: bronz çerçeve, kemik rengi ikon.
class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key, this.size = 16});

  final Role role;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: roleName(role),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xE61B140F),
          borderRadius: BorderRadius.circular(size * 0.25),
          border: Border.all(
            color: const Color(0xFFC8892E),
            width: size * 0.08,
          ),
        ),
        child: Icon(
          roleIcon(role),
          size: size * 0.66,
          color: const Color(0xFFECDFC3),
        ),
      ),
    );
  }
}
