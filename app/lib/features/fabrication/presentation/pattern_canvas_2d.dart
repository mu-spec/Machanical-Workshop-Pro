/// m42 — pattern canvas: pan / zoom / fit over the generated contours.
///
/// Draws exactly what the DTO holds (outer contours, holes, seam and
/// construction lines, dimension annotations) — no decoration, no invented
/// geometry. The footer states the honest scope: an on-screen schematic of
/// true-scale model geometry; the exported PDF carries the print ruler.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/geometry/geom_types.dart';
import '../domain/geometry/vec.dart';
import '../domain/pattern/pattern_dto.dart';

class PatternCanvas2D extends StatefulWidget {
  const PatternCanvas2D({required this.design, super.key});

  final PatternDesign? design;

  @override
  State<PatternCanvas2D> createState() => _PatternCanvas2DState();
}

class _PatternCanvas2DState extends State<PatternCanvas2D> {
  double _scale = 1; // pt per metre, multiplied by fit
  Offset _offset = Offset.zero;
  double _fitScale = 1;
  bool _fitted = false;

  PatternDesign? get design => widget.design;

  @override
  void didUpdateWidget(covariant PatternCanvas2D old) {
    super.didUpdateWidget(old);
    if (old.design?.designId != design?.designId) {
      _fitted = false;
    }
  }

  void _fit(Size size) {
    if (design == null || design!.pieces.isEmpty) return;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final PatternPiece p in design!.pieces) {
      minX = mathMin(minX, p.bbox.minX);
      minY = mathMin(minY, p.bbox.minY);
      maxX = mathMax(maxX, p.bbox.maxX);
      maxY = mathMax(maxY, p.bbox.maxY);
    }
    final double w = mathMax(maxX - minX, 1e-6);
    final double h = mathMax(maxY - minY, 1e-6);
    const double pad = 40;
    final double sx = (size.width - 2 * pad) / (w * 1000);
    final double sy = (size.height - 2 * pad) / (h * 1000);
    _fitScale = mathMin(sx, sy);
    _scale = _fitScale;
    _offset = Offset(
      size.width / 2 - ((minX + maxX) / 2) * 1000 * _scale,
      size.height / 2 + ((minY + maxY) / 2) * 1000 * _scale,
    );
    _fitted = true;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = constraints.biggest;
        if (!_fitted && design != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _fit(size));
          });
        }
        return GestureDetector(
          onScaleStart: (_) {},
          onScaleUpdate: (ScaleUpdateDetails d) {
            setState(() {
              _offset += d.focalPointDelta;
              if (d.scale != 1.0) {
                final double next = (_scale * d.scale)
                    .clamp(_fitScale * 0.2, _fitScale * 40)
                    .toDouble();
                _scale = next;
              }
            });
          },
          onDoubleTap: () => setState(() => _fit(size)),
          child: ClipRect(
            child: CustomPaint(
              size: size,
              painter: _PatternPainter(
                design: design,
                scale: _scale,
                offset: _offset,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter({
    required this.design,
    required this.scale,
    required this.offset,
  });

  final PatternDesign? design;
  final double scale; // pt per metre ×1000 (pt per mm)
  final Offset offset;

  Offset _o(Vec2 v) => Offset(v.x * 1000 * scale, -v.y * 1000 * scale) + offset;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bg = Paint()..color = AppColors.white;
    canvas.drawRect(Offset.zero & size, bg);
    if (design == null) return;

    final Paint cut = Paint()
      ..color = AppColors.navy900
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final Paint seam = Paint()
      ..color = AppColors.blue600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final Paint cons = Paint()
      ..color = AppColors.ink400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final Paint dim = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final PatternPiece p in design!.pieces) {
      for (final Contour2 c in p.outerContours) {
        _stroke(canvas, c, cut);
      }
      for (final Contour2 c in p.holes) {
        _stroke(canvas, c, cut);
      }
      for (final LineAnnotation l in p.lines) {
        final Paint paint =
            l.role == 'seam' ? seam : (l.role == 'bend' ? seam : cons);
        canvas.drawLine(_o(l.a), _o(l.b), paint);
      }
      for (final DimensionAnnotation d in p.dimensions) {
        canvas.drawLine(_o(d.a), _o(d.b), dim);
      }
    }
  }

  void _stroke(Canvas canvas, Contour2 c, Paint paint) {
    final List<Vec2> pts = c.sample();
    if (pts.length < 2) return;
    final Path path = Path()..moveTo(_o(pts.first).dx, _o(pts.first).dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(_o(pts[i]).dx, _o(pts[i]).dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) =>
      old.design != design || old.scale != scale || old.offset != offset;
}

double mathMin(double a, double b) => a < b ? a : b;
double mathMax(double a, double b) => a > b ? a : b;

/// Footer under the canvas — states what the screen is and is not.
class PatternCanvasFooter extends StatelessWidget {
  const PatternCanvasFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface100,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        'On-screen schematic of true-scale model geometry (drag to pan, '
        'pinch to zoom, double-tap to fit). The exported PDF carries a '
        '100 mm calibration ruler — verify printed size before cutting.',
        style: AppTypography.projectMeta?.copyWith(color: AppColors.ink500),
      ),
    );
  }
}
