/// Independent feasibility validation for cut plans.
///
/// This code shares nothing with the solvers: it re-derives every check
/// from the geometry in the plan and the job input, so a solver bug
/// cannot self-certify. Run it on every result before display, save or
/// export — the screens only ever show validated plans.
///
/// Checks: quantity accounting, stock containment, pairwise non-overlap
/// with kerf separation, trim bands, rotation and grain rules, offcut
/// sanity, guillotine sequence feasibility, material conservation and
/// metric denominators.
library;

import 'dart:math' as math;

import 'cut_types.dart';
import 'polygon_ops.dart';

class ValidationReport {
  const ValidationReport({required this.errors, required this.conservationError});

  final List<String> errors;
  final double conservationError;
  bool get ok => errors.isEmpty;
}

ValidationReport validatePlan(CutJobInput input, CutPlanResult plan) {
  final List<String> errors = <String>[];
  final CutConstraints c = input.constraints;

  if (plan.mode != input.mode) {
    errors.add('Plan mode does not match the job mode.');
    return ValidationReport(errors: errors, conservationError: 0);
  }

  final Map<String, PieceSpec> byId = <String, PieceSpec>{
    for (final PieceSpec p in input.pieces) p.id: p,
  };
  final Map<String, StockSpec> stocks = <String, StockSpec>{
    for (final StockSpec s in input.stocks) s.id: s,
  };

  // ── quantities ───────────────────────────────────────────────────────
  final Map<String, int> placedCount = <String, int>{};
  for (final PiecePlacement pl in plan.placements) {
    if (!byId.containsKey(pl.pieceId)) {
      errors.add('Placement references unknown piece ${pl.pieceId}.');
      continue;
    }
    placedCount[pl.pieceId] = (placedCount[pl.pieceId] ?? 0) + 1;
  }
  final Map<String, int> missingCount = <String, int>{};
  for (final UnplacedPiece u in plan.unplaced) {
    if (!byId.containsKey(u.pieceId)) {
      errors.add('Unplaced entry references unknown piece ${u.pieceId}.');
      continue;
    }
    if (u.missingQty <= 0) {
      errors.add('Unplaced entry for ${u.label} has non-positive quantity.');
    }
    missingCount[u.pieceId] = (missingCount[u.pieceId] ?? 0) + u.missingQty;
  }
  for (final PieceSpec p in input.pieces) {
    final int placedN = placedCount[p.id] ?? 0;
    final int missing = missingCount[p.id] ?? 0;
    if (placedN > p.quantity) {
      errors.add(
          'Piece ${p.label}: $placedN placed exceeds requested ${p.quantity}.');
    }
    if (placedN + missing != p.quantity) {
      errors.add(
          'Piece ${p.label}: placed ($placedN) + unplaced ($missing) != '
          'requested (${p.quantity}).');
    }
  }
  final bool completeExpected = input.pieces
      .every((PieceSpec p) => (placedCount[p.id] ?? 0) == p.quantity);
  if (plan.complete != completeExpected) {
    errors.add('complete flag disagrees with the actual placements.');
  }

  // ── per-mode geometry ────────────────────────────────────────────────
  if (plan.mode == CutMode.cut1d) {
    _validate1d(input, plan, errors, stocks, byId, placedCount);
  } else if (plan.mode == CutMode.cutPolygon) {
    _validatePolygon(input, plan, errors, stocks, byId);
  } else {
    _validate2d(input, plan, errors, stocks, byId);
  }

  // ── offcut sanity ────────────────────────────────────────────────────
  for (final OffcutRecord o in plan.offcuts) {
    if (plan.mode == CutMode.cut1d) {
      if (o.wM < c.minOffcutM - 1e-9) {
        errors.add('Offcut ${o.wM} m is below the minimum reusable length.');
      }
    } else if (o.wM < c.minOffcutM - 1e-9 || o.hM < c.minOffcutM - 1e-9) {
      errors.add(
          'Offcut ${o.wM}×${o.hM} m is below the minimum reusable size.');
    }
  }

  // ── conservation & metrics ───────────────────────────────────────────
  final PlanMetrics m = plan.metrics;
  final double fromPlacements = switch (plan.mode) {
    CutMode.cut1d =>
      plan.placements.fold<double>(0, (double a, PiecePlacement p) => a + p.wM),
    CutMode.cutPolygon =>
      // TRUE outline area (outer minus holes) — never the bbox.
      plan.placements.fold<double>(0, (double a, PiecePlacement p) =>
          a + (p.outlineM == null
              ? p.wM * p.hM
              : PolygonOps.area(p.outlineM!) -
                  (p.holesM ?? const <List<double>>[]).fold<double>(
                      0, (double sum, List<double> h) =>
                          sum + PolygonOps.area(h)))),
    CutMode.cut2d =>
      plan.placements.fold<double>(0, (double a, PiecePlacement p) => a + p.wM * p.hM),
  };
  if ((fromPlacements - m.partsM).abs() > kConservationTol) {
    errors.add('metrics.partsM disagrees with the placements.');
  }
  final double offcutSum = plan.mode == CutMode.cut1d
      ? plan.offcuts.fold<double>(0, (double a, OffcutRecord o) => a + o.wM)
      : plan.offcuts.fold<double>(0, (double a, OffcutRecord o) => a + o.areaM2);
  if ((offcutSum - m.reusableOffcutM).abs() > kConservationTol) {
    errors.add('metrics.reusableOffcutM disagrees with the offcut records.');
  }
  final double balance = m.usedStockM -
      (m.partsM + m.kerfLossM + m.trimLossM + m.nonReusableWasteM + m.reusableOffcutM);
  final double conservation = balance.abs();
  if (conservation > kConservationTol) {
    errors.add('Material conservation violated by $conservation '
        '(used = parts + kerf + trim + waste + offcut must hold).');
  }
  if (m.usedStockM > 0) {
    final double util = m.partsM / m.usedStockM;
    if ((util - m.utilization).abs() > 1e-9) {
      errors.add('utilization is not parts/usedStock.');
    }
    final double waste = (m.kerfLossM + m.trimLossM + m.nonReusableWasteM) /
        m.usedStockM;
    if ((waste - m.wasteFraction).abs() > 1e-9) {
      errors.add('wasteFraction is not (kerf+trim+waste)/usedStock.');
    }
  }
  // Untouched stock never enters the ratios.
  if (m.untouchedStockM < 0 || m.untouchedStockCount < 0) {
    errors.add('untouched stock must be non-negative.');
  }

  return ValidationReport(errors: errors, conservationError: conservation);
}

void _validate1d(
  CutJobInput input,
  CutPlanResult plan,
  List<String> errors,
  Map<String, StockSpec> stocks,
  Map<String, PieceSpec> byId,
  Map<String, int> placedCount,
) {
  final CutConstraints c = input.constraints;
  // Opened instances: ordinal must stay within each spec's quantity.
  final Map<String, Set<int>> opened = <String, Set<int>>{};
  for (final PiecePlacement pl in plan.placements) {
    final StockSpec? s = stocks[pl.stockSpecId];
    if (s == null) {
      errors.add('Placement references unknown stock ${pl.stockSpecId}.');
      continue;
    }
    opened.putIfAbsent(pl.stockSpecId, () => <int>{}).add(pl.stockOrdinal);
    if (pl.xM < c.trimM - 1e-9) {
      errors.add('Piece ${pl.label} starts inside the trim band.');
    }
    if (pl.xM + pl.wM > s.lengthM - c.trimM + 1e-9) {
      errors.add('Piece ${pl.label} exceeds the usable bar length.');
    }
    if (pl.wM <= 0) errors.add('Piece ${pl.label} has non-positive length.');
  }
  for (final MapEntry<String, Set<int>> e in opened.entries) {
    final int qty = stocks[e.key]?.quantity ?? 0;
    if (e.value.length > qty) {
      errors.add('Stock ${e.key}: ${e.value.length} instances opened but '
          'only $qty available.');
    }
  }

  // Pairwise separation per bar instance.
  final Map<String, List<PiecePlacement>> byBar = <String, List<PiecePlacement>>{};
  for (final PiecePlacement pl in plan.placements) {
    byBar
        .putIfAbsent('${pl.stockSpecId}#${pl.stockOrdinal}', () => <PiecePlacement>[])
        .add(pl);
  }
  for (final MapEntry<String, List<PiecePlacement>> e in byBar.entries) {
    final List<PiecePlacement> list = List<PiecePlacement>.from(e.value)
      ..sort((PiecePlacement a, PiecePlacement b) => a.xM.compareTo(b.xM));
    for (int i = 1; i < list.length; i++) {
      final double gap = list[i].xM - (list[i - 1].xM + list[i - 1].wM);
      if (gap < c.kerfM - 1e-9) {
        errors.add('Bar ${e.key}: pieces ${list[i - 1].label}/'
            '${list[i].label} separated by $gap m (kerf ${c.kerfM} m).');
      }
    }
  }

  // Cut steps: inside the bar, one trim cut + one freeing cut per piece.
  final Map<String, int> cutsPerBar = <String, int>{};
  for (final CutStep s in plan.cutSteps) {
    final StockSpec? spec = stocks[s.stockSpecId];
    if (spec == null) {
      errors.add('Cut step references unknown stock ${s.stockSpecId}.');
      continue;
    }
    if (s.positionM < 0 || s.positionM > spec.lengthM + 1e-9) {
      errors.add('Cut position outside the bar (${s.positionM} m).');
    }
    cutsPerBar.putIfAbsent('${s.stockSpecId}#${s.stockOrdinal}', () => 0);
    cutsPerBar['${s.stockSpecId}#${s.stockOrdinal}'] =
        cutsPerBar['${s.stockSpecId}#${s.stockOrdinal}']! + 1;
  }
  for (final MapEntry<String, List<PiecePlacement>> e in byBar.entries) {
    final int expected = e.value.length + 1; // trim + one freeing cut/piece
    final int actual = cutsPerBar[e.key] ?? 0;
    if (actual != expected) {
      errors.add('Bar ${e.key}: $actual cuts recorded, expected $expected.');
    }
  }
}

void _validate2d(
  CutJobInput input,
  CutPlanResult plan,
  List<String> errors,
  Map<String, StockSpec> stocks,
  Map<String, PieceSpec> byId,
) {
  final CutConstraints c = input.constraints;
  final Map<String, Set<int>> opened = <String, Set<int>>{};
  final Map<String, List<PiecePlacement>> bySheet =
      <String, List<PiecePlacement>>{};

  for (final PiecePlacement pl in plan.placements) {
    final StockSpec? s = stocks[pl.stockSpecId];
    if (s == null) {
      errors.add('Placement references unknown stock ${pl.stockSpecId}.');
      continue;
    }
    opened.putIfAbsent(pl.stockSpecId, () => <int>{}).add(pl.stockOrdinal);
    bySheet
        .putIfAbsent('${pl.stockSpecId}#${pl.stockOrdinal}',
            () => <PiecePlacement>[])
        .add(pl);

    // containment in the usable region
    if (pl.xM < c.trimM - 1e-9 ||
        pl.yM < c.trimM - 1e-9 ||
        pl.xM + pl.wM > s.widthM - c.trimM + 1e-9 ||
        pl.yM + pl.hM > s.heightM - c.trimM + 1e-9) {
      errors.add('Piece ${pl.label} leaves the trimmed sheet area.');
    }
    if (pl.wM <= 0 || pl.hM <= 0) {
      errors.add('Piece ${pl.label} has non-positive size.');
    }
    // rotation rules
    final PieceSpec? req = byId[pl.pieceId];
    if (req != null) {
      if (pl.rotated) {
        if (!c.rotationAllowed || !req.allowRotation) {
          errors.add('Piece ${pl.label} is rotated against the rules.');
        }
        if (c.grainMarked && req.grainSensitive) {
          errors.add('Piece ${pl.label} rotates against the grain.');
        }
        final bool same = (pl.wM - req.widthM).abs() < 1e-9 &&
            (pl.hM - req.heightM).abs() < 1e-9;
        final bool swapped = (pl.wM - req.heightM).abs() < 1e-9 &&
            (pl.hM - req.widthM).abs() < 1e-9;
        if (!same && !swapped) {
          errors.add('Piece ${pl.label} size does not match the request.');
        }
      } else {
        if ((pl.wM - req.widthM).abs() > 1e-9 ||
            (pl.hM - req.heightM).abs() > 1e-9) {
          errors.add('Piece ${pl.label} size does not match the request.');
        }
      }
    }
  }
  for (final MapEntry<String, Set<int>> e in opened.entries) {
    final int qty = stocks[e.key]?.quantity ?? 0;
    if (e.value.length > qty) {
      errors.add('Sheet ${e.key}: ${e.value.length} instances opened but '
          'only $qty available.');
    }
  }

  // pairwise non-overlap + kerf separation
  for (final MapEntry<String, List<PiecePlacement>> e in bySheet.entries) {
    final List<PiecePlacement> list = e.value;
    for (int i = 0; i < list.length; i++) {
      for (int j = i + 1; j < list.length; j++) {
        final PiecePlacement a = list[i];
        final PiecePlacement b = list[j];
        final double sepX = math.max(
            math.max(a.xM - (b.xM + b.wM), b.xM - (a.xM + a.wM)), 0);
        final double sepY = math.max(
            math.max(a.yM - (b.yM + b.hM), b.yM - (a.yM + a.hM)), 0);
        final bool overlap = sepX == 0 && sepY == 0 &&
            !(a.xM + a.wM <= b.xM + 1e-9 ||
                b.xM + b.wM <= a.xM + 1e-9 ||
                a.yM + a.hM <= b.yM + 1e-9 ||
                b.yM + b.hM <= a.yM + 1e-9);
        if (overlap) {
          errors.add('Pieces ${a.label}/${b.label} overlap on sheet ${e.key}.');
          continue;
        }
        final bool touchingCorner = sepX <= 1e-9 && sepY <= 1e-9;
        final bool okGap = sepX >= c.kerfM - 1e-9 || sepY >= c.kerfM - 1e-9;
        if (!okGap && !touchingCorner) {
          errors.add('Pieces ${a.label}/${b.label} on sheet ${e.key} are '
              'separated by less than the kerf.');
        }
      }
    }
  }

  // offcuts: inside usable, clear of parts, clear of each other
  for (int i = 0; i < plan.offcuts.length; i++) {
    final OffcutRecord o = plan.offcuts[i];
    final StockSpec? s = stocks[o.stockSpecId];
    if (s == null) {
      errors.add('Offcut references unknown stock ${o.stockSpecId}.');
      continue;
    }
    if (o.xM < c.trimM - 1e-9 ||
        o.yM < c.trimM - 1e-9 ||
        o.xM + o.wM > s.widthM - c.trimM + 1e-9 ||
        o.yM + o.hM > s.heightM - c.trimM + 1e-9) {
      errors.add('Offcut leaves the trimmed sheet area.');
    }
    for (final PiecePlacement pl
        in bySheet['${o.stockSpecId}#${o.stockOrdinal}'] ??
            const <PiecePlacement>[]) {
      if (_rectsIntersect(o.xM, o.yM, o.wM, o.hM, pl.xM, pl.yM, pl.wM, pl.hM)) {
        errors.add('Offcut overlaps a placed piece on ${o.stockSpecId}.');
      }
    }
    for (int j = 0; j < i; j++) {
      final OffcutRecord p = plan.offcuts[j];
      if (p.stockSpecId == o.stockSpecId && p.stockOrdinal == o.stockOrdinal &&
          _rectsIntersect(o.xM, o.yM, o.wM, o.hM, p.xM, p.yM, p.wM, p.hM)) {
        errors.add('Two offcuts overlap on ${o.stockSpecId}.');
      }
    }
  }

  if (c.guillotine) {
    _validateGuillotine(input, plan, errors, stocks);
  }
}

/// Polygon mode (Phase 08): true-contour containment, true clearance,
/// rotation/grain rules, quantity conservation and the deliberate
/// no-nesting-in-holes rule — re-derived independently of the solver.
void _validatePolygon(
  CutJobInput input,
  CutPlanResult plan,
  List<String> errors,
  Map<String, StockSpec> stocks,
  Map<String, PieceSpec> byId,
) {
  final CutConstraints c = input.constraints;
  final double gap = c.kerfM + c.spacingM;
  final Map<String, Set<int>> opened = <String, Set<int>>{};
  final Map<String, List<PiecePlacement>> bySheet =
      <String, List<PiecePlacement>>{};

  for (final PiecePlacement pl in plan.placements) {
    final StockSpec? s = stocks[pl.stockSpecId];
    if (s == null) {
      errors.add('Placement references unknown stock ${pl.stockSpecId}.');
      continue;
    }
    opened.putIfAbsent(pl.stockSpecId, () => <int>{}).add(pl.stockOrdinal);
    bySheet
        .putIfAbsent('${pl.stockSpecId}#${pl.stockOrdinal}',
            () => <PiecePlacement>[])
        .add(pl);

    if (pl.outlineM == null || pl.outlineM!.length < 6) {
      errors.add('Piece ${pl.label} has no polygon outline in the plan.');
      continue;
    }
    final List<double> outline = pl.outlineM!;
    if (!PolygonOps.allFinite(outline)) {
      errors.add('Piece ${pl.label} outline has non-finite coordinates.');
      continue;
    }
    // Containment inside the trim band (rect region ⇒ vertex test is
    // sufficient).
    if (!PolygonOps.polygonInsideRect(outline, c.trimM, c.trimM,
        s.widthM - c.trimM, s.heightM - c.trimM)) {
      errors.add('Piece ${pl.label} leaves the trimmed sheet area.');
    }
    // Outer areas are gross: holes are checked separately below.
    final PieceSpec? req = byId[pl.pieceId];
    if (req != null && req.hasPolygon) {
      final double a = PolygonOps.area(outline);
      if ((a - PolygonOps.area(req.polygon!)).abs() > 1e-9) {
        errors.add('Piece ${pl.label} outline area does not match the '
            'requested geometry.');
      }
    }
    // Rotation rules.
    if (pl.rotationRad != 0) {
      if (!c.rotationAllowed || (req != null && !req.allowRotation)) {
        errors.add('Piece ${pl.label} is rotated against the rules.');
      }
      if (c.grainMarked && req != null && req.grainSensitive) {
        errors.add('Piece ${pl.label} rotates against the grain.');
      }
      final double quarter = pl.rotationRad / (math.pi / 2);
      if ((quarter - quarter.roundToDouble()).abs() > 1e-9) {
        errors.add('Piece ${pl.label} uses a non-right-angle rotation.');
      }
    }
  }
  for (final MapEntry<String, Set<int>> e in opened.entries) {
    final int qty = stocks[e.key]?.quantity ?? 0;
    if (e.value.length > qty) {
      errors.add('Sheet ${e.key}: ${e.value.length} instances opened but '
          'only $qty available.');
    }
  }

  // Pairwise: true clearance and no part inside another part's outer
  // contour (this also forbids nesting inside holes — disclosed rule).
  for (final MapEntry<String, List<PiecePlacement>> e in bySheet.entries) {
    final List<PiecePlacement> list = e.value;
    for (int i = 0; i < list.length; i++) {
      final List<double>? a = list[i].outlineM;
      if (a == null) continue;
      for (int j = i + 1; j < list.length; j++) {
        final List<double>? b = list[j].outlineM;
        if (b == null) continue;
        if (PolygonOps.collides(a, b, gap)) {
          errors.add('Pieces ${list[i].label}/${list[j].label} overlap or '
              'violate the ${gap} m clearance on ${e.key}.');
        }
      }
    }
  }

  // Hole rings must be finite, inside their own outline, and recorded
  // consistently with the request.
  for (final PiecePlacement pl in plan.placements) {
    final PieceSpec? req = byId[pl.pieceId];
    if (req == null || pl.outlineM == null) continue;
    final int reqHoles = req.holes?.length ?? 0;
    final int planHoles = pl.holesM?.length ?? 0;
    if (reqHoles != planHoles) {
      errors.add('Piece ${pl.label} hole count does not match the request.');
      continue;
    }
    for (int h = 0; h < planHoles; h++) {
      final List<double> hole = pl.holesM![h];
      if (!PolygonOps.allFinite(hole) || hole.length < 6) {
        errors.add('Piece ${pl.label} has an invalid hole outline.');
        continue;
      }
      if ((PolygonOps.area(hole) - PolygonOps.area(req.holes![h])).abs() > 1e-9) {
        errors.add('Piece ${pl.label} hole area does not match the request.');
      }
      for (int i = 0; i < hole.length; i += 2) {
        if (!PolygonOps.pointInPolygon(hole[i], hole[i + 1], pl.outlineM!)) {
          errors.add('Piece ${pl.label} has a hole outside its outline.');
          break;
        }
      }
    }
  }
}

bool _rectsIntersect(
  double ax, double ay, double aw, double ah,
  double bx, double by, double bw, double bh,
) {
  return ax < bx + bw - 1e-9 &&
      bx < ax + aw - 1e-9 &&
      ay < by + bh - 1e-9 &&
      by < ay + ah - 1e-9;
}

/// Simulate the recorded cut sequence: every cut must split exactly one
/// existing panel along its full span (the guillotine property), and the
/// final panels must contain every part and offcut.
void _validateGuillotine(
  CutJobInput input,
  CutPlanResult plan,
  List<String> errors,
  Map<String, StockSpec> stocks,
) {
  final CutConstraints c = input.constraints;
  final Map<String, List<CutStep>> cutsBySheet = <String, List<CutStep>>{};
  for (final CutStep s in plan.cutSteps) {
    cutsBySheet
        .putIfAbsent('${s.stockSpecId}#${s.stockOrdinal}', () => <CutStep>[])
        .add(s);
  }
  final Map<String, List<PiecePlacement>> partsBySheet =
      <String, List<PiecePlacement>>{};
  for (final PiecePlacement p in plan.placements) {
    partsBySheet
        .putIfAbsent('${p.stockSpecId}#${p.stockOrdinal}',
            () => <PiecePlacement>[])
        .add(p);
  }
  final Map<String, List<OffcutRecord>> offBySheet = <String, List<OffcutRecord>>{};
  for (final OffcutRecord o in plan.offcuts) {
    offBySheet
        .putIfAbsent('${o.stockSpecId}#${o.stockOrdinal}', () => <OffcutRecord>[])
        .add(o);
  }

  for (final MapEntry<String, List<PiecePlacement>> e in partsBySheet.entries) {
    final StockSpec spec = stocks[e.value.first.stockSpecId]!;
    final List<_Panel> panels = <_Panel>[
      _Panel(c.trimM, c.trimM, spec.widthM - 2 * c.trimM,
          spec.heightM - 2 * c.trimM),
    ];
    for (final CutStep s in cutsBySheet[e.key] ?? const <CutStep>[]) {
      _Panel? target;
      for (final _Panel p in panels) {
        if (s.orientation == 'v') {
          if ((s.xM - s.positionM).abs() < 1e-9 &&
              (s.yM - p.y).abs() < 1e-9 &&
              s.yM + s.lengthM <= p.y + p.h + 1e-9 &&
              (s.lengthM - p.h).abs() < 1e-6 &&
              s.positionM > p.x + 1e-9 &&
              s.positionM < p.x + p.w - 1e-9) {
            target = p;
            break;
          }
        } else if (s.orientation == 'h') {
          if ((s.yM - s.positionM).abs() < 1e-9 &&
              (s.xM - p.x).abs() < 1e-9 &&
              s.xM + s.lengthM <= p.x + p.w + 1e-9 &&
              (s.lengthM - p.w).abs() < 1e-6 &&
              s.positionM > p.y + 1e-9 &&
              s.positionM < p.y + p.h - 1e-9) {
            target = p;
            break;
          }
        }
      }
      if (target == null) {
        errors.add('Cut sequence on ${e.key} is not guillotine-feasible '
            '(a cut does not split an existing panel along its full span).');
        return;
      }
      panels.remove(target);
      if (s.orientation == 'v') {
        panels.add(_Panel(target.x, target.y, s.positionM - target.x, target.h));
        panels.add(_Panel(s.positionM, target.y, target.x + target.w - s.positionM,
            target.h));
      } else {
        panels.add(_Panel(target.x, target.y, target.w, s.positionM - target.y));
        panels.add(_Panel(target.x, s.positionM, target.w,
            target.y + target.h - s.positionM));
      }
    }
    // Every part must live inside some final panel.
    for (final PiecePlacement p in e.value) {
      final bool inside = panels.any((_Panel q) =>
          p.xM >= q.x - 1e-6 &&
          p.yM >= q.y - 1e-6 &&
          p.xM + p.wM <= q.x + q.w + 1e-6 &&
          p.yM + p.hM <= q.y + q.h + 1e-6);
      if (!inside) {
        errors.add('Piece ${p.label} is not reachable by the guillotine '
            'sequence on ${e.key}.');
        return;
      }
    }
    for (final OffcutRecord o in offBySheet[e.key] ?? const <OffcutRecord>[]) {
      final bool inside = panels.any((_Panel q) =>
          o.xM >= q.x - 1e-6 &&
          o.yM >= q.y - 1e-6 &&
          o.xM + o.wM <= q.x + q.w + 1e-6 &&
          o.yM + o.hM <= q.y + q.h + 1e-6);
      if (!inside) {
        errors.add('Offcut on ${e.key} is not reachable by the guillotine '
            'sequence.');
        return;
      }
    }
  }
}

class _Panel {
  _Panel(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
}
