/// Actual-geometry painter for the m71 studio canvas (Phase 09 §14).
///
/// Draws the real component outlines from persisted dimensions — gear
/// pitch/tooth marks, bearing bores, pulley grooves, genuine belt
/// tangent paths, linkage links at the CURRENT solved pose, motor drive
/// arrows at the current angle — over a world-accurate grid. No
/// decorative icons replace geometry here.
///
/// The painter is a pure function of (document, viewport, frame):
/// simulation time only changes the frame it is handed.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../application/studio_controller.dart';
import '../domain/assembly_dto.dart';
import '../domain/belt_kinematics.dart';
import '../domain/component_geometry.dart';
import '../domain/kinematics_engine.dart';
import '../domain/linkage_kinematics.dart';
import '../domain/studio_types.dart';

class AssemblyPainter extends CustomPainter {
  AssemblyPainter({
    required this.controller,
    required this.frame,
  }) : super(repaint: controller);

  final StudioController controller;
  final MotionFrame frame;

  static const Color gridMinor = Color(0x140A1930);
  static const Color gridMajor = Color(0x2E0A1930);
  static const Color ink = Color(0xFF12233D);
  static const Color inkSoft = Color(0xFF55677F);
  static const Color selectedBlue = Color(0xFF0667C3);
  static const Color constraintGray = Color(0x9955677F);
  static const Color beltBrown = Color(0xFF8A5320);

  @override
  void paint(Canvas canvas, Size size) {
    final StudioViewport vp = controller.viewport;
    _paintSize = size;

    // Canvas ground.
    final Paint bg = Paint()..color = const Color(0xFFF9FAFD);
    canvas.drawRect(Offset.zero & size, bg);

    if (controller.gridOn) _paintGrid(canvas, size, vp);

    // Constraints first (under components): centre-to-centre links.
    _paintConstraints(canvas, vp);

    // Belts (under pulley bodies so the rim covers the tangent ends).
    for (final StudioComponent c in controller.assembly.components) {
      if (c.kind == StudioComponentKind.belt) {
        _paintBelt(canvas, vp, c);
      }
    }

    for (final StudioComponent c in controller.assembly.components) {
      if (c.kind == StudioComponentKind.belt) continue;
      _paintComponent(canvas, vp, c, size);
    }

    // Selection overlay: ring, ports, dimension label.
    final StudioComponent? sel = controller.selected;
    if (sel != null && sel.kind != StudioComponentKind.belt) {
      _paintSelection(canvas, vp, sel, size);
    }
  }

  Offset _s(StudioViewport vp, double wx, double wy, Size size) =>
      Offset(size.width / 2 + (wx - vp.centreX) * vp.scale,
          size.height / 2 - (wy - vp.centreY) * vp.scale);

  double _r(StudioViewport vp, double metres) => metres * vp.scale;

  void _paintGrid(Canvas canvas, Size size, StudioViewport vp) {
    // Choose a grid step that stays ≥ 14 px on screen, in multiples of
    // the snap step so grid and snap always agree.
    double step = controller.snapSpacingM;
    while (step * vp.scale < 14) {
      step *= (step == 0.001 || step == 0.005 || step == 0.010)
          ? (step == 0.001
              ? 5.0
              : step == 0.005
                  ? 2.0
                  : 2.5)
          : 2.0;
      if (step > 1) break;
    }
    // Normalise to 1/2/5 progression.
    final double mag = math.pow(10, (math.log(step) / math.ln10).floor()).toDouble();
    double norm = step / mag;
    norm = norm < 1.5 ? 1 : norm < 3.5 ? 2 : norm < 7.5 ? 5 : 10;
    step = norm * mag;

    final double left = vp.centreX - (size.width / 2) / vp.scale;
    final double right = vp.centreX + (size.width / 2) / vp.scale;
    final double bottom = vp.centreY - (size.height / 2) / vp.scale;
    final double top = vp.centreY + (size.height / 2) / vp.scale;

    final Paint minor = Paint()
      ..color = gridMinor
      ..strokeWidth = 1;
    final Paint major = Paint()
      ..color = gridMajor
      ..strokeWidth = 1;

    int i = (left / step).floor();
    for (; i * step <= right; i++) {
      final double x = i * step;
      final Offset a = _s(vp, x, bottom, size);
      final Offset b = _s(vp, x, top, size);
      canvas.drawLine(a, b, i % 5 == 0 ? major : minor);
    }
    int j = (bottom / step).floor();
    for (; j * step <= top; j++) {
      final double y = j * step;
      final Offset a = _s(vp, left, y, size);
      final Offset b = _s(vp, right, y, size);
      canvas.drawLine(a, b, j % 5 == 0 ? major : minor);
    }

    // Origin marker.
    final Offset o = _s(vp, 0, 0, size);
    final Paint axis = Paint()
      ..color = const Color(0x550A1930)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(o.dx - 10, o.dy), Offset(o.dx + 10, o.dy), axis);
    canvas.drawLine(Offset(o.dx, o.dy - 10), Offset(o.dx, o.dy + 10), axis);
  }

  void _paintConstraints(Canvas canvas, StudioViewport vp) {
    final Paint p = Paint()
      ..color = constraintGray
      ..strokeWidth = 1.4;
    for (final StudioConstraint c in controller.assembly.constraints) {
      if (c.toComponentId == kStudioGroundId) continue;
      final StudioComponent? a =
          controller.assembly.componentById(c.fromComponentId);
      final StudioComponent? b =
          controller.assembly.componentById(c.toComponentId);
      if (a == null || b == null) continue;
      if (a.kind == StudioComponentKind.belt || b.kind == StudioComponentKind.belt) {
        continue;
      }
      // Coupling style: gear meshes dashed, rigid links solid.
      final bool dashed = c.kind == StudioConstraintKind.gearMesh;
      final Offset fa = _s(vp, a.xM, a.yM, _paintSize!);
      final Offset fb = _s(vp, b.xM, b.yM, _paintSize!);
      if (dashed) {
        _dashedLine(canvas, fa, fb, p);
      } else {
        canvas.drawLine(fa, fb, p);
      }
    }
  }

  Size? _paintSize;

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint p) {
    final double len = (b - a).distance;
    if (len < 1) return;
    const double dash = 6;
    const double gap = 4;
    final Offset dir = (b - a) / len;
    double t = 0;
    while (t < len) {
      final Offset s = a + dir * t;
      final Offset e = a + dir * math.min(t + dash, len);
      canvas.drawLine(s, e, p);
      t += dash + gap;
    }
  }

  void _paintBelt(Canvas canvas, StudioViewport vp, StudioComponent belt) {
    final StudioComponent? p1 =
        _beltPulley(belt.id, 'endA');
    final StudioComponent? p2 =
        _beltPulley(belt.id, 'endB');
    if (p1 == null || p2 == null) return; // free ends draw nothing
    final BeltArrangement arr = belt.dims.arrangement == null
        ? BeltArrangement.open
        : BeltArrangement.tryParse(belt.dims.arrangement!) ??
            BeltArrangement.open;
    final BeltPath? path = beltPath(
      driverX: p1.xM,
      driverY: p1.yM,
      driverRadiusM: pulleyRadiusM(p1),
      drivenX: p2.xM,
      drivenY: p2.yM,
      drivenRadiusM: pulleyRadiusM(p2),
      arrangement: arr,
    );
    if (path == null) return;
    final Paint p = Paint()
      ..color = beltBrown
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final Path poly = Path()
      ..moveTo(_s(vp, path.tangentA.driverX, path.tangentA.driverY, _paintSize!).dx,
          _s(vp, path.tangentA.driverX, path.tangentA.driverY, _paintSize!).dy)
      ..lineTo(_s(vp, path.tangentA.drivenX, path.tangentA.drivenY, _paintSize!).dx,
          _s(vp, path.tangentA.drivenX, path.tangentA.drivenY, _paintSize!).dy)
      ..lineTo(_s(vp, path.tangentB.drivenX, path.tangentB.drivenY, _paintSize!).dx,
          _s(vp, path.tangentB.drivenX, path.tangentB.drivenY, _paintSize!).dy)
      ..lineTo(_s(vp, path.tangentB.driverX, path.tangentB.driverY, _paintSize!).dx,
          _s(vp, path.tangentB.driverX, path.tangentB.driverY, _paintSize!).dy)
      ..close();
    canvas.drawPath(poly, p);
  }

  StudioComponent? _beltPulley(String beltId, String end) {
    for (final StudioConstraint c in controller.assembly.constraints) {
      if (c.kind == StudioConstraintKind.belt &&
          c.fromComponentId == beltId &&
          c.fromPortId == end) {
        return controller.assembly.componentById(c.toComponentId);
      }
    }
    return null;
  }

  void _paintComponent(
      Canvas canvas, StudioViewport vp, StudioComponent c, Size size) {
    final double angle = frame.angles[c.id] ?? c.rotationRad;
    final Offset ctr = _s(vp, c.xM, c.yM, size);
    final bool isSel = c.id == controller.selectedId;

    final Paint stroke = Paint()
      ..color = isSel ? selectedBlue : ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSel ? 2.2 : 1.6;
    final Paint fill = Paint()
      ..color = isSel ? const Color(0x220667C3) : const Color(0xFFFFFFFF)
      ..style = PaintingStyle.fill;

    switch (c.kind) {
      case StudioComponentKind.gear:
        final double rOut = _r(vp, gearOuterRadiusM(c));
        final double rPitch = _r(vp, pitchRadiusM(c));
        final double rBore =
            _r(vp, math.max((c.dims.boreM ?? 0.004) / 2, 0.0015));
        canvas.drawCircle(ctr, rOut, fill);
        canvas.drawCircle(ctr, rOut, stroke);
        canvas.drawCircle(ctr, rPitch, stroke..strokeWidth = 1.0);
        // Tooth marks: one radial tick per tooth, rotated by angle.
        final int z = c.dims.teeth ?? 0;
        final Paint tick = Paint()
          ..color = isSel ? selectedBlue : ink
          ..strokeWidth = 1.4;
        for (int i = 0; i < z && z <= 120; i++) {
          final double a = angle + 2 * math.pi * i / z;
          final Offset a0 = Offset(ctr.dx + rPitch * math.cos(a),
              ctr.dy - rPitch * math.sin(a));
          final Offset a1 = Offset(ctr.dx + rOut * math.cos(a),
              ctr.dy - rOut * math.sin(a));
          canvas.drawLine(a0, a1, tick);
        }
        canvas.drawCircle(ctr, rBore, stroke..strokeWidth = 1.2);
        break;
      case StudioComponentKind.shaft:
        final double r = _r(vp, math.max((c.dims.diameterM ?? 0.01) / 2, 0.003));
        canvas.drawCircle(ctr, r, fill);
        canvas.drawCircle(ctr, r, stroke);
        _axisCross(canvas, ctr, r);
        break;
      case StudioComponentKind.bearing:
        final double rOuter = _r(vp, math.max((c.dims.outerM ?? 0.03) / 2, 0.004));
        final double rBore = _r(vp, math.max((c.dims.boreM ?? 0.012) / 2, 0.002));
        canvas.drawCircle(ctr, rOuter, fill);
        canvas.drawCircle(ctr, rOuter, stroke);
        canvas.drawCircle(ctr, rBore, stroke..strokeWidth = 1.4);
        // Inner race ring for the classic bearing look.
        final double rRace = rBore + (rOuter - rBore) * 0.45;
        canvas.drawCircle(ctr, rRace, stroke..strokeWidth = 1.0);
        break;
      case StudioComponentKind.pulley:
        final double r = _r(vp, math.max(pulleyRadiusM(c), 0.003));
        final double rGroove = r * 0.82;
        canvas.drawCircle(ctr, r, fill);
        canvas.drawCircle(ctr, r, stroke);
        canvas.drawCircle(ctr, rGroove, stroke..strokeWidth = 1.0);
        _axisCross(canvas, ctr, r * 0.35);
        break;
      case StudioComponentKind.motor:
        final double r = _r(vp, math.max((c.dims.bodyDiameterM ?? 0.07) / 2, 0.01));
        canvas.drawCircle(ctr, r, fill);
        canvas.drawCircle(ctr, r, stroke);
        // Drive arrow arc — rotates with the shaft angle.
        final Rect arcRect = Rect.fromCircle(center: ctr, radius: r * 0.62);
        final Paint arrow = Paint()
          ..color = isSel ? selectedBlue : const Color(0xFF0667C3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        final double start = -angle;
        canvas.drawArc(arcRect, start, math.pi * 1.4, false, arrow);
        final double tipA = start + math.pi * 1.4;
        final Offset tip = Offset(
            ctr.dx + r * 0.62 * math.cos(tipA),
            ctr.dy - r * 0.62 * math.sin(tipA));
        _arrowHead(canvas, tip, tipA + math.pi / 2, arrow);
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: 'M',
            style: TextStyle(
              color: isSel ? selectedBlue : ink,
              fontSize: math.max(10, r * 0.5),
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, ctr - Offset(tp.width / 2, tp.height / 2));
        break;
      case StudioComponentKind.linkage:
        _paintLinkage(canvas, vp, c, size, isSel);
        return;
      case StudioComponentKind.belt:
        return;
    }

    // Name label when zoomed in enough (clutter guard).
    if (_r(vp, boundingRadiusM(c)) > 26) {
      _label(canvas, ctr, c.name,
          yOff: _r(vp, boundingRadiusM(c)) + 12,
          color: isSel ? selectedBlue : inkSoft,
          bold: isSel);
    }
  }

  void _paintLinkage(
      Canvas canvas, StudioViewport vp, StudioComponent c, Size size, bool isSel) {
    final double a = c.dims.crankM ?? 0.04;
    final double b = c.dims.couplerM ?? 0.08;
    final double cc = c.dims.rockerM ?? 0.06;
    final double d = c.dims.groundM ?? 0.09;
    final LinkagePose pose = frame.linkagePoses[c.id] ?? solveLinkage(
      crankM: a, couplerM: b, rockerM: cc, groundM: d,
      theta: c.dims.crankAngle0 ?? 0, branch: c.dims.branch ?? 1,
    );
    final double ax = pose.crankJointX;
    final double ay = pose.crankJointY;
    final double bx = pose.rockerJointX;
    final double by = pose.rockerJointY;

    (double, double) world(double px, double py) {
      final double cosR = math.cos(c.rotationRad);
      final double sinR = math.sin(c.rotationRad);
      return (c.xM + px * cosR - py * sinR, c.yM + px * sinR + py * cosR);
    }

    final (double p0x, double p0y) = world(0, 0);
    final (double p1x, double p1y) = world(ax, ay);
    final (double p2x, double p2y) = world(bx, by);
    final (double p3x, double p3y) = world(d, 0);

    final Paint link = Paint()
      ..color = isSel ? selectedBlue : ink
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    void seg(double x1, double y1, double x2, double y2) {
      canvas.drawLine(_s(vp, x1, y1, size), _s(vp, x2, y2, size), link);
    }

    seg(p0x, p0y, p1x, p1y); // crank
    if (pose.reachable) {
      seg(p1x, p1y, p2x, p2y); // coupler
      seg(p2x, p2y, p3x, p3y); // rocker
    }
    // Ground frame: hatched base line.
    final Paint ground = Paint()
      ..color = isSel ? selectedBlue : inkSoft
      ..strokeWidth = 1.4;
    seg(p0x, p0y, p3x, p3y);

    for (final (double jx, double jy)
        in <(double, double)>[(p0x, p0y), (p1x, p1y), if (pose.reachable) (p2x, p2y), (p3x, p3y)]) {
      final Offset o = _s(vp, jx, jy, size);
      canvas.drawCircle(o, 4.5, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(o, 4.5, ground);
    }
    if (_r(vp, math.max(a + b, d + cc)) > 30) {
      _label(canvas, _s(vp, p1x, p1y, size), 'K',
          yOff: -14, color: inkSoft);
      if (pose.reachable) {
        _label(canvas, _s(vp, p2x, p2y, size), 'R',
            yOff: -14, color: inkSoft);
      }
    }
  }

  void _axisCross(Canvas canvas, Offset ctr, double r) {
    final Paint p = Paint()
      ..color = const Color(0x660A1930)
      ..strokeWidth = 1;
    canvas.drawLine(
        Offset(ctr.dx - r, ctr.dy), Offset(ctr.dx + r, ctr.dy), p);
    canvas.drawLine(
        Offset(ctr.dx, ctr.dy - r), Offset(ctr.dx, ctr.dy + r), p);
  }

  void _arrowHead(Canvas canvas, Offset tip, double dirAngle, Paint p) {
    final double spread = 0.5;
    final Offset left = Offset(
        tip.dx - 7 * math.cos(dirAngle - spread),
        tip.dy + 7 * math.sin(dirAngle - spread));
    final Offset right = Offset(
        tip.dx - 7 * math.cos(dirAngle + spread),
        tip.dy + 7 * math.sin(dirAngle + spread));
    final Path head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(right.dx, right.dy);
    canvas.drawPath(head, p);
  }

  void _paintSelection(
      Canvas canvas, StudioViewport vp, StudioComponent c, Size size) {
    final double r = math.max(_r(vp, boundingRadiusM(c)), 14.0);
    final Offset ctr = _s(vp, c.xM, c.yM, size);
    final Paint ring = Paint()
      ..color = selectedBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(ctr, r + 6, ring);

    // Port dots (connection points) of the selected component.
    final Paint port = Paint()..color = selectedBlue;
    for (final StudioPort p in portsOf(c)) {
      final Offset o = _s(vp, p.xM, p.yM, size);
      canvas.drawCircle(o, 4, port);
      canvas.drawCircle(o, 4, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(o, 4, port);
    }

    // Dimension label under the component.
    final String dims = dimensionLabel(c);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '${c.name} · $dims',
        style: const TextStyle(
          color: selectedBlue,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    double lx = ctr.dx - tp.width / 2;
    double ly = ctr.dy + r + 14;
    lx = lx.clamp(4, math.max(4, size.width - tp.width - 4));
    ly = math.min(ly, size.height - tp.height - 4);
    // Backing plate for readability.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(lx - 4, ly - 2, tp.width + 8, tp.height + 4),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xEEFFFFFF),
    );
    tp.paint(canvas, Offset(lx, ly));
  }

  void _label(Canvas canvas, Offset ctr, String text,
      {required double yOff, required Color color, bool bold = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(ctr.dx - tp.width / 2, ctr.dy + yOff));
  }

  @override
  bool shouldRepaint(covariant AssemblyPainter oldDelegate) =>
      oldDelegate.frame.time != frame.time ||
      oldDelegate.controller != controller;
}
