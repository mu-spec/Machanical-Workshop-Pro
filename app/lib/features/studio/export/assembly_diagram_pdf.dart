/// Dimensioned assembly diagram PDF (Phase 09 §18).
///
/// An EDUCATIONAL diagram of the saved assembly in its initial
/// configuration — circles as regular polygons, belts as their genuine
/// tangent lines, dimensions and constraint legend in millimetres.
/// It is explicitly not a manufacturing drawing: no tolerances, no
/// GD&T, no title-block certification, and the page says so.
///
/// Geometry is projected from world metres to page points by one fitted
/// scale, so relative positions and sizes are true at that scale.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../../workshop/export/text_pdf.dart';

import '../domain/assembly_dto.dart';
import '../domain/belt_kinematics.dart';
import '../domain/component_geometry.dart';
import '../domain/linkage_kinematics.dart';
import '../domain/studio_types.dart';

/// Builds the single-page diagram PDF bytes.
Uint8List buildAssemblyDiagramPdf(MechanicalAssembly assembly) {
  const double left = 56;
  const double top = 64;
  const double contentW = kA4WidthPt - 112;
  const double bottomLimit = kA4HeightPt - 56;

  final PdfTextPage page = PdfTextPage();
  double y = top;

  void line(String text,
      {double size = 10, bool bold = false, double gap = 14}) {
    for (final String l in wrapText(text, contentW, size, bold: bold)) {
      if (y > bottomLimit) return;
      page.text(PdfTextElement(
        x: left,
        y: y,
        text: l,
        size: size,
        bold: bold,
      ));
      y += gap;
    }
  }

  line('ASSEMBLY DIAGRAM — ${assembly.name}', size: 15, bold: true, gap: 20);
  line(
      'Educational assembly diagram of the saved configuration in its '
      'initial pose. Dimensions in millimetres. NOT a manufacturing '
      'drawing: no tolerances, fits, GD&T or certification are implied, '
      'and STEP export remains unavailable without a validated CAD '
      'B-rep engine.',
      size: 9,
      gap: 13);
  y += 6;
  page.rule(PdfRuleElement(
      x1: left, y1: y, x2: left + contentW, y2: y, gray: 0.7));
  y += 14;

  // ── Drawing area ────────────────────────────────────────────────────
  const double drawH = 300;
  const double drawTop = 78 + 13 * 5;
  final double drawW = contentW;
  final double areaX = left;
  final double areaY = drawTop;

  if (assembly.components.isEmpty) {
    line('No components — nothing to draw.', size: 10);
  } else {
    // Fit bounds (include belt pulleys and linkage extents).
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final StudioComponent c in assembly.components) {
      if (c.kind == StudioComponentKind.belt) continue;
      final double r = boundingRadiusM(c);
      minX = math.min(minX, c.xM - r);
      maxX = math.max(maxX, c.xM + r);
      minY = math.min(minY, c.yM - r);
      maxY = math.max(maxY, c.yM + r);
    }
    if (!minX.isFinite) {
      minX = -0.1;
      maxX = 0.1;
      minY = -0.1;
      maxY = 0.1;
    }
    if (maxY - minY < 1e-6) {
      minY -= 0.05;
      maxY += 0.05;
    }
    if (maxX - minX < 1e-6) {
      minX -= 0.05;
      maxX += 0.05;
    }
    final double spanX = maxX - minX;
    final double spanY = maxY - minY;
    final double scale = math.min(drawW / spanX, drawH / spanY) * 0.9;
    final double offX = areaX + (drawW - spanX * scale) / 2;
    final double offY = areaY + (drawH - spanY * scale) / 2;

    double sx(double wx) => offX + (wx - minX) * scale;
    double sy(double wy) => offY + (maxY - wy) * scale;

    // Frame.
    page.box(PdfBoxElement(
      x: areaX,
      y: areaY,
      width: drawW,
      height: drawH,
      filled: false,
      gray: 1,
      strokeGray: 0.8,
    ));

    // Constraint lines between connected component centres.
    for (final StudioConstraint c in assembly.constraints) {
      if (c.toComponentId == kStudioGroundId) continue;
      final StudioComponent? a = assembly.componentById(c.fromComponentId);
      final StudioComponent? b = assembly.componentById(c.toComponentId);
      if (a == null || b == null) continue;
      if (a.kind == StudioComponentKind.belt ||
          b.kind == StudioComponentKind.belt) {
        continue; // belts drawn as tangents below
      }
      page.rule(PdfRuleElement(
        x1: sx(a.xM),
        y1: sy(a.yM),
        x2: sx(b.xM),
        y2: sy(b.yM),
        widthPt: 0.5,
        gray: 0.75,
      ));
    }

    // Belts: genuine tangent lines between pitch circles.
    for (final StudioComponent c in assembly.components) {
      if (c.kind != StudioComponentKind.belt) continue;
      final StudioComponent? p1 = _beltPulley(assembly, c.id, 'endA');
      final StudioComponent? p2 = _beltPulley(assembly, c.id, 'endB');
      if (p1 == null || p2 == null) continue;
      final BeltArrangement arr = c.dims.arrangement == null
          ? BeltArrangement.open
          : BeltArrangement.tryParse(c.dims.arrangement!) ??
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
      if (path == null) continue;
      page.rule(PdfRuleElement(
          x1: sx(path.tangentA.driverX),
          y1: sy(path.tangentA.driverY),
          x2: sx(path.tangentA.drivenX),
          y2: sy(path.tangentA.drivenY),
          widthPt: 0.8,
          gray: 0.55));
      page.rule(PdfRuleElement(
          x1: sx(path.tangentB.driverX),
          y1: sy(path.tangentB.driverY),
          x2: sx(path.tangentB.drivenX),
          y2: sy(path.tangentB.drivenY),
          widthPt: 0.8,
          gray: 0.55));
    }

    // Components as regular polygons (circle approximation) + centre
    // cross + label. Linkage drawn as its four links.
    for (final StudioComponent c in assembly.components) {
      if (c.kind == StudioComponentKind.belt) continue;
      if (c.kind == StudioComponentKind.linkage) {
        _drawLinkage(page, c, sx, sy, scale);
        continue;
      }
      final double r = math.max(boundingRadiusM(c), 0.004) * scale;
      _drawCircle(page, sx(c.xM), sy(c.yM), r,
          gray: c.kind == StudioComponentKind.gear ? 0.2 : 0.35);
      // Centre cross (axis mark).
      page.rule(PdfRuleElement(
          x1: sx(c.xM) - 4, y1: sy(c.yM), x2: sx(c.xM) + 4, y2: sy(c.yM),
          widthPt: 0.5, gray: 0.4));
      page.rule(PdfRuleElement(
          x1: sx(c.xM), y1: sy(c.yM) - 4, x2: sx(c.xM), y2: sy(c.yM) + 4,
          widthPt: 0.5, gray: 0.4));
      final String label =
          '${c.name} (${(boundingRadiusM(c) * 2000).toStringAsFixed(1)} mm⌀)';
      page.text(PdfTextElement(
        x: sx(c.xM),
        y: sy(c.yM) + r + 3,
        text: label,
        size: 7,
        align: 'center',
        gray: 0.3,
      ));
    }

    // Scale bar + note.
    final double barM = _niceBar(spanX);
    final double barPt = barM * scale;
    final double barY = areaY + drawH - 14;
    page.rule(PdfRuleElement(
        x1: areaX + 12,
        y1: barY,
        x2: areaX + 12 + barPt,
        y2: barY,
        widthPt: 1.4,
        gray: 0.2));
    page.text(PdfTextElement(
      x: areaX + 12,
      y: barY + 3,
      text: '${(barM * 1000).toStringAsFixed(0)} mm',
      size: 7,
      gray: 0.3,
    ));
    page.text(PdfTextElement(
      x: areaX + drawW - 12,
      y: areaY + drawH - 14,
      text: 'scale ${'${(scale * 1000).toStringAsFixed(1)} pt/m'}',
      size: 7,
      align: 'right',
      gray: 0.4,
    ));
  }

  // ── Constraint legend ──────────────────────────────────────────────
  y = math.max(y, areaY + drawH + 16);
  line('Connections', size: 11, bold: true, gap: 15);
  if (assembly.constraints.isEmpty) {
    line('No connections yet.', size: 9, gap: 12);
  } else {
    for (final StudioConstraint c in assembly.constraints) {
      final StudioComponent? a = assembly.componentById(c.fromComponentId);
      final String toName = c.toComponentId == kStudioGroundId
          ? 'world (ground)'
          : (assembly.componentById(c.toComponentId)?.name ??
              c.toComponentId);
      line('· ${c.kind.label}: ${a?.name ?? c.fromComponentId} → $toName',
          size: 9,
          gap: 12);
    }
  }

  y += 4;
  line(
      'Generated by Mechanical Workshop Pro from assembly revision '
      '${assembly.revision} (engine ${assembly.engineVersion}). '
      'Schematic component outlines: gear teeth are indicative, not '
      'validated involute geometry.',
      size: 8,
      gap: 11);

  return buildTextPdf(PdfTextDocument(
    pages: <PdfTextPage>[page],
    title: 'Assembly diagram — ${assembly.name}',
  ));
}

void _drawCircle(PdfTextPage page, double cx, double cy, double r,
    {required double gray}) {
  const int segments = 28;
  for (int i = 0; i < segments; i++) {
    final double a0 = 2 * math.pi * i / segments;
    final double a1 = 2 * math.pi * (i + 1) / segments;
    page.rule(PdfRuleElement(
      x1: cx + r * math.cos(a0),
      y1: cy + r * math.sin(a0),
      x2: cx + r * math.cos(a1),
      y2: cy + r * math.sin(a1),
      widthPt: 0.7,
      gray: gray,
    ));
  }
}

void _drawLinkage(PdfTextPage page, StudioComponent c,
    double Function(double) sx, double Function(double) sy, double scale) {
  final double d = c.dims.groundM!;
  final LinkagePose pose = solveLinkage(
    crankM: c.dims.crankM!, couplerM: c.dims.couplerM!,
    rockerM: c.dims.rockerM!, groundM: d,
    theta: c.dims.crankAngle0 ?? 0, branch: c.dims.branch ?? 1,
  );
  if (!pose.reachable) {
    page.text(PdfTextElement(x: sx(c.xM), y: sy(c.yM),
      text: '${c.name}: initial pose unreachable', size: 7));
    return;
  }
  final double ax = pose.crankJointX;
  final double ay = pose.crankJointY;
  final double bx = pose.rockerJointX;
  final double by = pose.rockerJointY;
  final double cosR = math.cos(c.rotationRad);
  final double sinR = math.sin(c.rotationRad);
  (double, double) world(double px, double py) =>
      (c.xM + px * cosR - py * sinR, c.yM + px * sinR + py * cosR);
  final (double p0x, double p0y) = world(0, 0);
  final (double p1x, double p1y) = world(ax, ay);
  final (double p2x, double p2y) = world(bx, by);
  final (double p3x, double p3y) = world(d, 0);
  void link(double x1, double y1, double x2, double y2) {
    page.rule(PdfRuleElement(
      x1: sx(x1),
      y1: sy(y1),
      x2: sx(x2),
      y2: sy(y2),
      widthPt: 1.2,
      gray: 0.25,
    ));
  }

  link(p0x, p0y, p1x, p1y); // crank
  link(p1x, p1y, p2x, p2y); // coupler
  link(p2x, p2y, p3x, p3y); // rocker
  link(p0x, p0y, p3x, p3y); // ground
  for (final (double jx, double jy)
      in <(double, double)>[(p0x, p0y), (p1x, p1y), (p2x, p2y), (p3x, p3y)]) {
    _drawCircle(page, sx(jx), sy(jy), 3, gray: 0.2);
  }
  page.text(PdfTextElement(
    x: sx(p0x),
    y: sy(p0y) + 8,
    text: c.name,
    size: 7,
    align: 'center',
    gray: 0.3,
  ));
}

double _niceBar(double spanM) {
  final double raw = spanM / 5;
  final double mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final double norm = raw / mag;
  final double step = norm < 1.5 ? 1 : norm < 3.5 ? 2 : norm < 7.5 ? 5 : 10;
  return step * mag;
}

StudioComponent? _beltPulley(
    MechanicalAssembly assembly, String beltId, String end) {
  for (final StudioConstraint c in assembly.constraints) {
    if (c.kind == StudioConstraintKind.belt &&
        c.fromComponentId == beltId &&
        c.fromPortId == end) {
      return assembly.componentById(c.toComponentId);
    }
  }
  return null;
}
