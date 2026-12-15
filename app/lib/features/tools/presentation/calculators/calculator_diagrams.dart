import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Every diagram key the painter below knows how to draw.
///
/// A calculator spec's `diagram` field must be one of these: the registry
/// test asserts it, so a new calculator cannot ship with a diagram the
/// painter would silently drop to the neutral frame. Keep this set in step
/// with the `_DiagramPainter` switch.
const Set<String> kDiagramKeys = <String>{
  'gear',
  'shaft',
  'pulley',
  'belt',
  'profile',
  'pipe',
  'thermal',
  'piston',
  'spring',
  'machining',
  'density',
  'pump',
  'fit',
  'weld',
};

/// Contextual line diagram shown on a calculator detail screen.
///
/// Phase 03: one compact, code-drawn schematic per calculator key (no
/// bitmap assets, no AI-generated technical tables — geometry only, drawn
/// from the calculator's own inputs where provided). Unknown keys render a
/// neutral frame so a missing diagram never blocks a calculator.
class CalculatorDiagram extends StatelessWidget {
  const CalculatorDiagram({super.key, required this.diagramKey, this.input});

  /// Diagram key from the spec's `diagram` field (`gear`, `shaft`, …).
  final String diagramKey;

  /// Raw input map from the running calculation, used to draw proportions
  /// (e.g. gear tooth counts, shaft diameters). May be null before the
  /// first Calculate.
  final Map<String, double>? input;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: CustomPaint(
        painter: _DiagramPainter(
          diagramKey: diagramKey,
          input: input,
          stroke: scheme.onSurfaceVariant,
          accent: scheme.primary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _DiagramPainter extends CustomPaintPainter {
  _DiagramPainter({
    required this.diagramKey,
    required this.input,
    required this.stroke,
    required this.accent,
  });

  final String diagramKey;
  final Map<String, double>? input;
  final Color stroke;
  final Color accent;

  static const _pi = math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Paint()
      ..color = stroke.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      frame,
    );
    switch (diagramKey) {
      case 'gear':
        _gear(canvas, size);
      case 'shaft':
        _shaftTorque(canvas, size);
      case 'pulley':
        _pulley(canvas, size);
      case 'belt':
        _belt(canvas, size);
      case 'profile':
        _profileWeight(canvas, size);
      case 'pipe':
        _pipe(canvas, size);
      case 'thermal':
        _thermal(canvas, size);
      case 'piston':
        _pressureForce(canvas, size);
      case 'spring':
        _spring(canvas, size);
      case 'machining':
        _machining(canvas, size);
      case 'density':
        _densitySample(canvas, size);
      case 'pump':
        _pump(canvas, size);
      case 'fit':
        _fit(canvas, size);
      case 'weld':
        _weld(canvas, size);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_DiagramPainter oldDelegate) =>
      oldDelegate.diagramKey != diagramKey || oldDelegate.input != input;

  // ---------------------------------------------------------------- helpers

  Paint _line(Color color, {double width = 1.6}) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  Paint _fill(Color color) => Paint()..color = color;

  void _label(
    Canvas canvas,
    String text,
    Offset at, {
    Color? color,
    double fontSize = 11,
    TextAlign align = TextAlign.center,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? stroke,
          fontSize: fontSize,
          height: 1.2,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 160);
    final origin = switch (align) {
      TextAlign.left => at,
      TextAlign.right => Offset(at.dx - painter.width, at.dy),
      _ => Offset(at.dx - painter.width / 2, at.dy),
    };
    painter.paint(canvas, origin);
  }

  void _arrow(Canvas canvas, Offset from, Offset to, {Color? color}) {
    final c = color ?? accent;
    final p = _line(c, width: 1.4);
    canvas.drawLine(from, to, p);
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    const head = 7.0;
    for (final sweep in const [2.6, -2.6]) {
      final tip = Offset(
        to.dx + head * math.cos(angle + sweep),
        to.dy + head * math.sin(angle + sweep),
      );
      canvas.drawLine(to, tip, p);
    }
  }

  void _arcArrow(Canvas canvas, Offset center, double radius, double sweep,
      {Color? color}) {
    final c = color ?? accent;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final start = -_pi / 2;
    final end = start + sweep;
    canvas.drawArc(rect, start, sweep, false, _line(c, width: 1.4));
    final tip = Offset(
      center.dx + radius * math.cos(end),
      center.dy + radius * math.sin(end),
    );
    final tangent = end + (sweep > 0 ? _pi / 2 : -_pi / 2);
    for (final sweep2 in const [2.6, -2.6]) {
      final barb = Offset(
        tip.dx + 7 * math.cos(tangent + sweep2),
        tip.dy + 7 * math.sin(tangent + sweep2),
      );
      canvas.drawLine(tip, barb, _line(c, width: 1.4));
    }
  }

  // ------------------------------------------------------------- diagrams

  void _gear(Canvas canvas, Size s) {
    final inputGear = Offset(s.width * 0.34, s.height * 0.5);
    final outputGear = Offset(s.width * 0.72, s.height * 0.5);
    final teethIn = (input?['driverTeeth'] ?? 20).clamp(8, 60);
    final teethOut = (input?['drivenTeeth'] ?? 40).clamp(8, 60);
    final rIn = s.height * 0.17;
    final rOut = rIn * (teethOut / teethIn).clamp(0.7, 2.2);

    void drawGear(Offset c, double r, double teeth, Color color) {
      final toothH = (r * 0.16).clamp(3.0, 9.0);
      final path = Path();
      final n = teeth.round().clamp(8, 48);
      for (var i = 0; i < n; i++) {
        final a0 = 2 * _pi * i / n;
        final a1 = 2 * _pi * (i + 0.45) / n;
        final a2 = 2 * _pi * (i + 0.55) / n;
        final a3 = 2 * _pi * (i + 1) / n;
        final ro = r + toothH;
        final p0 = Offset(c.dx + r * math.cos(a0), c.dy + r * math.sin(a0));
        final p1 = Offset(c.dx + ro * math.cos(a1), c.dy + ro * math.sin(a1));
        final p2 = Offset(c.dx + ro * math.cos(a2), c.dy + ro * math.sin(a2));
        final p3 = Offset(c.dx + r * math.cos(a3), c.dy + r * math.sin(a3));
        if (i == 0) {
          path.moveTo(p0.dx, p0.dy);
        }
        path
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy);
      }
      path.close();
      canvas.drawPath(path, _line(color, width: 1.6));
      canvas.drawCircle(c, r * 0.28, _line(color, width: 1.2));
    }

    drawGear(inputGear, rIn, teethIn.toDouble(), stroke);
    drawGear(outputGear, rOut, teethOut.toDouble(), accent);
    _arcArrow(canvas, inputGear, rIn * 0.55, 1.9);
    _arcArrow(canvas, outputGear, rOut * 0.55, 1.6);
    _label(canvas, 'driver', Offset(inputGear.dx, inputGear.dy + rIn + 16));
    _label(canvas, 'driven', Offset(outputGear.dx, outputGear.dy + rOut + 16),
        color: accent);
    _label(canvas, '${teethIn.round()}T', Offset(inputGear.dx, inputGear.dy - rIn - 22));
    _label(canvas, '${teethOut.round()}T', Offset(outputGear.dx, outputGear.dy - rOut - 22),
        color: accent);
  }

  void _shaftTorque(Canvas canvas, Size s) {
    final y = s.height * 0.5;
    final x0 = s.width * 0.18;
    final x1 = s.width * 0.82;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), _line(stroke, width: 6));
    // bearing marks
    for (final x in [x0 + 8, x1 - 8]) {
      canvas.drawLine(
          Offset(x, y - 14), Offset(x, y + 14), _line(stroke, width: 2));
    }
    _arcArrow(canvas, Offset((x0 + x1) / 2, y), s.height * 0.24, 2.4);
    _arrow(canvas, Offset(x1 + 4, y - 18), Offset(x1 + 4, y + 18));
    _label(canvas, 'shaft', Offset((x0 + x1) / 2, y + 30));
    _label(canvas, 'ω (input)', Offset((x0 + x1) / 2, y - s.height * 0.30));
    _label(canvas, 'τ (output)', Offset(x1 + 6, y + 34), color: accent);
  }

  void _pulley(Canvas canvas, Size s) {
    final left = Offset(s.width * 0.24, s.height * 0.52);
    final right = Offset(s.width * 0.74, s.height * 0.52);
    final rL = s.height * 0.16;
    final rR = s.height * 0.10;
    canvas.drawCircle(left, rL, _line(stroke, width: 1.8));
    canvas.drawCircle(left, rL * 0.25, _line(stroke, width: 1.2));
    canvas.drawCircle(right, rR, _line(accent, width: 1.8));
    canvas.drawCircle(right, rR * 0.25, _line(accent, width: 1.2));
    // belt (outer tangents, simplified as top/bottom lines)
    canvas.drawLine(
        Offset(left.dx, left.dy - rL), Offset(right.dx, right.dy - rR),
        _line(stroke, width: 1.2));
    canvas.drawLine(
        Offset(left.dx, left.dy + rL), Offset(right.dx, right.dy + rR),
        _line(stroke, width: 1.2));
    _arcArrow(canvas, left, rL * 0.55, 1.9);
    _arcArrow(canvas, right, rR * 0.55, 1.9, color: accent);
    _label(canvas, 'driver', Offset(left.dx, left.dy + rL + 16));
    _label(canvas, 'driven', Offset(right.dx, right.dy + rR + 16), color: accent);
  }

  void _belt(Canvas canvas, Size s) {
    final left = Offset(s.width * 0.24, s.height * 0.5);
    final right = Offset(s.width * 0.74, s.height * 0.5);
    final r = s.height * 0.13;
    final crossed = (input?['crossed'] ?? 0) >= 0.5;
    canvas.drawCircle(left, r, _line(stroke, width: 1.8));
    canvas.drawCircle(right, r, _line(accent, width: 1.8));
    if (crossed) {
      canvas.drawLine(
          Offset(left.dx, left.dy - r), Offset(right.dx, right.dy + r),
          _line(stroke, width: 1.2));
      canvas.drawLine(
          Offset(left.dx, left.dy + r), Offset(right.dx, right.dy - r),
          _line(stroke, width: 1.2));
    } else {
      canvas.drawLine(
          Offset(left.dx, left.dy - r), Offset(right.dx, right.dy - r),
          _line(stroke, width: 1.2));
      canvas.drawLine(
          Offset(left.dx, left.dy + r), Offset(right.dx, right.dy + r),
          _line(stroke, width: 1.2));
    }
    _label(canvas, crossed ? 'crossed' : 'open',
        Offset(s.width * 0.49, s.height * 0.16), color: accent);
    _label(canvas, 'belt length L', Offset(s.width * 0.49, s.height * 0.86));
  }

  void _profileWeight(Canvas canvas, Size s) {
    // I-beam cross-section
    final cx = s.width * 0.5;
    final w = s.width * 0.44;
    final h = s.height * 0.6;
    final t = h * 0.14;
    final web = w * 0.12;
    final top = s.height * 0.2;
    final path = Path()
      ..moveTo(cx - w / 2, top)
      ..lineTo(cx + w / 2, top)
      ..lineTo(cx + w / 2, top + t)
      ..lineTo(cx + web / 2, top + t)
      ..lineTo(cx + web / 2, top + h - t)
      ..lineTo(cx + w / 2, top + h - t)
      ..lineTo(cx + w / 2, top + h)
      ..lineTo(cx - w / 2, top + h)
      ..lineTo(cx - w / 2, top + h - t)
      ..lineTo(cx - web / 2, top + h - t)
      ..lineTo(cx - web / 2, top + t)
      ..lineTo(cx - w / 2, top + t)
      ..close();
    canvas.drawPath(path, _line(stroke, width: 1.6));
    _arrow(canvas, Offset(cx - w / 2 - 8, top), Offset(cx - w / 2 - 8, top + h));
    _label(canvas, 'section', Offset(cx, top + h + 14));
    _label(canvas, 'mass = ρ × A × L', Offset(cx, s.height * 0.10), color: accent);
  }

  void _pipe(Canvas canvas, Size s) {
    final cx = s.width * 0.5;
    final y0 = s.height * 0.24;
    final y1 = s.height * 0.78;
    final rOut = s.height * 0.22;
    final rIn = rOut * 0.82;
    // outer wall
    canvas.drawLine(Offset(cx - rOut, y0), Offset(cx - rOut, y1),
        _line(stroke, width: 2));
    canvas.drawLine(Offset(cx + rOut, y0), Offset(cx + rOut, y1),
        _line(stroke, width: 2));
    // inner bore
    canvas.drawLine(Offset(cx - rIn, y0), Offset(cx - rIn, y1),
        _line(accent, width: 1.4));
    canvas.drawLine(Offset(cx + rIn, y0), Offset(cx + rIn, y1),
        _line(accent, width: 1.4));
    // end caps
    canvas.drawLine(
        Offset(cx - rOut, y0), Offset(cx + rOut, y0), _line(stroke, width: 2));
    canvas.drawLine(
        Offset(cx - rOut, y1), Offset(cx + rOut, y1), _line(stroke, width: 2));
    _arrow(canvas, Offset(cx - rOut - 6, y0), Offset(cx - rIn - 6, y0));
    _label(canvas, 'wall', Offset(cx - rOut - 34, (y0 + y1) / 2));
    _label(canvas, 'bore', Offset(cx, (y0 + y1) / 2), color: accent);
    _label(canvas, 'volume / mass', Offset(cx, y1 + 14));
  }

  void _thermal(Canvas canvas, Size s) {
    final y = s.height * 0.55;
    final x0 = s.width * 0.2;
    final x1 = s.width * 0.8;
    // bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(x0, y - 14, x1, y + 14), const Radius.circular(4)),
      _line(stroke, width: 1.6),
    );
    // fixed end hatching
    for (var i = 0; i < 5; i++) {
      final x = x0 + i * 6;
      canvas.drawLine(Offset(x, y + 14), Offset(x - 6, y + 26),
          _line(stroke, width: 1));
    }
    _arrow(canvas, Offset(x1, y - 30), Offset(x1 + s.width * 0.08, y - 30),
        color: accent);
    _label(canvas, 'ΔL', Offset(x1 + s.width * 0.10, y - 42), color: accent);
    _label(canvas, 'free end', Offset(x1, y + 40));
    _label(canvas, 'α · ΔT', Offset(s.width * 0.5, s.height * 0.14),
        color: accent);
  }

  void _pressureForce(Canvas canvas, Size s) {
    final cx = s.width * 0.5;
    final yTop = s.height * 0.28;
    final w = s.width * 0.4;
    // piston / wall
    canvas.drawRect(Rect.fromLTRB(cx - w / 2, yTop, cx + w / 2, yTop + 26),
        _line(stroke, width: 1.8));
    // pressure arrows pushing down on the plate
    for (var i = -2; i <= 2; i++) {
      final x = cx + i * (w / 5);
      _arrow(canvas, Offset(x, yTop - 34), Offset(x, yTop - 6));
    }
    // resultant force
    _arrow(canvas, Offset(cx, yTop + 34), Offset(cx, yTop + 74), color: accent);
    _label(canvas, 'p (distributed)', Offset(cx, yTop - 50), color: accent);
    _label(canvas, 'F = p · A', Offset(cx, yTop + 88), color: accent);
  }

  void _spring(Canvas canvas, Size s) {
    final cx = s.width * 0.5;
    final y0 = s.height * 0.2;
    final y1 = s.height * 0.8;
    final amp = s.width * 0.1;
    final coils = 7;
    final path = Path()..moveTo(cx, y0);
    for (var i = 0; i < coils; i++) {
      final ya = y0 + (y1 - y0) * i / coils;
      final yb = y0 + (y1 - y0) * (i + 0.5) / coils;
      final yc = y0 + (y1 - y0) * (i + 1) / coils;
      path
        ..lineTo(cx + amp, yb)
        ..lineTo(cx - amp, yc);
      if (i == 0) {
        path.lineTo(cx - amp, ya + (yb - ya) / 2);
      }
    }
    canvas.drawPath(path, _line(stroke, width: 1.6));
    // plates
    canvas.drawLine(
        Offset(cx - amp * 1.6, y0), Offset(cx + amp * 1.6, y0),
        _line(stroke, width: 2));
    canvas.drawLine(
        Offset(cx - amp * 1.6, y1), Offset(cx + amp * 1.6, y1),
        _line(stroke, width: 2));
    _arrow(canvas, Offset(cx + amp * 2.2, y0), Offset(cx + amp * 2.2, y1),
        color: accent);
    _label(canvas, 'δ', Offset(cx + amp * 2.2 + 16, (y0 + y1) / 2 - 8),
        color: accent);
    _label(canvas, 'k = F / δ', Offset(cx, s.height * 0.1), color: accent);
  }

  void _machining(Canvas canvas, Size s) {
    final y = s.height * 0.56;
    final x0 = s.width * 0.16;
    final x1 = s.width * 0.7;
    // workpiece
    canvas.drawRect(Rect.fromLTRB(x0, y, x1, y + 34), _line(stroke, width: 1.6));
    // tool
    final tip = Offset(x1 - 10, y);
    final tool = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx + 26, tip.dy - 18)
      ..lineTo(tip.dx + 44, tip.dy - 18)
      ..lineTo(tip.dx + 34, tip.dy + 10)
      ..close();
    canvas.drawPath(tool, _line(accent, width: 1.6));
    // feed arrow along surface
    _arrow(canvas, Offset(x0 + 8, y - 24), Offset(x1 - 20, y - 24),
        color: accent);
    // spindle rotation
    _arcArrow(canvas, Offset(x1 + 44, y - 4), 18, 2.2);
    _label(canvas, 'feed f', Offset((x0 + x1) / 2, y - 44), color: accent);
    _label(canvas, 'cutter', Offset(tip.dx + 20, tip.dy - 34));
    _label(canvas, 'workpiece', Offset((x0 + x1) / 2, y + 50));
  }

  void _densitySample(Canvas canvas, Size s) {
    final rect = Rect.fromCenter(
        center: Offset(s.width * 0.5, s.height * 0.52),
        width: s.width * 0.44,
        height: s.height * 0.5);
    canvas.drawRect(rect, _line(stroke, width: 1.6));
    // grid texture
    final grid = _line(stroke.withValues(alpha: 0.4), width: 0.8);
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(
          Offset(rect.left + rect.width * i / 4, rect.top),
          Offset(rect.left + rect.width * i / 4, rect.bottom), grid);
    }
    _arrow(canvas, Offset(rect.right + 8, rect.top),
        Offset(rect.right + 8, rect.bottom), color: accent);
    _label(canvas, 'm', Offset(rect.center.dx, rect.center.dy - 8),
        color: accent);
    _label(canvas, 'V', Offset(rect.right + 30, rect.center.dy - 8),
        color: accent);
    _label(canvas, 'ρ = m / V', Offset(s.width * 0.5, s.height * 0.12),
        color: accent);
  }

  void _pump(Canvas canvas, Size s) {
    final cx = s.width * 0.42;
    final cy = s.height * 0.55;
    final r = s.height * 0.22;
    canvas.drawCircle(Offset(cx, cy), r, _line(stroke, width: 1.8));
    // impeller blades
    for (var i = 0; i < 4; i++) {
      final a = 2 * _pi * i / 4;
      canvas.drawLine(
          Offset(cx, cy),
          Offset(cx + r * 0.85 * math.cos(a), cy + r * 0.85 * math.sin(a)),
          _line(stroke, width: 1.2));
    }
    canvas.drawCircle(Offset(cx, cy), r * 0.16, _fill(accent));
    // inlet (axial, left) and outlet (discharge, top)
    canvas.drawLine(Offset(cx - r - s.width * 0.14, cy), Offset(cx - r, cy),
        _line(accent, width: 1.6));
    _arrow(canvas, Offset(cx - r - s.width * 0.16, cy),
        Offset(cx - r - 4, cy), color: accent);
    canvas.drawLine(Offset(cx, cy - r), Offset(cx, cy - r - s.height * 0.18),
        _line(accent, width: 1.6));
    _arrow(canvas, Offset(cx, cy - r - 4),
        Offset(cx, cy - r - s.height * 0.2), color: accent);
    _label(canvas, 'Q in', Offset(cx - r - s.width * 0.16, cy - 16),
        color: accent);
    _label(canvas, 'H (head)', Offset(cx + 18, cy - r - s.height * 0.14),
        color: accent);
    _label(canvas, 'pump', Offset(cx, cy + r + 16));
  }

  void _fit(Canvas canvas, Size s) {
    final y = s.height * 0.5;
    // shaft (inner) and hole (outer) side by side, exaggerated clearance
    final shaft = Rect.fromCenter(
        center: Offset(s.width * 0.34, y), width: s.width * 0.2, height: 54);
    final bore = Rect.fromCenter(
        center: Offset(s.width * 0.66, y), width: s.width * 0.26, height: 74);
    canvas.drawRect(bore, _line(stroke, width: 1.6));
    canvas.drawRect(shaft, _line(accent, width: 1.6));
    // clearance gap callout
    _arrow(canvas,
        Offset(shaft.right + 2, shaft.top),
        Offset(bore.left - 2, bore.top), color: accent);
    _label(canvas, 'clearance', Offset(s.width * 0.5, s.height * 0.16),
        color: accent);
    _label(canvas, 'shaft Ø', Offset(shaft.center.dx, y + 46), color: accent);
    _label(canvas, 'hole Ø', Offset(bore.center.dx, y + 56));
    _label(canvas, 'fit = hole − shaft', Offset(s.width * 0.5, s.height * 0.86));
  }

  void _weld(Canvas canvas, Size s) {
    final y = s.height * 0.56;
    // two plates butted, V groove, electrode
    canvas.drawRect(
        Rect.fromLTWH(s.width * 0.16, y, s.width * 0.3, 26),
        _line(stroke, width: 1.6));
    canvas.drawRect(
        Rect.fromLTWH(s.width * 0.54, y, s.width * 0.3, 26),
        _line(stroke, width: 1.6));
    // groove
    final groove = Path()
      ..moveTo(s.width * 0.46, y)
      ..lineTo(s.width * 0.5, y + 26)
      ..lineTo(s.width * 0.54, y);
    canvas.drawPath(groove, _line(accent, width: 1.4));
    // electrode
    final tip = Offset(s.width * 0.5, y - 6);
    canvas.drawLine(tip, Offset(s.width * 0.6, y - 54), _line(stroke, width: 3));
    // arc
    canvas.drawCircle(tip, 5, _fill(accent));
    for (var i = 0; i < 5; i++) {
      final a = -_pi / 2 + (i - 2) * 0.5;
      canvas.drawLine(tip,
          Offset(tip.dx + 12 * math.cos(a), tip.dy + 12 * math.sin(a)),
          _line(accent, width: 1));
    }
    _label(canvas, 'electrode', Offset(s.width * 0.64, y - 66));
    _label(canvas, 'joint', Offset(s.width * 0.5, y + 44), color: accent);
    _label(canvas, 'cost = labor + consumable',
        Offset(s.width * 0.5, s.height * 0.14), color: accent);
  }
}
