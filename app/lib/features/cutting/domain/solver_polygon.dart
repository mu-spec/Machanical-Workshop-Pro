/// Irregular-polygon nesting solver for `CutMode.cutPolygon` (Phase 08).
///
/// Strategy: deterministic first-fit bottom-left over vertex-coincidence
/// candidates with right-angle rotation options, true polygon collision
/// (boundary clearance + containment), trim band, kerf+spacing gap and
/// grain locks. Bounded work: instance cap, candidate cap per piece and
/// a `shouldStop` poll between instances — same runner contract as the
/// Phase 05 solvers.
///
/// Claims it does NOT make: no global optimality, no guillotine
/// sequence, no nesting inside holes (outer contours occupy their
/// footprint conservatively), no offcut reuse geometry (only untouched
/// full sheets are reported as such).
library;

import 'dart:math' as math;

import 'cut_types.dart';
import 'polygon_ops.dart';

/// Polygon-mode instance cap (bounded mobile work; disclosed in the UI).
const int kMaxPolygonPieces = 400;

/// Solver build tag recorded in polygon plans (separate from the
/// rectangle solvers' [kCutSolverVersion] so plans are attributable).
const int kPolygonSolverVersion = 1;

/// Strategy tag written into every polygon plan.
const String kPolygonStrategy = 'polygon-bottom-left-first-fit';

/// Independent input validation — also used by the setup screen to
/// refuse bad jobs BEFORE a run starts.
List<PolygonIssue> validatePolygonJob(CutJobInput job) {
  final List<PolygonIssue> issues = <PolygonIssue>[];
  if (job.mode != CutMode.cutPolygon) {
    issues.add(const PolygonIssue(
        'wrong-mode', 'Job mode is not irregular nesting.'));
    return issues;
  }
  if (job.pieces.isEmpty) {
    issues.add(const PolygonIssue('no-pieces', 'Job has no pieces.'));
  }
  if (job.stocks.isEmpty) {
    issues.add(const PolygonIssue('no-stock', 'Job has no stock sheets.'));
  }

  int expanded = 0;
  final Set<String> ids = <String>{};
  for (final PieceSpec p in job.pieces) {
    if (!ids.add(p.id)) {
      issues.add(PolygonIssue(
          'duplicate-piece-id', 'Duplicate piece id ${p.id}.',
          pieceId: p.id));
    }
    if (p.quantity < 1) {
      issues.add(PolygonIssue(
          'bad-quantity', 'Quantity must be ≥1.', pieceId: p.id));
    }
    expanded += math.max(0, p.quantity);
    issues.addAll(PolygonOps.validateContour(p.polygon, pieceId: p.id));
    for (int h = 0; h < (p.holes?.length ?? 0); h++) {
      issues.addAll(PolygonOps.validateContour(p.holes![h],
          pieceId: p.id, minAreaM2: 1e-6));
    }
    // Hole must lie inside the outer contour.
    final List<double>? outer = p.polygon;
    final List<List<double>> holes = p.holes ?? const <List<double>>[];
    if (outer != null && outer.length >= 6) {
      for (final List<double> hole in holes) {
        if (hole.length < 6) continue;
        bool inside = true;
        for (int i = 0; i < hole.length; i += 2) {
          if (!PolygonOps.pointInPolygon(hole[i], hole[i + 1], outer)) {
            inside = false;
            break;
          }
        }
        if (!inside) {
          issues.add(PolygonIssue('hole-outside',
              'A hole is not inside the outer contour.', pieceId: p.id));
          break;
        }
      }
    }
    // Rectangle convenience: pieces without a polygon are refused —
    // polygon mode never falls back to bounding boxes silently.
    if (!p.hasPolygon) {
      issues.add(PolygonIssue('missing-polygon',
          'Irregular nesting needs a real outline for ${p.label}.',
          pieceId: p.id));
    }
  }
  if (expanded > kMaxPolygonPieces) {
    issues.add(PolygonIssue('too-many-pieces',
        '$expanded expanded pieces exceed the polygon bound '
        '($kMaxPolygonPieces).'));
  }

  final Set<String> stockIds = <String>{};
  for (final StockSpec s in job.stocks) {
    if (!stockIds.add(s.id)) {
      issues.add(PolygonIssue(
          'duplicate-stock-id', 'Duplicate stock id ${s.id}.'));
    }
    if (s.quantity < 1) {
      issues.add(const PolygonIssue(
          'bad-stock-quantity', 'Stock quantity must be ≥1.'));
    }
    if (!(s.widthM > 0) ||
        !(s.heightM > 0) ||
        !s.widthM.isFinite ||
        !s.heightM.isFinite) {
      issues.add(PolygonIssue(
          'bad-stock-size', 'Stock ${s.label} has a non-positive size.'));
    }
    final double t = job.constraints.trimM;
    if (t < 0 || s.widthM - 2 * t <= 0 || s.heightM - 2 * t <= 0) {
      issues.add(PolygonIssue(
          'trim-too-large',
          'Trim ${t} m leaves no usable area on ${s.label}.'));
    }
  }

  final CutConstraints c = job.constraints;
  if (c.kerfM < 0 || c.spacingM < 0 || c.trimM < 0) {
    issues.add(const PolygonIssue(
        'negative-constraint', 'Kerf, spacing and trim must be ≥0.'));
  }
  if (c.kerfM.isNaN || c.spacingM.isNaN || c.trimM.isNaN) {
    issues.add(const PolygonIssue(
        'nan-constraint', 'Kerf, spacing and trim must be numbers.'));
  }
  return issues;
}

/// Required edge gap between two placed outlines.
double polygonGap(CutConstraints c) => c.kerfM + c.spacingM;

class _Instance {
  _Instance(this.piece, this.index, this.label);

  final PieceSpec piece;
  final int index;
  final String label;
}

class _StockUse {
  _StockUse(this.spec, this.ordinal);

  final StockSpec spec;
  final int ordinal;
  final List<List<double>> outlines = <List<double>>[];
  final List<List<List<double>>> holesOf = <List<List<double>>>[];
  final List<String> labels = <String>[];
}

/// Solve a polygon job. Returns `null` when the input itself is invalid
/// (the runner converts that into a refusal message).
CutPlanResult? solvePolygon(
  CutJobInput job, {
  String strategy = kPolygonStrategy,
  bool Function()? shouldStop,
}) {
  final List<PolygonIssue> inputIssues = validatePolygonJob(job);
  if (inputIssues.isNotEmpty) {
    return null;
  }

  final CutConstraints c = job.constraints;
  final double gap = polygonGap(c);

  // Deterministic instance expansion: area desc, then piece id, then
  // instance index — identical inputs always produce identical plans.
  final List<_Instance> instances = <_Instance>[];
  for (final PieceSpec p in job.pieces) {
    for (int i = 0; i < p.quantity; i++) {
      instances.add(_Instance(p, i, p.quantity > 1 ? '${p.label} #${i + 1}' : p.label));
    }
  }
  instances.sort((a, b) {
    final int byArea = b.piece.netAreaM2.compareTo(a.piece.netAreaM2);
    if (byArea != 0) return byArea;
    final int byId = a.piece.id.compareTo(b.piece.id);
    if (byId != 0) return byId;
    return a.index.compareTo(b.index);
  });

  // Opened stock instances in job order.
  final List<_StockUse> stocks = <_StockUse>[];
  int stockCursor = 0; // next spec index to open from
  int stockOpenedFromCursor = 0;

  _StockUse openNext() {
    final StockSpec spec = job.stocks[stockCursor];
    final _StockUse use = _StockUse(spec, stockOpenedFromCursor);
    stockOpenedFromCursor++;
    if (stockOpenedFromCursor >= spec.quantity) {
      stockCursor++;
      stockOpenedFromCursor = 0;
    }
    stocks.add(use);
    return use;
  }

  final List<PiecePlacement> placements = <PiecePlacement>[];
  final List<UnplacedPiece> unplaced = <UnplacedPiece>[];
  final Map<String, int> missing = <String, int>{};
  bool stop = false;

  for (final _Instance inst in instances) {
    if ((shouldStop?.call() ?? false)) {
      stop = true;
      break;
    }
    final PieceSpec p = inst.piece;
    final List<double> base = PolygonOps.ensureCcw(p.polygon!);
    final List<List<double>> baseHoles = (p.holes ?? const <List<double>>[])
        .map(PolygonOps.ensureCcw)
        .toList(growable: false);

    final bool grainLocked =
        c.grainMarked && p.grainSensitive;
    final bool rotationOk =
        c.rotationAllowed && p.allowRotation && !grainLocked;
    // Right-angle rotations only — free-angle search is out of scope and
    // is disclosed as a limitation, never implied.
    final List<double> rotations = rotationOk
        ? const <double>[0, math.pi / 2, math.pi, 3 * math.pi / 2]
        : const <double>[0];

    bool placed = false;
    int stockIdx = 0;
    while (!placed) {
      if (stocks.length <= stockIdx) {
        if (stockCursor >= job.stocks.length) {
          break; // no stock left
        }
        openNext();
      }
      final _StockUse use = stocks[stockIdx];
      final double minX = c.trimM;
      final double minY = c.trimM;
      final double maxX = use.spec.widthM - c.trimM;
      final double maxY = use.spec.heightM - c.trimM;

      for (final double rot in rotations) {
        final List<double> cand = PolygonOps.rotate(base, rot);
        final List<List<double>> candHoles = PolygonOps.rotateHoles(
            baseHoles, rot);
        final List<List<double>> candidates = _candidates(
            cand, use, minX, minY, maxX, maxY, gap);
        for (final List<double> t in candidates) {
          final List<double> moved = PolygonOps.translate(cand, t[0], t[1]);
          if (!PolygonOps.polygonInsideRect(moved, minX, minY, maxX, maxY)) {
            continue;
          }
          bool ok = true;
          for (final List<double> other in use.outlines) {
            if (PolygonOps.collides(moved, other, gap)) {
              ok = false;
              break;
            }
          }
          if (!ok) continue;

          // Success.
          use.outlines.add(moved);
          use.holesOf.add(PolygonOps.translateHoles(candHoles, t[0], t[1]));
          use.labels.add(inst.label);
          final List<double> bb = PolygonOps.bboxOf(moved);
          placements.add(PiecePlacement(
            pieceId: p.id,
            label: inst.label,
            stockSpecId: use.spec.id,
            stockOrdinal: use.ordinal,
            xM: bb[0],
            yM: bb[1],
            wM: bb[2] - bb[0],
            hM: bb[3] - bb[1],
            rotated: rot != 0,
            sequenceIndex: placements.length,
            requestIndex: inst.index,
            outlineM: moved,
            holesM: candHoles.isEmpty
                ? null
                : PolygonOps.translateHoles(candHoles, t[0], t[1]),
            rotationRad: rot,
          ));
          placed = true;
          break;
        }
        if (placed) break;
      }
      if (!placed) {
        stockIdx++;
        if (stockIdx >= stocks.length && stockCursor >= job.stocks.length) {
          break;
        }
      }
    }

    if (!placed) {
      missing[p.id] = (missing[p.id] ?? 0) + 1;
      unplaced.add(UnplacedPiece(
        pieceId: p.id,
        label: inst.label,
        missingQty: 1,
        reason: 'No position on any available sheet respected the '
            'trim, clearance and rotation rules.',
      ));
    }
  }

  if (stop) {
    return null; // runner maps null + its own cancel flag to cancelled
  }

  // ── metrics (all from TRUE polygon areas) ─────────────────────────
  final Set<String> usedKeys = <String>{};
  double usedStock = 0;
  double parts = 0;
  double cutLength = 0;
  double trimLoss = 0;
  for (final PiecePlacement pl in placements) {
    final String key = '${pl.stockSpecId}#${pl.stockOrdinal}';
    if (usedKeys.add(key)) {
      final StockSpec spec = job.stocks
          .firstWhere((StockSpec s) => s.id == pl.stockSpecId);
      usedStock += spec.areaM2;
      final double usableW = spec.widthM - 2 * c.trimM;
      final double usableH = spec.heightM - 2 * c.trimM;
      trimLoss += spec.areaM2 - usableW * usableH;
    }
    parts += pl.outlineM == null
        ? pl.wM * pl.hM
        : PolygonOps.area(pl.outlineM!);
    if (pl.outlineM != null) {
      cutLength += PolygonOps.perimeter(pl.outlineM!);
      for (final List<double> h in pl.holesM ?? const <List<double>>[]) {
        parts -= PolygonOps.area(h);
        cutLength += PolygonOps.perimeter(h);
      }
    }
  }
  double kerfLoss = cutLength * c.kerfM;
  final double free = math.max(0, usedStock - parts - trimLoss);
  if (kerfLoss > free) {
    // Upper-bound style estimate capped by the material that is actually
    // there — disclosed in the limitations.
    kerfLoss = free;
  }
  final double waste = math.max(0, usedStock - parts - trimLoss - kerfLoss);
  final double untouchedStock = job.stocks
          .fold<double>(0, (double a, StockSpec s) => a + s.areaM2 * s.quantity) -
      usedStock;

  final int unplacedCount =
      missing.values.fold<int>(0, (int a, int b) => a + b);
  final double utilization = usedStock > 0 ? parts / usedStock : 0;

  final PlanMetrics metrics = PlanMetrics(
    usedStockCount: usedKeys.length,
    usedStockM: usedStock,
    partsM: parts,
    kerfLossM: kerfLoss,
    trimLossM: trimLoss,
    nonReusableWasteM: waste,
    reusableOffcutM: 0,
    untouchedStockCount: job.stocks.fold<int>(
            0, (int a, StockSpec s) => a + s.quantity) -
        usedKeys.length,
    untouchedStockM: untouchedStock,
    unplacedCount: unplacedCount,
    utilization: utilization,
    wasteFraction:
        usedStock > 0 ? (kerfLoss + trimLoss + waste) / usedStock : 0,
    offcutCount: 0,
  );

  final List<String> limitations = <String>[
    'First-fit bottom-left heuristic over right-angle rotations — no '
        'global optimality is claimed.',
    'Required edge gap = kerf (${c.kerfM * 1000} mm) + spacing '
        '(${c.spacingM * 1000} mm); true polygon clearance, not bounding '
        'boxes.',
    'Parts are never nested inside holes: each outer contour occupies '
        'its full footprint (holes still reduce part area and are cut).',
    'No guillotine cutting sequence is computed or claimed for '
        'irregular nesting.',
    'Kerf loss is estimated as total cut length × kerf, capped by the '
        'free material after trim; sub-sheet offcut reuse is not '
        'computed — only untouched full sheets are reported.',
    'Rotation is restricted to right-angle steps'
        '${c.grainMarked ? '; grain-marked stock locks grain-sensitive parts to0°' : ''}.',
    'Educational/workshop planning aid — not a certified nesting '
        'optimiser.',
  ];
  if (unplacedCount > 0) {
    limitations.add('$unplacedCount piece instance(s) could not be '
        'placed within the bounded search — add stock, reduce spacing '
        'or split the job.');
  }

  final double conservation =
      (usedStock - (parts + kerfLoss + trimLoss + waste)).abs();

  return CutPlanResult(
    mode: CutMode.cutPolygon,
    strategy: strategy,
    solverVersion: kPolygonSolverVersion,
    placements: placements,
    offcuts: const <OffcutRecord>[],
    cutSteps: const <CutStep>[],
    unplaced: unplaced,
    metrics: metrics,
    complete: unplacedCount == 0,
    limitations: limitations,
    conservationError: conservation,
  );
}

/// Candidate translations for [moving] on one stock: corner/trim snaps
/// plus vertex-to-vertex coincidence with every placed outline and the
/// usable-region edges. Sorted bottom-left first (y, then x) — the
/// deterministic preference order of the heuristic.
List<List<double>> _candidates(
  List<double> moving,
  _StockUse use,
  double minX,
  double minY,
  double maxX,
  double maxY,
  double gap,
) {
  final List<double> mv = PolygonOps.bboxOf(moving);
  final int n = moving.length ~/ 2;
  final Set<String> seen = <String>{};
  final List<List<double>> out = <List<double>>[];

  void add(double x, double y) {
    final String key = '${x.toStringAsFixed(6)},${y.toStringAsFixed(6)}';
    if (seen.add(key)) {
      out.add(<double>[x, y]);
    }
  }

  // Corner snaps of the moving bbox.
  add(minX - mv[0], minY - mv[1]);
  add(maxX - mv[2], minY - mv[1]);
  add(minX - mv[0], maxY - mv[3]);
  add(maxX - mv[2], maxY - mv[3]);

  // Vertex coincidence with placed outlines.
  for (final List<double> other in use.outlines) {
    for (int i = 0; i < other.length; i += 2) {
      for (int j = 0; j < n; j++) {
        add(other[i] - moving[j * 2], other[i + 1] - moving[j * 2 + 1]);
      }
    }
  }
  // Edge snaps against the usable region (pull each moving vertex to a
  // trim line while aligning the other axis to a placed vertex).
  for (int j = 0; j < n; j++) {
    add(minX - moving[j * 2], minY - moving[j * 2 + 1]);
    add(maxX - moving[j * 2], maxY - moving[j * 2 + 1]);
    for (final List<double> other in use.outlines) {
      for (int i = 0; i < other.length; i += 2) {
        add(minX - moving[j * 2], other[i + 1] - moving[j * 2 + 1]);
        add(other[i] - moving[j * 2], minY - moving[j * 2 + 1]);
        add(maxX - moving[j * 2], other[i + 1] - moving[j * 2 + 1]);
        add(other[i] - moving[j * 2], maxY - moving[j * 2 + 1]);
      }
    }
  }

  out.sort((List<double> a, List<double> b) {
    final int byY = a[1].compareTo(b[1]);
    if (byY != 0) return byY;
    return a[0].compareTo(b[0]);
  });
  // Bound the candidate list (pathological vertex counts).
  const int kMaxCandidates = 60000;
  if (out.length > kMaxCandidates) {
    return out.sublist(0, kMaxCandidates);
  }
  return out;
}
