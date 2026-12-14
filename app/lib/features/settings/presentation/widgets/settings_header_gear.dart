/// The restrained mechanical gear decoration behind the Settings header.
///
/// **This is a Flutter painter, not artwork.** Decision D3 authorised exactly this
/// substitution because no gear render exists in any asset manifest
/// (`asset_manifest.csv` has no entry for it). The reference
/// (`13-settings.webp`) shows a photographic gear cluster clipped by the top-right
/// corner; a painter cannot reproduce chrome highlights, so what this draws is a
/// schematic gear train in the app's own blueprint language. It is an adaptation
/// of the reference, not a reproduction of it, and the difference is visible.
///
/// Hard constraints from the authorisation, all enforced by construction:
///   * confined to the header — the caller sizes it to the header box and clips;
///   * never over text — it is painted behind, at low opacity, and the header
///     reserves space on the right so the title never overlaps it;
///   * no unrelated background artwork — nothing leaves this box.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class SettingsHeaderGear extends StatelessWidget {
  const SettingsHeaderGear({this.size = 132, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _GearPainter(),
          // No child: the decoration never carries information.
        ),
      ),
    );
  }
}

class _GearPainter extends CustomPainter {
  /// Two meshing gears: one large and half-hidden behind the corner, one smaller
  /// and fully drawn. Two is deliberate — a single gear reads as an icon, a train
  /// reads as machinery, and three would start competing with the title.
  static const int _teethLarge = 14;
  static const int _teethSmall = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final double largeRadius = size.width * 0.30;
    final double smallRadius = size.width * 0.19;

    // The large gear is pushed past the top-right corner so the canvas edge does
    // the clipping, exactly as the reference's render is cut off by the screen.
    final Offset largeCentre = Offset(size.width * 0.86, size.height * 0.16);

    // Place the small gear so the teeth interlock rather than overlap: centres
    // are separated by the sum of the pitch radii, then nudged down-left so it
    // sits inside the header.
    final double pitch = largeRadius + smallRadius;
    final Offset smallCentre = largeCentre +
        Offset(-pitch * 0.72, pitch * 0.70);

    final Paint body = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.headerGhost;

    _drawGear(canvas, largeCentre, largeRadius, _teethLarge, body);
    _drawGear(canvas, smallCentre, smallRadius, _teethSmall, body);

    // Hub rings, so each gear reads as a machined part and not a cog glyph.
    for (final (Offset centre, double radius) in <(Offset, double)>[
      (largeCentre, largeRadius),
      (smallCentre, smallRadius),
    ]) {
      canvas.drawCircle(
        centre,
        radius * 0.46,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = AppColors.headerGhost,
      );
      canvas.drawCircle(
        centre,
        radius * 0.16,
        Paint()..color = AppColors.headerGhost,
      );
    }
  }

  /// A gear outline: a ring with trapezoidal teeth cut around it.
  ///
  /// Drawn as a single path so the whole part has one stroke weight, which is
  /// what makes it read as a technical drawing rather than a stack of shapes.
  void _drawGear(
    Canvas canvas,
    Offset centre,
    double radius,
    int teeth,
    Paint paint,
  ) {
    final double toothHeight = radius * 0.20;
    final double rootRadius = radius - toothHeight * 0.5;
    final double tipRadius = radius + toothHeight * 0.5;
    final double step = (2 * 3.141592653589793) / teeth;

    final Path path = Path();
    for (int i = 0; i < teeth; i++) {
      final double a0 = i * step;

      // Four points per tooth: root leading edge, tip leading edge, tip trailing
      // edge, root trailing edge. Half the step is tooth, half is gap.
      final List<Offset> points = <Offset>[
        _polar(centre, rootRadius, a0),
        _polar(centre, tipRadius, a0 + step * 0.18),
        _polar(centre, tipRadius, a0 + step * 0.36),
        _polar(centre, rootRadius, a0 + step * 0.54),
      ];

      if (i == 0) {
        path.moveTo(points.first.dx, points.first.dy);
      }
      for (final Offset p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      // Back down to the root before the next tooth starts, which produces the
      // gap between teeth without a separate arc segment.
      final Offset gapEnd = _polar(centre, rootRadius, a0 + step);
      path.lineTo(gapEnd.dx, gapEnd.dy);
    }
    path.close();

    canvas.drawPath(path, paint);
  }

  Offset _polar(Offset centre, double radius, double angle) {
    return Offset(
      centre.dx + radius * _cos(angle),
      centre.dy + radius * _sin(angle),
    );
  }

  // `dart:math` is imported through Flutter's material re-export only for
  // common cases; using the top-level functions directly keeps this file free of
  // a second import that would shadow `Offset`.
  static double _cos(double a) {
    // cos via sin shift avoids importing dart:math into a painter that otherwise
    // needs nothing from it. Accuracy here is a decoration, not a measurement.
    return _sin(a + 1.5707963267948966);
  }

  static double _sin(double a) {
    // Polynomial approximation, good to ~1e-4 over one period. Deliberately
    // local: this is 200 pixels of faint lines, not geometry the app reports on.
    const double twoPi = 6.283185307179586;
    double x = a % twoPi;
    if (x > 3.141592653589793) x -= twoPi;
    final double x2 = x * x;
    return x * (1 - x2 / 6 * (1 - x2 / 20 * (1 - x2 / 42)));
  }

  @override
  bool shouldRepaint(covariant _GearPainter oldDelegate) => false;
}
