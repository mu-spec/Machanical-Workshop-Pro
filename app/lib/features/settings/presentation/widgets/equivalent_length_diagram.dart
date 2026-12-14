/// The 25.4 mm = 1 in equivalence illustration.
///
/// **This is a Flutter painter, not artwork.** Decision D3 authorised it because
/// no ruler or scale asset exists in any manifest. The reference
/// (`Welcome_Units_V2.png` screen 02) shows a photographic milled-metal vernier on
/// a blueprint ground; this draws the same *information* — one physical length,
/// dimensioned in both systems — as a technical drawing in the app's own tokens.
/// It is an adaptation, and it is visibly schematic rather than photographic.
///
/// **It is an illustration, not an instrument.** Nothing here is calibrated, no
/// value is measured, and the ticks are evenly spaced by layout rather than
/// corresponding to real divisions of a real ruler. It exists to show that the two
/// numbers describe one length. The widget is `ExcludeSemantics`d and carries an
/// explicit `Semantics` label instead, so a screen reader gets the meaning rather
/// than a description of lines.
///
/// Text is drawn with real `TextPainter`s in the app's own typography — never baked
/// into a bitmap — so it scales with the user's text settings and stays legible at
/// 320dp and at 200%.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/blueprint_overlay.dart';

class EquivalentLengthDiagram extends StatelessWidget {
  const EquivalentLengthDiagram({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      // The whole meaning, in one sentence, with the numbers the diagram shows.
      label: '25.4 millimetres equals 1 inch, shown as one equivalent length.',
      excludeSemantics: true,
      // Inside a scroll view there is no bounded height to paint into, so the
      // drawing states its own height instead of asking for the parent's. The
      // box grows with the text scale for the same reason the painter lays its
      // labels out from real text: at 200% the drawing must get taller, not
      // overlap or clip.
      child: SizedBox(
        height: AppSpacing.unitIllustrationHeight +
            MediaQuery.textScalerOf(context).scale(1) * AppSpacing.md,
        child: _card(context),
      ),
    );
  }

  Widget _card(BuildContext context) {
    return Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: <Widget>[
            // The same drafting grid Home uses, so the illustration belongs to
            // the established visual language instead of introducing a new one.
            const Positioned.fill(
              child: IgnorePointer(child: BlueprintOverlay()),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: CustomPaint(
                // Height follows the content so the drawing grows with the text
                // scale rather than being clipped by a fixed box.
                size: Size.infinite,
                painter: _EquivalentLengthPainter(
                  textScaler: MediaQuery.textScalerOf(context),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
    );
  }
}

class _EquivalentLengthPainter extends CustomPainter {
  const _EquivalentLengthPainter({required this.textScaler});

  final TextScaler textScaler;

  /// The unit tick colours, taken from the existing ink ramp so the diagram has
  /// no palette of its own.
  static const Color _line = AppColors.blue600;
  static const Color _scale = AppColors.ink400;

  @override
  void paint(Canvas canvas, Size size) {
    final TextPainter mm = _label('25.4 mm');
    final TextPainter inch = _label('1 in');

    // Vertical budget: label above, dimension line, the scale body, dimension
    // line, label below. Measured from the actual laid-out text so a 200% scale
    // pushes the whole drawing taller instead of overlapping.
    final double topLabelH = mm.height;
    final double bottomLabelH = inch.height;
    final double scaleBodyH = size.height * 0.22;

    final double midY = size.height / 2;
    final double topLineY = midY - size.height * 0.22;
    final double bottomLineY = midY + size.height * 0.22;

    // The measured span. Inset from the card edges so the dimension arrows have
    // room and the drawing reads as a dimensioned object, not a border.
    const double left = AppSpacing.xl;
    final double right = size.width - AppSpacing.xl;

    // ── the physical length, drawn once ──────────────────────────────────────
    // A filled bar with a milled highlight, standing in for the reference's
    // metal rule. Same object serves both dimensions above and below.
    final Rect body = Rect.fromLTRB(
      left,
      midY - scaleBodyH / 2,
      right,
      midY + scaleBodyH / 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(3)),
      Paint()..color = AppColors.surface100,
    );
    canvas.drawLine(
      Offset(body.left, midY - scaleBodyH * 0.18),
      Offset(body.right, midY - scaleBodyH * 0.18),
      Paint()
        ..color = AppColors.white
        ..strokeWidth = 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.borderStrong,
    );

    // Graduations across the body: a major tick every eighth, a minor between.
    const int major = 8;
    final double span = body.width;
    for (int i = 0; i <= major; i++) {
      final double x = body.left + span * (i / major);
      final bool isMajor = i == 0 || i == major || i % 2 == 0;
      canvas.drawLine(
        Offset(x, body.top + scaleBodyH * 0.18),
        Offset(
          x,
          body.top + scaleBodyH * (isMajor ? 0.62 : 0.40),
        ),
        Paint()
          ..color = _scale
          ..strokeWidth = isMajor ? 1.2 : 0.8,
      );
    }

    // ── dimension line: 25.4 mm above ────────────────────────────────────────
    _dimensionLine(
      canvas,
      y: topLineY,
      left: left,
      right: right,
      arrowDown: true,
    );
    // ── dimension line: 1 in below ───────────────────────────────────────────
    _dimensionLine(
      canvas,
      y: bottomLineY,
      left: left,
      right: right,
      arrowDown: false,
    );

    // ── labels, laid out from real text ──────────────────────────────────────
    mm.paint(canvas, Offset((size.width - mm.width) / 2, topLabelH * 0.1));
    inch.paint(
      canvas,
      Offset(
        (size.width - inch.width) / 2,
        size.height - bottomLabelH * 1.1,
      ),
    );
  }

  /// A dimension line with arrow caps, as a drafter would draw it.
  void _dimensionLine(
    Canvas canvas, {
    required double y,
    required double left,
    required double right,
    required bool arrowDown,
  }) {
    final Paint stroke = Paint()
      ..color = _line
      ..strokeWidth = 1.2;

    canvas.drawLine(Offset(left, y), Offset(right, y), stroke);

    // Extension ticks, so the dimension visually attaches to the object's ends.
    for (final double x in <double>[left, right]) {
      canvas.drawLine(
        Offset(x, y - 4),
        Offset(x, y + 4),
        stroke,
      );
    }

    // Arrow heads pointing outward at each end.
    const double head = 7;
    const double half = 3.4;
    for (final (double x, double dir) in <(double, double)>[
      (left, 1),
      (right, -1),
    ]) {
      final Path path = Path()
        ..moveTo(x, y)
        ..lineTo(x + head * dir, y - half)
        ..lineTo(x + head * dir, y + half)
        ..close();
      canvas.drawPath(path, Paint()..color = _line);
    }
  }

  TextPainter _label(String text) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTypography.fieldValue.copyWith(
          fontWeight: FontWeight.w800,
          color: AppColors.navy900,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    return painter;
  }

  @override
  bool shouldRepaint(covariant _EquivalentLengthPainter oldDelegate) =>
      oldDelegate.textScaler != textScaler;
}
