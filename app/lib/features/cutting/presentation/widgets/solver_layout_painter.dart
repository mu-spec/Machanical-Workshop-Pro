/// Layout renderers built ONLY from real solver coordinates.
///
/// [Layout1DPainter] draws bars with trim bands, kerf ticks and piece
/// rects from `placements`; [Layout2DPainter] draws sheets, parts, cut
/// marks and offcut rectangles from the same data. Nothing here
/// invents geometry: if the solver placed nothing, nothing is drawn.
/// Both painters run inside [ZoomableLayout] — pinch to zoom, drag to
/// pan, fit resets — and scale text so labels stay readable.
library;

import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../domain/cut_types.dart';

class ZoomableLayout extends StatefulWidget {
  const ZoomableLayout({
    super.key,
    required this.child,
    this.aspectRatio = 1.6,
  });

  final Widget child;
  final double aspectRatio;

  @override
  State<ZoomableLayout> createState() => _ZoomableLayoutState();
}

class _ZoomableLayoutState extends State<ZoomableLayout> {
  double _scale = 1;
  Offset _offset = Offset.zero;

  void _fit() => setState(() {
        _scale = 1;
        _offset = Offset.zero;
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return GestureDetector(
                onScaleStart: (_) {},
                onScaleUpdate: (ScaleUpdateDetails d) {
                  setState(() {
                    _scale = (_scale * d.scale / (_lastScale == 0 ? 1 : _lastScale))
                        .clamp(0.4, 8.0);
                    _lastScale = d.scale;
                    _offset += d.focalPointDelta;
                  });
                },
                onScaleEnd: (_) => _lastScale = 0,
                child: ClipRect(
                  child: OverflowBox(
                    maxWidth: constraints.maxWidth * 4,
                    maxHeight: constraints.maxHeight * 4,
                    child: Center(
                      child: Transform.translate(
                        offset: _offset,
                        child: Transform.scale(
                          scale: _scale,
                          child: SizedBox(
                            width: constraints.maxWidth,
                            height: constraints.maxHeight,
                            child: widget.child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton.icon(
              onPressed: _fit,
              icon: const Icon(Icons.fit_screen, size: 16),
              label: const Text('Fit'),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _scale = (_scale * 1.25).clamp(0.4, 8.0)),
              icon: const Icon(Icons.zoom_in, size: 16),
              label: const Text('Zoom'),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _scale = (_scale / 1.25).clamp(0.4, 8.0)),
              icon: const Icon(Icons.zoom_out, size: 16),
              label: const Text('Out'),
            ),
          ],
        ),
      ],
    );
  }

  double _lastScale = 0;
}

/// 1D: stacked bars at real relative lengths — pieces as labelled
/// blocks, kerf as thin gaps with cut ticks, dashed trim ends, dashed
/// remnant/offcut at the tail of each bar.
class Layout1DPainter extends CustomPainter {
  Layout1DPainter({
    required this.input,
    required this.plan,
    this.selectedPieceId,
  });

  final CutJobInput input;
  final CutPlanResult plan;
  final String? selectedPieceId;

  @override
  void paint(Canvas canvas, Size size) {
    final CutConstraints c = input.constraints;
    final Map<String, StockSpec> specs = <String, StockSpec>{
      for (final StockSpec s in input.stocks) s.id: s,
    };
    // group placements per bar instance, in sequence order
    final Map<String, List<PiecePlacement>> bars = <String, List<PiecePlacement>>{};
    for (final PiecePlacement p in plan.placements) {
      bars.putIfAbsent('${p.stockSpecId}#${p.stockOrdinal}',
              () => <PiecePlacement>[])
          .add(p);
    }
    final List<String> keys = bars.keys.toList()..sort();
    if (keys.isEmpty) return;

    final double rowH = size.height / keys.length;
    const double labelW = 0;
    for (int i = 0; i < keys.length; i++) {
      final List<PiecePlacement> parts = bars[keys[i]]!
        ..sort((PiecePlacement a, PiecePlacement b) =>
            a.sequenceIndex.compareTo(b.sequenceIndex));
      final StockSpec spec = specs[parts.first.stockSpecId]!;
      final double top = i * rowH + 6;
      final double h = rowH - 14;
      if (h <= 4) continue;
      final double usableW = size.width - labelW - 8;
      final double sc = spec.lengthM > 0 ? usableW / spec.lengthM : 0;
      final double x0 = labelW + 4;

      // bar outline
      final Paint barPaint = Paint()
        ..color = const Color(0xFF374151)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawRect(Rect.fromLTWH(x0, top, spec.lengthM * sc, h), barPaint);

      // trim bands (dashed)
      final Paint trimPaint = Paint()
        ..color = const Color(0xFF9CA3AF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round;
      final Path trimPath = Path();
      // left trim edge
      trimPath.moveTo(x0 + c.trimM * sc, top);
      trimPath.lineTo(x0 + c.trimM * sc, top + h);
      trimPath.moveTo(x0 + (spec.lengthM - c.trimM) * sc, top);
      trimPath.lineTo(x0 + (spec.lengthM - c.trimM) * sc, top + h);
      canvas.drawPath(trimPath, trimPaint);

      // pieces
      final Paint fill = Paint()..color = const Color(0xFFBCDBFD);
      final Paint border = Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final PiecePlacement p in parts) {
        final Rect r = Rect.fromLTWH(
            x0 + p.xM * sc, top + 2, p.wM * sc, h - 4);
        final bool selected = p.pieceId == selectedPieceId;
        canvas.drawRect(
            r,
            Paint()
              ..color = selected
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFBCDBFD));
        canvas.drawRect(r, border);
        if (r.width > 26) {
          _label(canvas, p.label, r.center, Colors.black87,
              fontSize: (h * 0.4).clamp(8.0, 13.0));
        }
        // kerf tick after the piece
        final double kx = x0 + (p.xM + p.wM) * sc;
        final Paint kerf = Paint()
          ..color = const Color(0xFF6B7280)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(kx, top + 1), Offset(kx, top + h - 1), kerf);
      }

      // offcut (dashed) at the remnant
      final Paint dash = Paint()
        ..color = const Color(0xFF6B7280)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final OffcutRecord o in plan.offcuts) {
        if (o.stockSpecId != parts.first.stockSpecId ||
            o.stockOrdinal != parts.first.stockOrdinal) {
          continue;
        }
        final Rect or = Rect.fromLTWH(
            x0 + o.xM * sc, top + 2, o.wM * sc, h - 4);
        _dashedRect(canvas, or, dash);
        if (or.width > 40) {
          _label(canvas, 'offcut', or.center, const Color(0xFF6B7280),
              fontSize: 9);
        }
      }

      // bar caption
      _label(
        canvas,
        'Bar ${parts.first.stockOrdinal + 1} · ${spec.label} · '
        '${spec.lengthM.toStringAsFixed(2)} m',
        Offset(x0, top + h + 3),
        const Color(0xFF6B7280),
        fontSize: 9,
        align: TextAlign.left,
      );
    }
  }

  void _label(Canvas canvas, String text, Offset center, Color color,
      {required double fontSize, TextAlign align = TextAlign.center}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _dashedRect(Canvas canvas, Rect r, Paint paint) {
    paint.style = PaintingStyle.stroke;
    final Path path = Path()..addRect(r);
    for (final PathMetric m in path.computeMetrics()) {
      double dist = 0;
      while (dist < m.length) {
        canvas.drawPath(m.extractPath(dist, dist + 4), paint);
        dist += 8;
      }
    }
  }

  @override
  bool shouldRepaint(Layout1DPainter old) =>
      old.plan != plan || old.input != input || old.selectedPieceId != selectedPieceId;
}

/// 2D: sheets at real proportions — parts `#BCDBFD` with blue border
/// and bold centred label (amber for the selected piece), dashed
/// offcut rectangles, dashed kerf marks at recorded cut lines, dashed
/// trim inset. Straight from solver coordinates, never a decorative
/// picture.
class Layout2DPainter extends CustomPainter {
  Layout2DPainter({
    required this.input,
    required this.plan,
    this.selectedPieceId,
    this.showCutMarks = true,
  });

  final CutJobInput input;
  final CutPlanResult plan;
  final String? selectedPieceId;
  final bool showCutMarks;

  @override
  void paint(Canvas canvas, Size size) {
    final CutConstraints c = input.constraints;
    final Map<String, StockSpec> specs = <String, StockSpec>{
      for (final StockSpec s in input.stocks) s.id: s,
    };
    final Map<String, List<PiecePlacement>> sheets = <String, List<PiecePlacement>>{};
    for (final PiecePlacement p in plan.placements) {
      sheets.putIfAbsent('${p.stockSpecId}#${p.stockOrdinal}',
              () => <PiecePlacement>[])
          .add(p);
    }
    final List<String> keys = sheets.keys.toList()..sort();
    if (keys.isEmpty) return;

    // Fit all used sheets into the viewport, preserving proportions.
    double maxW = 1, maxH = 1;
    for (final String k in keys) {
      final StockSpec s = specs[sheets[k]!.first.stockSpecId]!;
      maxW = s.widthM > maxW ? s.widthM : maxW;
      maxH = s.heightM > maxH ? s.heightM : maxH;
    }
    final double sc = size.width / maxW < size.height / maxH
        ? size.width / maxW
        : size.height / maxH;
    final double ox = (size.width - maxW * sc) / 2;
    final double oy = (size.height - maxH * sc) / 2;

    for (int i = 0; i < keys.length; i++) {
      final List<PiecePlacement> parts = sheets[keys[i]]!;
      final StockSpec spec = specs[parts.first.stockSpecId]!;
      final double sx = ox;
      final double sy = oy + i * (spec.heightM * sc + 14);

      // sheet outline
      final Rect sheetRect = Rect.fromLTWH(sx, sy, spec.widthM * sc, spec.heightM * sc);
      canvas.drawRect(
          sheetRect,
          Paint()
            ..color = const Color(0xFF374151)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4);

      // trim inset (dashed grey)
      final Rect trimRect = Rect.fromLTWH(
        sx + c.trimM * sc,
        sy + c.trimM * sc,
        (spec.widthM - 2 * c.trimM) * sc,
        (spec.heightM - 2 * c.trimM) * sc,
      );
      _dashed(canvas, trimRect, const Color(0xFF9CA3AF));

      // cut marks (small dashed kerf lines from actual cut steps)
      if (showCutMarks) {
        final Paint cutPaint = Paint()
          ..color = const Color(0xFF9CA3AF)
          ..strokeWidth = 0.7;
        for (final CutStep s in plan.cutSteps) {
          if (s.stockSpecId != spec.id || s.stockOrdinal != parts.first.stockOrdinal) {
            continue;
          }
          if (s.orientation == 'v') {
            final double x = sx + s.xM * sc;
            _dashedLine(canvas, Offset(x, sy + s.yM * sc),
                Offset(x, sy + (s.yM + s.lengthM) * sc), cutPaint);
          } else {
            final double y = sy + s.yM * sc;
            _dashedLine(canvas, Offset(sx + s.xM * sc, y),
                Offset(sx + (s.xM + s.lengthM) * sc, y), cutPaint);
          }
        }
      }

      // parts — polygon placements draw their REAL outline (never a
      // bounding-box stand-in); rectangular placements keep the rect.
      for (final PiecePlacement p in parts) {
        final Rect r = Rect.fromLTWH(
            sx + p.xM * sc, sy + p.yM * sc, p.wM * sc, p.hM * sc);
        final bool selected = p.pieceId == selectedPieceId;
        final List<double>? outline = p.outlineM;
        final bool hasOutline = outline != null && outline.length >= 6;
        if (hasOutline) {
          final Path path = Path()
            ..moveTo(sx + outline[0] * sc, sy + outline[1] * sc);
          for (int k = 2; k + 1 < outline.length; k += 2) {
            path.lineTo(sx + outline[k] * sc, sy + outline[k + 1] * sc);
          }
          path.close();
          canvas.drawPath(
              path,
              Paint()
                ..color = selected
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFFBCDBFD));
          canvas.drawPath(
              path,
              Paint()
                ..color = selected
                    ? const Color(0xFFB45309)
                    : const Color(0xFF2563EB)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.1);
        } else {
        canvas.drawRect(
            r,
            Paint()
              ..color = selected
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFBCDBFD));
        canvas.drawRect(
            r,
            Paint()
              ..color = selected
                  ? const Color(0xFFB45309)
                  : const Color(0xFF2563EB)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1);
        }
        if (r.width > 30 && r.height > 14) {
          final TextPainter tp = TextPainter(
            text: TextSpan(
              text: p.label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: r.width - 4);
          tp.paint(canvas,
              r.center - Offset(tp.width / 2, tp.height / 2));
        }
      }

      // offcuts (dashed grey with label)
      for (final OffcutRecord o in plan.offcuts) {
        if (o.stockSpecId != spec.id || o.stockOrdinal != parts.first.stockOrdinal) {
          continue;
        }
        final Rect r = Rect.fromLTWH(
            sx + o.xM * sc, sy + o.yM * sc, o.wM * sc, o.hM * sc);
        _dashed(canvas, r, const Color(0xFF6B7280));
        if (r.width > 46 && r.height > 14) {
          final TextPainter tp = TextPainter(
            text: const TextSpan(
              text: 'Offcut',
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
        }
      }

      // sheet caption
      final TextPainter cap = TextPainter(
        text: TextSpan(
          text: 'Sheet ${parts.first.stockOrdinal + 1} · ${spec.label} · '
              '${spec.widthM.toStringAsFixed(0)} × ${spec.heightM.toStringAsFixed(0)} '
              '${input.units}',
          style: const TextStyle(
              color: Color(0xFF6B7280), fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      cap.paint(canvas, Offset(sx, sy + spec.heightM * sc + 2));
    }
  }

  void _dashed(Canvas canvas, Rect r, Color color) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final Path path = Path()..addRect(r);
    for (final PathMetric m in path.computeMetrics()) {
      double dist = 0;
      while (dist < m.length) {
        canvas.drawPath(m.extractPath(dist, dist + 4), paint);
        dist += 8;
      }
    }
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    final Path path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    for (final PathMetric m in path.computeMetrics()) {
      double dist = 0;
      while (dist < m.length) {
        canvas.drawPath(m.extractPath(dist, dist + 3), paint);
        dist += 6;
      }
    }
  }

  @override
  bool shouldRepaint(Layout2DPainter old) =>
      old.plan != plan ||
      old.input != input ||
      old.selectedPieceId != selectedPieceId ||
      old.showCutMarks != showCutMarks;
}
