/// The restrained blueprint texture that sits over each task card.
///
/// A 16dp grid of white hairlines at very low opacity, faded out behind the
/// text by a linear mask so it never interferes with legibility. Drawn into a
/// [Canvas] rather than shipped as an image, so it stays crisp at every density
/// and adds nothing to the bundle.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class BlueprintOverlay extends StatelessWidget {
  const BlueprintOverlay({
    this.cellSize = 16,
    this.opacity = 0.30,
    super.key,
  });

  /// Grid pitch in logical pixels. 16 matches the approved still.
  final double cellSize;

  /// Overall strength. The still composites this at 0.30.
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _BlueprintPainter(cellSize: cellSize, opacity: opacity),
        size: Size.infinite,
      ),
    );
  }
}

class _BlueprintPainter extends CustomPainter {
  const _BlueprintPainter({required this.cellSize, required this.opacity});

  final double cellSize;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0 || cellSize <= 0) return;

    // Vertical hairlines: slightly stronger on every 4th line so the grid reads
    // as drawing paper rather than a uniform mesh.
    final Paint paint = Paint()..style = PaintingStyle.stroke;

    for (double x = 0; x <= size.width; x += cellSize) {
      final bool major = (x / cellSize).round() % 4 == 0;
      paint
        ..strokeWidth = major ? 0.9 : 0.75
        ..color = Colors.white.withValues(alpha: (major ? 0.085 : 0.060) * opacity);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    paint.strokeWidth = 0.75;
    paint.color = Colors.white.withValues(alpha: 0.060 * opacity);
    for (double y = 0; y <= size.height; y += cellSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_BlueprintPainter old) =>
      old.cellSize != cellSize || old.opacity != opacity;
}

/// The blueprint texture, faded in from the left so it is absent behind the
/// text and strongest over the artwork.
///
/// This is a single layer, not a wrapper: it is meant to be placed directly in a
/// [Stack] above the card gradient and below the content. Wrapping a child would
/// put the texture in a nested stack that paints *over* that child instead of
/// under it.
class BlueprintBackdrop extends StatelessWidget {
  const BlueprintBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Color(0x00000000),
          Color(0x00000000),
          Color(0x8C000000),
          Color(0xF2000000),
        ],
        stops: <double>[0, 0.34, 0.62, 0.95],
      ).createShader(bounds),
      child: const BlueprintOverlay(),
    );
  }
}
