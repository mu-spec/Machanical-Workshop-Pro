/// Deterministic 1D cutting solver (bars, rods, pipes, tubes).
///
/// Model (documented once, tested by conservation):
///  * every bar reserves [CutConstraints.trimM] at EACH end →
///    `usable = L − 2·trim`;
///  * pieces sit in the usable band with [CutConstraints.kerfM] after
///    EVERY piece (k−1 inter-piece kerfs + 1 final freeing kerf):
///    `Σlen + kerf·k ≤ usable`;
///  * `kerfLoss = kerf·k`, `trimLoss = 2·trim`, and the remaining usable
///    band is the remnant — credited as a reusable offcut when
///    `≥ minOffcutM`, otherwise recorded as non-reusable waste;
///  * conservation per bar: `parts + kerf + trim + (offcut|waste) = L`.
///
/// Strategies are bounded heuristics — first-fit decreasing (`ffd`),
/// best-fit decreasing (`bfd`) and next-fit decreasing (`nf`). They are
/// deterministic (stable orders on −length then id) and **never claim
/// global optimality**. Straight cuts only: angled ends are not
/// supported in this build.
library;

import 'cut_types.dart';

/// Marker for 1D crosscuts in [CutStep.orientation].
const String kCutCross = 'x';

CutPlanResult? solve1d(
  CutJobInput input, {
  required String strategy,
  bool Function()? shouldStop,
}) {
  if (input.mode != CutMode.cut1d) {
    throw ArgumentError('solve1d requires mode=cut1d');
  }
  final CutConstraints c = input.constraints;
  final List<_Demand> demand = <_Demand>[];
  final List<PieceSpec> pieces = List<PieceSpec>.from(input.pieces)
    ..sort((PieceSpec a, PieceSpec b) {
      final int byLen = b.lengthM.compareTo(a.lengthM);
      return byLen != 0 ? byLen : a.id.compareTo(b.id);
    });
  int expanded = 0;
  for (final PieceSpec p in pieces) {
    if (p.quantity <= 0) continue;
    expanded += p.quantity;
    demand.add(_Demand(p, p.quantity));
  }
  if (expanded > kMaxExpandedPieces) {
    return null; // bounded work guard — caller reports the refusal
  }

  final List<_Bar> open = <_Bar>[];
  int openedTotal = 0;
  final Map<String, int> openedBySpec = <String, int>{};
  final Map<String, int> placedByPiece = <String, int>{};
  bool stopped = false;

  // Stock instances are opened smallest-first (length, then id) so each
  // piece lands in the tightest compatible specification.
  final List<StockSpec> stockOrder = List<StockSpec>.from(input.stocks)
    ..sort((StockSpec a, StockSpec b) {
      final int byLen = a.lengthM.compareTo(b.lengthM);
      return byLen != 0 ? byLen : a.id.compareTo(b.id);
    });

  int unitsDone = 0;
  for (final _Demand d in demand) {
    for (int i = 0; i < d.qty; i++) {
      if ((unitsDone++ & 0xFF) == 0 && shouldStop?.call() == true) {
        stopped = true;
        break;
      }
      final PieceSpec p = d.piece;
      bool placed = false;

      // 1) existing open bars, per strategy.
      if (strategy == 'nf') {
        if (open.isNotEmpty) {
          final _Bar bar = open.last;
          if (_fits(bar, p, c) && bar.stock.compatibleWith(p)) {
            _add(bar, p, c);
            placed = true;
          }
        }
      } else {
        _Bar? target;
        for (final _Bar bar in open) {
          if (!bar.stock.compatibleWith(p) || !_fits(bar, p, c)) continue;
          if (strategy == 'bfd') {
            if (target == null || _remaining(bar, c) < _remaining(target, c)) {
              target = bar; // tightest remaining capacity that still fits
            }
          } else {
            target = bar; // ffd: first fit in opening order
            break;
          }
        }
        if (target != null) {
          _add(target, p, c);
          placed = true;
        }
      }

      // 2) open the smallest compatible stock with spare quantity.
      if (!placed && openedTotal < kMaxOpenedStocks) {
        for (final StockSpec s in stockOrder) {
          if (s.quantity <= (openedBySpec[s.id] ?? 0)) continue;
          if (!s.compatibleWith(p)) continue;
          final double usable = s.lengthM - 2 * c.trimM;
          if (usable < p.lengthM + c.kerfM) continue; // never fits empty
          final _Bar bar = _Bar(s, openedBySpec[s.id] ?? 0);
          openedBySpec[s.id] = (openedBySpec[s.id] ?? 0) + 1;
          openedTotal++;
          open.add(bar);
          _add(bar, p, c);
          placed = true;
          break;
        }
      }

      if (!placed) {
        // record shortfall at the end (grouped below)
      } else {
        placedByPiece[p.id] = (placedByPiece[p.id] ?? 0) + 1;
      }
    }
    if (stopped) break;
  }
  if (stopped) return null;

  return _assemble(input, strategy, open, openedBySpec, placedByPiece, demand);
}

class _Demand {
  _Demand(this.piece, this.qty);
  final PieceSpec piece;
  final int qty;
}

class _Bar {
  _Bar(this.stock, this.ordinal);
  final StockSpec stock;
  final int ordinal;
  final List<PieceSpec> placed = <PieceSpec>[];
  double lenSum = 0;
}

double _usable(_Bar b, CutConstraints c) => b.stock.lengthM - 2 * c.trimM;

double _remaining(_Bar b, CutConstraints c) =>
    _usable(b, c) - b.lenSum - c.kerfM * b.placed.length;

bool _fits(_Bar b, PieceSpec p, CutConstraints c) =>
    b.lenSum + p.lengthM + c.kerfM * (b.placed.length + 1) <= _usable(b, c) + 1e-12;

void _add(_Bar b, PieceSpec p, CutConstraints c) {
  b.placed.add(p);
  b.lenSum += p.lengthM;
}

CutPlanResult _assemble(
  CutJobInput input,
  String strategy,
  List<_Bar> open,
  Map<String, int> openedBySpec,
  Map<String, int> placedByPiece,
  List<_Demand> demand,
) {
  final CutConstraints c = input.constraints;
  final List<PiecePlacement> placements = <PiecePlacement>[];
  final List<OffcutRecord> offcuts = <OffcutRecord>[];
  final List<CutStep> steps = <CutStep>[];

  double parts = 0, kerfLoss = 0, trimLoss = 0, waste = 0, offcutM = 0;
  double usedStock = 0;

  for (final _Bar bar in open) {
    final double L = bar.stock.lengthM;
    final double usable = L - 2 * c.trimM;
    final int kCount = bar.placed.length;
    if (kCount == 0) continue;
    usedStock += L;
    parts += bar.lenSum;
    final double kerfTotal = c.kerfM * kCount;
    kerfLoss += kerfTotal;
    trimLoss += 2 * c.trimM;
    final double remnant = usable - bar.lenSum - kerfTotal;

    // This bar's cuts occupy [base, base + kCount] after the trim cut is
    // inserted at base — trim cut first, then one freeing cut per piece.
    final int base = steps.length;

    // positions: start at trim, kerf after every piece.
    double cursor = c.trimM;
    for (int i = 0; i < kCount; i++) {
      final PieceSpec p = bar.placed[i];
      placements.add(PiecePlacement(
        pieceId: p.id,
        label: p.label,
        stockSpecId: bar.stock.id,
        stockOrdinal: bar.ordinal,
        xM: cursor,
        yM: 0,
        wM: p.lengthM,
        hM: 0,
        sequenceIndex: base + i + 2, // 1-based; trim cut is base + 1
        requestIndex: input.pieces.indexWhere((PieceSpec q) => q.id == p.id),
      ));
      cursor += p.lengthM;
      // freeing cut for this piece (kerf centred after the piece).
      steps.add(CutStep(
        orientation: kCutCross,
        positionM: cursor + c.kerfM / 2,
        xM: cursor + c.kerfM / 2,
        yM: 0,
        lengthM: 0,
        stockSpecId: bar.stock.id,
        stockOrdinal: bar.ordinal,
      ));
      cursor += c.kerfM;
    }
    // Leading trim cut — inserted before this bar's freeing cuts.
    steps.insert(
      base,
      CutStep(
        orientation: kCutCross,
        positionM: c.trimM,
        xM: c.trimM,
        yM: 0,
        lengthM: 0,
        stockSpecId: bar.stock.id,
        stockOrdinal: bar.ordinal,
      ),
    );

    if (remnant >= c.minOffcutM - 1e-12 && remnant > 0) {
      offcutM += remnant;
      offcuts.add(OffcutRecord(
        stockSpecId: bar.stock.id,
        stockOrdinal: bar.ordinal,
        xM: cursor,
        yM: 0,
        wM: remnant,
        hM: 0,
      ));
    } else if (remnant > 0) {
      waste += remnant;
    }
  }

  // Untouched stock: specifications (or spare quantities) never opened.
  double untouched = 0;
  int untouchedCount = 0;
  for (final StockSpec s in input.stocks) {
    final int spare = s.quantity - (openedBySpec[s.id] ?? 0);
    if (spare > 0) {
      untouchedCount += spare;
      untouched += spare * s.lengthM;
    }
  }

  final List<UnplacedPiece> unplaced = <UnplacedPiece>[];
  int unplacedCount = 0;
  for (final _Demand d in demand) {
    final int placedN = placedByPiece[d.piece.id] ?? 0;
    final int missing = d.qty - placedN;
    if (missing > 0) {
      unplacedCount += missing;
      unplaced.add(UnplacedPiece(
        pieceId: d.piece.id,
        label: d.piece.label,
        missingQty: missing,
        reason: _reason(d.piece, input, openedBySpec),
      ));
    }
  }

  final PlanMetrics metrics = buildMetrics(
    mode: CutMode.cut1d,
    usedStock: usedStock,
    parts: parts,
    kerfLoss: kerfLoss,
    trimLoss: trimLoss,
    nonReusableWaste: waste,
    reusableOffcut: offcutM,
    untouchedStock: untouched,
    untouchedCount: untouchedCount,
    usedCount: open.where((_Bar b) => b.placed.isNotEmpty).length,
    unplacedCount: unplacedCount,
    offcutCount: offcuts.length,
    openedStocks: <StockSpec>[
      for (final MapEntry<String, int> e in openedBySpec.entries)
        for (int i = 0; i < e.value; i++)
          input.stocks.firstWhere((StockSpec s) => s.id == e.key),
    ],
  );

  final double conservation = (usedStock -
          (parts + kerfLoss + trimLoss + waste + offcutM))
      .abs();

  return CutPlanResult(
    mode: CutMode.cut1d,
    strategy: strategy,
    solverVersion: kCutSolverVersion,
    placements: placements,
    offcuts: offcuts,
    cutSteps: steps,
    unplaced: unplaced,
    metrics: metrics,
    complete: unplacedCount == 0,
    limitations: <String>[
      'Straight crosscuts only — angled ends are not supported in this build.',
      'Bounded deterministic heuristic ($strategy); not a proof of global '
          'optimality.',
      'Offcut credit is the remaining usable length after trim and kerf '
          '(the physical remnant plus trailing trim band is not credited).',
    ],
    conservationError: conservation,
  );
}

String _reason(PieceSpec p, CutJobInput input, Map<String, int> opened) {
  bool anyCompatible = false;
  bool fitsSomewhere = false;
  final double kerf = input.constraints.kerfM;
  final double trim = input.constraints.trimM;
  for (final StockSpec s in input.stocks) {
    if (!s.compatibleWith(p)) continue;
    anyCompatible = true;
    if (s.quantity <= (opened[s.id] ?? 0)) continue;
    if (s.lengthM - 2 * trim >= p.lengthM + kerf) fitsSomewhere = true;
  }
  if (!anyCompatible) return 'No compatible stock (material/profile).';
  if (!fitsSomewhere) return 'Longer than every available compatible stock.';
  return 'Stock quantities exhausted.';
}

/// Shared metric builder — denominators are documented on [PlanMetrics].
PlanMetrics buildMetrics({
  required CutMode mode,
  required double usedStock,
  required double parts,
  required double kerfLoss,
  required double trimLoss,
  required double nonReusableWaste,
  required double reusableOffcut,
  required double untouchedStock,
  required int untouchedCount,
  required int usedCount,
  required int unplacedCount,
  required int offcutCount,
  required List<StockSpec> openedStocks,
}) {
  final double utilization = usedStock > 0 ? parts / usedStock : 0;
  final double wasteFraction = usedStock > 0
      ? (kerfLoss + trimLoss + nonReusableWaste) / usedStock
      : 0;
  double? cost;
  String currency = '';
  bool costKnown = openedStocks.isNotEmpty;
  double sum = 0;
  for (final StockSpec s in openedStocks) {
    if (s.unitCost == null || s.currency.isEmpty) {
      costKnown = false;
      break;
    }
    if (currency.isEmpty) currency = s.currency;
    else if (currency != s.currency) {
      costKnown = false;
      break;
    }
    sum += s.unitCost!;
  }
  cost = costKnown ? sum : null;
  return PlanMetrics(
    usedStockCount: usedCount,
    usedStockM: usedStock,
    partsM: parts,
    kerfLossM: kerfLoss,
    trimLossM: trimLoss,
    nonReusableWasteM: nonReusableWaste,
    reusableOffcutM: reusableOffcut,
    untouchedStockCount: untouchedCount,
    untouchedStockM: untouchedStock,
    unplacedCount: unplacedCount,
    utilization: utilization,
    wasteFraction: wasteFraction,
    offcutCount: offcutCount,
    estimatedCost: cost,
    currency: costKnown ? currency : '',
  );
}
