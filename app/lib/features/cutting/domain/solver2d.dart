/// Deterministic 2D rectangular sheet solver.
///
/// Model:
///  * every sheet reserves [CutConstraints.trimM] on each edge → usable
///    region `[trim, W−trim] × [trim, H−trim]`;
///  * a placed part consumes a block of `(w + kerf) × (h + kerf)` clipped
///    to the free rectangle — the kerf band is the material lost to the
///    cuts that free the part (a sliver narrower than kerf is absorbed
///    into the band, never left behind);
///  * the allocator splits free rectangles with two full-length cuts
///    (vertical then horizontal), so **every layout is guillotine-
///    feasible by construction**; the recorded cut steps form a physical
///    guillotine sequence (parent cuts always precede child cuts);
///  * conservation per used sheet:
///    `sheetArea = trim + Σ parts + Σ kerfBands + Σ offcuts + Σ waste`.
///
/// Strategies: `guillotine-bssf` (best short-side fit) and
/// `guillotine-baf` (best area fit). Deterministic tie-breaks: score,
/// free-rect index, unrotated before rotated, part id. Bounded
/// heuristics — no global-optimality claim.
library;

import 'dart:math' as math;

import 'cut_types.dart';
import 'solver1d.dart' show buildMetrics;

CutPlanResult? solve2d(
  CutJobInput input, {
  required String strategy,
  bool Function()? shouldStop,
}) {
  if (input.mode != CutMode.cut2d) {
    throw ArgumentError('solve2d requires mode=cut2d');
  }
  final CutConstraints c = input.constraints;
  final List<PieceSpec> pieces = List<PieceSpec>.from(input.pieces)
    ..sort((PieceSpec a, PieceSpec b) {
      final int byArea = b.areaM2.compareTo(a.areaM2);
      if (byArea != 0) return byArea;
      final int byMax = math.max(b.widthM, b.heightM)
          .compareTo(math.max(a.widthM, a.heightM));
      return byMax != 0 ? byMax : a.id.compareTo(b.id);
    });
  int expanded = 0;
  for (final PieceSpec p in pieces) {
    if (p.quantity > 0) expanded += p.quantity;
  }
  if (expanded > kMaxExpandedPieces) return null;

  final List<StockSpec> stockOrder = List<StockSpec>.from(input.stocks)
    ..sort((StockSpec a, StockSpec b) {
      final int byArea = a.areaM2.compareTo(b.areaM2);
      return byArea != 0 ? byArea : a.id.compareTo(b.id);
    });

  final List<_Sheet> sheets = <_Sheet>[];
  final Map<String, int> openedBySpec = <String, int>{};
  final Map<String, int> placedByPiece = <String, int>{};
  int openedTotal = 0;
  bool stopped = false;

  int unitsDone = 0;
  for (final PieceSpec p in pieces) {
    for (int i = 0; i < p.quantity; i++) {
      if ((unitsDone++ & 0xFF) == 0 && shouldStop?.call() == true) {
        stopped = true;
        break;
      }
      bool placed = false;
      _Candidate? best;
      for (final _Sheet sheet in sheets) {
        if (!sheet.stock.compatibleWith(p)) continue;
        final _Candidate? cand =
            _bestPlacement(sheet, p, c, strategy, rotationOk(p, c));
        if (cand != null && (best == null || cand.betterThan(best))) {
          best = cand;
        }
      }
      if (best != null) {
        _commit(best, p, c);
        placed = true;
        placedByPiece[p.id] = (placedByPiece[p.id] ?? 0) + 1;
      } else if (openedTotal < kMaxOpenedStocks) {
        for (final StockSpec s in stockOrder) {
          if (s.quantity <= (openedBySpec[s.id] ?? 0)) continue;
          if (!s.compatibleWith(p)) continue;
          if (!_canEverFit(s, p, c)) continue;
          final _Sheet sheet = _Sheet(
            s,
            openedBySpec[s.id] ?? 0,
            c.trimM,
          );
          openedBySpec[s.id] = (openedBySpec[s.id] ?? 0) + 1;
          openedTotal++;
          sheets.add(sheet);
          final _Candidate? cand =
              _bestPlacement(sheet, p, c, strategy, rotationOk(p, c));
          if (cand != null) {
            _commit(cand, p, c);
            placed = true;
            placedByPiece[p.id] = (placedByPiece[p.id] ?? 0) + 1;
          }
          break;
        }
      }
      if (!placed) {
        // grouped into unplaced at assembly
      }
    }
    if (stopped) break;
  }
  if (stopped) return null;

  return _assemble2d(input, strategy, sheets, openedBySpec, placedByPiece);
}

/// Grain rule: a grain-sensitive part never rotates on grain-marked
/// stock; the global rotation switch disables rotation for everything.
bool rotationOk(PieceSpec p, CutConstraints c) =>
    c.rotationAllowed &&
    p.allowRotation &&
    !(c.grainMarked && p.grainSensitive);

bool _canEverFit(StockSpec s, PieceSpec p, CutConstraints c) {
  final double uw = s.widthM - 2 * c.trimM;
  final double uh = s.heightM - 2 * c.trimM;
  if (uw <= 0 || uh <= 0) return false;
  bool fits(double w, double h) =>
      w <= uw + 1e-12 && h <= uh + 1e-12;
  if (fits(p.widthM, p.heightM)) return true;
  if (rotationOk(p, c) && fits(p.heightM, p.widthM)) return true;
  return false;
}

class _FreeRect {
  _FreeRect(this.x, this.y, this.w, this.h);
  double x, y, w, h;
}

class _Sheet {
  _Sheet(this.stock, this.ordinal, double trim) {
    free.add(_FreeRect(trim, trim, stock.widthM - 2 * trim,
        stock.heightM - 2 * trim));
  }
  final StockSpec stock;
  final int ordinal;
  final List<_FreeRect> free = <_FreeRect>[];
  final List<PiecePlacement> parts = <PiecePlacement>[];
  final List<CutStep> cuts = <CutStep>[];
  final List<OffcutRecord> offcutRects = <OffcutRecord>[];
  double kerfBandArea = 0;
}

class _Candidate {
  _Candidate({
    required this.sheet,
    required this.rectIndex,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.rotated,
    required this.score1,
    required this.score2,
  });
  final _Sheet sheet;
  final int rectIndex;
  final double x, y, w, h;
  final bool rotated;
  final double score1;
  final double score2;

  bool betterThan(_Candidate o) {
    if (score1 != o.score1) return score1 < o.score1;
    if (score2 != o.score2) return score2 < o.score2;
    if (rectIndex != o.rectIndex) return rectIndex < o.rectIndex;
    if (rotated != o.rotated) return !rotated; // unrotated preferred
    return false;
  }
}

_Candidate? _bestPlacement(
  _Sheet sheet,
  PieceSpec p,
  CutConstraints c,
  String strategy,
  bool mayRotate,
) {
  _Candidate? best;
  final List<(double, double, bool)> orients = <(double, double, bool)>[
    (p.widthM, p.heightM, false),
    if (mayRotate && (p.heightM != p.widthM)) (p.heightM, p.widthM, true),
  ];
  for (int ri = 0; ri < sheet.free.length; ri++) {
    final _FreeRect f = sheet.free[ri];
    for (final (double w, double h, bool rot) in orients) {
      if (w > f.w + 1e-12 || h > f.h + 1e-12) continue;
      final double r1;
      final double r2;
      if (strategy == 'guillotine-baf') {
        r1 = f.w * f.h - w * h;
        r2 = math.max(f.w - w, f.h - h);
      } else {
        // BSSF and shelf fallback: tightest bounding leftover.
        r1 = math.max(f.w - w, f.h - h);
        r2 = f.w * f.h - w * h;
      }
      final _Candidate cand = _Candidate(
        sheet: sheet,
        rectIndex: ri,
        x: f.x,
        y: f.y,
        w: w,
        h: h,
        rotated: rot,
        score1: r1,
        score2: r2,
      );
      if (best == null || cand.betterThan(best)) best = cand;
    }
  }
  return best;
}

void _commit(_Candidate cand, PieceSpec p, CutConstraints c) {
  final _Sheet sheet = cand.sheet;
  final _FreeRect f = sheet.free[cand.rectIndex];
  final double kerf = c.kerfM;
  final double blockW = math.min(cand.w + kerf, f.w);
  final double blockH = math.min(cand.h + kerf, f.h);

  // Guillotine cuts run along the CONSUMED BLOCK's far edges so each cut
  // splits an existing panel exactly into (block column) + (remainder) —
  // panels and free rectangles then coincide, which is what the
  // guillotine-sequence validator simulates. Creation order (parent cut
  // before child cuts) is a valid physical sequence.
  if (f.w - blockW > 1e-12) {
    sheet.cuts.add(CutStep(
      orientation: 'v',
      positionM: cand.x + blockW,
      xM: cand.x + blockW,
      yM: f.y,
      lengthM: f.h,
      stockSpecId: sheet.stock.id,
      stockOrdinal: sheet.ordinal,
    ));
  }
  if (f.h - blockH > 1e-12) {
    sheet.cuts.add(CutStep(
      orientation: 'h',
      positionM: cand.y + blockH,
      xM: cand.x,
      yM: cand.y + blockH,
      lengthM: blockW,
      stockSpecId: sheet.stock.id,
      stockOrdinal: sheet.ordinal,
    ));
  }

  sheet.parts.add(PiecePlacement(
    pieceId: p.id,
    label: p.label,
    stockSpecId: sheet.stock.id,
    stockOrdinal: sheet.ordinal,
    xM: cand.x,
    yM: cand.y,
    wM: cand.w,
    hM: cand.h,
    rotated: cand.rotated,
    sequenceIndex: sheet.parts.length + 1,
    requestIndex: 0,
  ));
  sheet.kerfBandArea += blockW * blockH - cand.w * cand.h;

  // Replace the consumed free rect with its two guillotine remainders.
  final List<_FreeRect> newRects = <_FreeRect>[];
  if (f.w - blockW > 1e-12) {
    newRects.add(_FreeRect(f.x + blockW, f.y, f.w - blockW, f.h));
  }
  if (f.h - blockH > 1e-12) {
    newRects.add(_FreeRect(f.x, f.y + blockH, blockW, f.h - blockH));
  }
  sheet.free.removeAt(cand.rectIndex);
  sheet.free.addAll(newRects);
}

// ── assembly ───────────────────────────────────────────────────────────

CutPlanResult _assemble2d(
  CutJobInput input,
  String strategy,
  List<_Sheet> sheets,
  Map<String, int> openedBySpec,
  Map<String, int> placedByPiece,
) {
  final CutConstraints c = input.constraints;
  final List<PiecePlacement> placements = <PiecePlacement>[];
  final List<OffcutRecord> offcuts = <OffcutRecord>[];
  final List<CutStep> steps = <CutStep>[];

  double parts = 0, kerfLoss = 0, trimLoss = 0, waste = 0, offcutArea = 0;
  double usedStock = 0;
  int usedCount = 0;

  for (final _Sheet sheet in sheets) {
    if (sheet.parts.isEmpty) continue;
    usedCount++;
    final double sheetArea = sheet.stock.widthM * sheet.stock.heightM;
    usedStock += sheetArea;
    final double uw = sheet.stock.widthM - 2 * c.trimM;
    final double uh = sheet.stock.heightM - 2 * c.trimM;
    trimLoss += sheetArea - uw * uh;
    kerfLoss += sheet.kerfBandArea;
    steps.addAll(sheet.cuts);
    for (final PiecePlacement p in sheet.parts) {
      parts += p.wM * p.hM;
      placements.add(PiecePlacement(
        pieceId: p.pieceId,
        label: p.label,
        stockSpecId: p.stockSpecId,
        stockOrdinal: p.stockOrdinal,
        xM: p.xM,
        yM: p.yM,
        wM: p.wM,
        hM: p.hM,
        rotated: p.rotated,
        sequenceIndex: p.sequenceIndex,
        requestIndex:
            input.pieces.indexWhere((PieceSpec q) => q.id == p.pieceId),
      ));
    }
    for (final _FreeRect f in sheet.free) {
      if (f.w <= 0 || f.h <= 0) continue;
      if (f.w >= c.minOffcutM - 1e-12 && f.h >= c.minOffcutM - 1e-12) {
        offcutArea += f.w * f.h;
        sheet.offcutRects.add(OffcutRecord(
          stockSpecId: sheet.stock.id,
          stockOrdinal: sheet.ordinal,
          xM: f.x,
          yM: f.y,
          wM: f.w,
          hM: f.h,
        ));
        offcuts.add(sheet.offcutRects.last);
      } else {
        waste += f.w * f.h;
      }
    }
  }

  double untouched = 0;
  int untouchedCount = 0;
  for (final StockSpec s in input.stocks) {
    final int spare = s.quantity - (openedBySpec[s.id] ?? 0);
    if (spare > 0) {
      untouchedCount += spare;
      untouched += spare * s.areaM2;
    }
  }

  final List<UnplacedPiece> unplaced = <UnplacedPiece>[];
  int unplacedCount = 0;
  for (final PieceSpec p in input.pieces) {
    if (p.quantity <= 0) continue;
    final int placedN = placedByPiece[p.id] ?? 0;
    final int missing = p.quantity - placedN;
    if (missing > 0) {
      unplacedCount += missing;
      unplaced.add(UnplacedPiece(
        pieceId: p.id,
        label: p.label,
        missingQty: missing,
        reason: _reason2d(p, input, openedBySpec),
      ));
    }
  }

  final PlanMetrics metrics = buildMetrics(
    mode: CutMode.cut2d,
    usedStock: usedStock,
    parts: parts,
    kerfLoss: kerfLoss,
    trimLoss: trimLoss,
    nonReusableWaste: waste,
    reusableOffcut: offcutArea,
    untouchedStock: untouched,
    untouchedCount: untouchedCount,
    usedCount: usedCount,
    unplacedCount: unplacedCount,
    offcutCount: offcuts.length,
    openedStocks: <StockSpec>[
      for (final MapEntry<String, int> e in openedBySpec.entries)
        for (int i = 0; i < e.value; i++)
          input.stocks.firstWhere((StockSpec s) => s.id == e.key),
    ],
  );

  double conservation = 0;
  for (final _Sheet sheet in sheets) {
    if (sheet.parts.isEmpty) continue;
    final double sheetArea = sheet.stock.widthM * sheet.stock.heightM;
    double sheetParts = 0;
    for (final PiecePlacement p in sheet.parts) {
      sheetParts += p.wM * p.hM;
    }
    double sheetOff = 0, sheetWaste = 0;
    for (final _FreeRect f in sheet.free) {
      if (f.w <= 0 || f.h <= 0) continue;
      if (f.w >= c.minOffcutM - 1e-12 && f.h >= c.minOffcutM - 1e-12) {
        sheetOff += f.w * f.h;
      } else {
        sheetWaste += f.w * f.h;
      }
    }
    final double sheetTrim =
        sheetArea - (sheet.stock.widthM - 2 * c.trimM) * (sheet.stock.heightM - 2 * c.trimM);
    final double err = (sheetArea -
            (sheetTrim + sheetParts + sheet.kerfBandArea + sheetOff + sheetWaste))
        .abs();
    conservation = math.max(conservation, err);
  }

  return CutPlanResult(
    mode: CutMode.cut2d,
    strategy: strategy,
    solverVersion: kCutSolverVersion,
    placements: placements,
    offcuts: offcuts,
    cutSteps: steps,
    unplaced: unplaced,
    metrics: metrics,
    complete: unplacedCount == 0,
    limitations: <String>[
      'Rectangular parts only — irregular polygon nesting is Phase 08.',
      'Corner-split allocator: every layout is guillotine-feasible; '
          'disabling the guillotine constraint relaxes validation only.',
      'Bounded deterministic heuristic ($strategy); not a proof of global '
          'optimality.',
      'Kerf bands are consumed inside each part block (slivers narrower '
          'than kerf are absorbed, never left as strips).',
    ],
    conservationError: conservation,
  );
}

String _reason2d(PieceSpec p, CutJobInput input, Map<String, int> opened) {
  final CutConstraints c = input.constraints;
  bool anyCompatible = false;
  bool fitsSomewhere = false;
  bool fitsOnlyRotated = false;
  for (final StockSpec s in input.stocks) {
    if (!s.compatibleWith(p)) continue;
    anyCompatible = true;
    if (s.quantity > (opened[s.id] ?? 0) && _canEverFit(s, p, c)) {
      fitsSomewhere = true;
    }
    // Would the sheet geometry fit if rotation were permitted? This must
    // also consider opened sheets, not only unopened stock quantities.
    final double uw = s.widthM - 2 * c.trimM;
    final double uh = s.heightM - 2 * c.trimM;
    if (uw > 0 &&
        uh > 0 &&
        p.heightM <= uw + 1e-12 &&
        p.widthM <= uh + 1e-12 &&
        !(p.widthM <= uw + 1e-12 && p.heightM <= uh + 1e-12)) {
      fitsOnlyRotated = true;
    }
  }
  if (!anyCompatible) return 'No compatible stock (material/profile).';
  if (!fitsSomewhere) {
    if (fitsOnlyRotated && c.grainMarked && p.grainSensitive) {
      return 'Grain-locked part can only fit rotated — grain forbids it.';
    }
    if (fitsOnlyRotated && !p.allowRotation) {
      return 'Part fits only rotated — rotation is restricted.';
    }
    if (fitsOnlyRotated && !c.rotationAllowed) {
      return 'Part fits only rotated — rotation is disabled for this job.';
    }
    return 'Larger than every available compatible sheet.';
  }
  if (c.grainMarked && p.grainSensitive && !p.allowRotation) {
    return 'Grain-locked part cannot be rotated to fit.';
  }
  return 'Stock quantities exhausted.';
}
