/// Phase 05 cutting domain: job inputs, plan results and the accounting
/// types every solver, validator, export and screen shares.
///
/// All dimensions are SI metres. Entered units are a UI concern; the
/// solvers never see them. Every id (stock, piece, plan) is stable and
/// survives save/reopen/duplicate so exports and stock movements can
/// reference the same rows years later.
library;

/// Three job families. `cutPolygon` (Phase 08) nests irregular closed
/// contours on sheets through the SAME job/stock/constraint/plan types —
/// an extension of this system, never a second one. Guillotine planning
/// does not apply to polygon jobs (no cutting sequence is claimed).
enum CutMode { cut1d, cut2d, cutPolygon }

/// What kind of stock a specification describes. The setup screen, the
/// CSV/PDF exporters and the tests all tag specs with it; the solvers
/// themselves run on [CutMode] and geometry. (Phase 06 additive fix:
/// the enum and the [StockSpec.kind] field were referenced by every
/// call site but missing from this file — same gap as
/// [CutJobInput.name]/[units].)
enum StockKind { bar, rod, pipe, tube, sheet, plate }

/// One stock specification — a bar/rod/pipe/tube length (1D) or a sheet
/// (2D). Also represents a reusable offcut when [isOffcut] is true
/// (geometry taken from the consumed stock it came from).
class StockSpec {
  const StockSpec({
    required this.id,
    required this.label,
    required this.kind,
    this.materialId = '',
    this.profileType = '',
    this.lengthM = 0,
    this.widthM = 0,
    this.heightM = 0,
    this.thicknessM = 0,
    this.quantity = 1,
    this.unitCost,
    this.currency = '',
    this.sourcePlanId,
    this.isOffcut = false,
  });

  final String id;
  final String label;

  /// Which family this spec belongs to — displayed and exported, never
  /// used to pick a solver (that is [CutJobInput.mode]).
  final StockKind kind;

  /// Material compatibility key (`astm-a36`, …) or '' for any.
  final String materialId;

  /// `bar` | `rod` | `pipe` | `tube` | `sheet` | `plate` | '' — 1D
  /// profiles must match between piece and stock when both are set.
  final String profileType;

  /// 1D stock length (m). 0 for sheets.
  final double lengthM;

  /// 2D sheet size (m). 0 for bars.
  final double widthM;
  final double heightM;
  final double thicknessM;

  /// How many of this specification are available.
  final int quantity;

  /// Per-piece cost in [currency] when known — cost estimates stay null
  /// when any consumed stock lacks a cost.
  final double? unitCost;
  final String currency;

  /// For offcuts: the plan whose consumption produced this remnant.
  final String? sourcePlanId;
  final bool isOffcut;

  double get areaM2 => widthM * heightM;

  bool compatibleWith(PieceSpec p) {
    if (materialId.isNotEmpty &&
        p.materialId.isNotEmpty &&
        materialId != p.materialId) {
      return false;
    }
    if (profileType.isNotEmpty &&
        p.profileType.isNotEmpty &&
        profileType != p.profileType) {
      return false;
    }
    return true;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'label': label,
        'kind': kind.name,
        'materialId': materialId,
        'profileType': profileType,
        'lengthM': lengthM,
        'widthM': widthM,
        'heightM': heightM,
        'thicknessM': thicknessM,
        'quantity': quantity,
        'unitCost': unitCost,
        'currency': currency,
        'sourcePlanId': sourcePlanId,
        'isOffcut': isOffcut,
      };

  factory StockSpec.fromJson(Map<String, Object?> j) => StockSpec(
        id: j['id']! as String,
        label: (j['label'] ?? '') as String,
        // Legacy payloads never stored `kind` — derive it the same way the
        // UI always distinguished the two shapes (a length means bar).
        kind: j['kind'] is String
            ? StockKind.values.firstWhere(
                (StockKind k) => k.name == j['kind'],
                orElse: () => ((j['lengthM'] as num?)?.toDouble() ?? 0) > 0
                    ? StockKind.bar
                    : StockKind.sheet,
              )
            : ((j['lengthM'] as num?)?.toDouble() ?? 0) > 0
                ? StockKind.bar
                : StockKind.sheet,
        materialId: (j['materialId'] ?? '') as String,
        profileType: (j['profileType'] ?? '') as String,
        lengthM: (j['lengthM'] as num?)?.toDouble() ?? 0,
        widthM: (j['widthM'] as num?)?.toDouble() ?? 0,
        heightM: (j['heightM'] as num?)?.toDouble() ?? 0,
        thicknessM: (j['thicknessM'] as num?)?.toDouble() ?? 0,
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        unitCost: (j['unitCost'] as num?)?.toDouble(),
        currency: (j['currency'] ?? '') as String,
        sourcePlanId: j['sourcePlanId'] as String?,
        isOffcut: (j['isOffcut'] ?? false) as bool,
      );
}

/// One requested row: a label, geometry, quantity and constraints.
class PieceSpec {
  const PieceSpec({
    required this.id,
    required this.label,
    this.lengthM = 0,
    this.widthM = 0,
    this.heightM = 0,
    this.quantity = 1,
    this.allowRotation = true,
    this.grainSensitive = false,
    this.materialId = '',
    this.profileType = '',
    this.polygon,
    this.holes,
  });

  final String id;
  final String label;

  /// 1D cut length (m).
  final double lengthM;

  /// 2D part size (m).
  final double widthM;
  final double heightM;

  final int quantity;

  /// 2D: the part may be placed rotated (still subject to grain rules).
  final bool allowRotation;

  /// 2D: grain-locked parts never rotate on grain-marked stock.
  final bool grainSensitive;

  final String materialId;
  final String profileType;

  /// Irregular outline for `cutPolygon` jobs: outer contour vertices as
  /// `[x, y, x, y, …]` in METRES (SI, like every other dimension here).
  /// Closed implicitly (last→first). Holes are separate rings. Null for
  /// 1D/2D rectangle jobs.
  final List<double>? polygon;

  /// Hole rings in the same flat `[x, y, …]` metre format. Phase 08
  /// NEVER nests other parts inside a hole (conservative occupancy —
  /// the outer contour fully occupies its footprint; disclosed in the
  /// plan limitations). Holes still subtract from part area for
  /// utilisation and are drawn on results.
  final List<List<double>>? holes;

  /// True when this spec carries a genuine polygon outline.
  bool get hasPolygon =>
      polygon != null && polygon!.length >= 6 && polygon!.length.isEven;

  /// Rectangular bounding area in square metres.
  double get areaM2 => widthM * heightM;

  /// Net part area (m²): outer contour minus holes. For rectangles this
  /// equals [areaM2] — utilisation never uses a bounding box as area.
  double get netAreaM2 {
    if (!hasPolygon) {
      return widthM * heightM;
    }
    final double outer = _signedArea(polygon!).abs();
    double holeArea = 0;
    for (final List<double> h in holes ?? const <List<double>>[]) {
      if (h.length >= 6 && h.length.isEven) {
        holeArea += _signedArea(h).abs();
      }
    }
    return outer - holeArea;
  }

  static double _signedArea(List<double> pts) {
    double a = 0;
    final int n = pts.length ~/ 2;
    for (int i = 0; i < n; i++) {
      final int j = (i + 1) % n;
      a += pts[i * 2] * pts[j * 2 + 1] - pts[j * 2] * pts[i * 2 + 1];
    }
    return a / 2;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'label': label,
        'lengthM': lengthM,
        'widthM': widthM,
        'heightM': heightM,
        'quantity': quantity,
        'allowRotation': allowRotation,
        'grainSensitive': grainSensitive,
        'materialId': materialId,
        'profileType': profileType,
        if (polygon != null) 'polygon': polygon,
        if (holes != null) 'holes': holes,
      };

  factory PieceSpec.fromJson(Map<String, Object?> j) => PieceSpec(
        id: j['id']! as String,
        label: (j['label'] ?? '') as String,
        lengthM: (j['lengthM'] as num?)?.toDouble() ?? 0,
        widthM: (j['widthM'] as num?)?.toDouble() ?? 0,
        heightM: (j['heightM'] as num?)?.toDouble() ?? 0,
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        allowRotation: (j['allowRotation'] ?? true) as bool,
        grainSensitive: (j['grainSensitive'] ?? false) as bool,
        materialId: (j['materialId'] ?? '') as String,
        profileType: (j['profileType'] ?? '') as String,
        polygon: (j['polygon'] as List<Object?>?)
            ?.map((Object? v) => (v! as num).toDouble())
            .toList(),
        holes: (j['holes'] as List<Object?>?)
            ?.map((Object? ring) => (ring! as List<Object?>)
                .map((Object? v) => (v! as num).toDouble())
                .toList())
            .toList(),
      );
}

/// Constraints shared by both modes (fields used per mode are noted).
class CutConstraints {
  const CutConstraints({
    this.kerfM = 0,
    this.trimM = 0,
    this.minOffcutM = 0.1,
    this.guillotine = true,
    this.rotationAllowed = true,
    this.grainMarked = false,
    this.spacingM = 0,
  });

  /// Saw-kerf width consumed between adjacent pieces (both modes).
  final double kerfM;

  /// 1D: trim cut at EACH end of every bar. 2D: trim band on EACH edge
  /// of every sheet.
  final double trimM;

  /// 1D: remnant shorter than this is waste, not an offcut. 2D: a
  /// leftover rectangle with either side below this is waste.
  final double minOffcutM;

  /// 2D: layouts must carry a physically feasible guillotine sequence.
  final bool guillotine;

  /// 2D master switch; per-part [PieceSpec.allowRotation] also applies.
  final bool rotationAllowed;

  /// 2D: stock runs with grain — grain-sensitive parts never rotate.
  final bool grainMarked;

  /// Polygon mode (Phase 08): extra spacing between parts ON TOP of the
  /// kerf. The required edge gap is `kerfM + spacingM`. 0 by default so
  /// legacy payloads decode unchanged.
  final double spacingM;

  Map<String, Object?> toJson() => <String, Object?>{
        'kerfM': kerfM,
        'trimM': trimM,
        'minOffcutM': minOffcutM,
        'guillotine': guillotine,
        'rotationAllowed': rotationAllowed,
        'grainMarked': grainMarked,
        'spacingM': spacingM,
      };

  factory CutConstraints.fromJson(Map<String, Object?> j) => CutConstraints(
        kerfM: (j['kerfM'] as num?)?.toDouble() ?? 0,
        trimM: (j['trimM'] as num?)?.toDouble() ?? 0,
        minOffcutM: (j['minOffcutM'] as num?)?.toDouble() ?? 0.1,
        guillotine: (j['guillotine'] ?? true) as bool,
        rotationAllowed: (j['rotationAllowed'] ?? true) as bool,
        grainMarked: (j['grainMarked'] ?? false) as bool,
        spacingM: (j['spacingM'] as num?)?.toDouble() ?? 0,
      );
}

/// The complete solver input for one optimization run.
class CutJobInput {
  const CutJobInput({
    required this.mode,
    required this.stocks,
    required this.pieces,
    this.constraints = const CutConstraints(),
    this.name = '',
    this.units = 'mm',
  });

  final CutMode mode;
  final List<StockSpec> stocks;
  final List<PieceSpec> pieces;
  final CutConstraints constraints;

  /// Job label and display units — captured at setup and carried with the
  /// payload so a reopen shows the same caption the run did. Both were
  /// always written by `savePlan` into the `cut_jobs` row; this fields
  /// pair closes the gap where the payload itself lost them (Phase 06
  /// additive fix: `plan_service`, `solver_layout_painter` and the
  /// setup controller all already read/write them).
  final String name;
  final String units;

  Map<String, Object?> toJson() => <String, Object?>{
        'mode': mode == CutMode.cut1d
            ? '1d'
            : (mode == CutMode.cut2d ? '2d' : 'polygon'),
        'name': name,
        'units': units,
        'stocks': stocks.map((StockSpec s) => s.toJson()).toList(),
        'pieces': pieces.map((PieceSpec p) => p.toJson()).toList(),
        'constraints': constraints.toJson(),
      };

  factory CutJobInput.fromJson(Map<String, Object?> j) => CutJobInput(
        mode: switch (j['mode'] as String?) {
          '2d' => CutMode.cut2d,
          'polygon' => CutMode.cutPolygon,
          _ => CutMode.cut1d,
        },
        // Legacy payloads (Phase 05) never carried these — the default
        // keeps them decodable; `savePlan` guards an empty name before it
        // ever reaches the `cut_jobs` min-length check.
        name: (j['name'] as String?) ?? '',
        units: (j['units'] as String?) ?? 'mm',
        stocks: <StockSpec>[
          for (final Object? s in (j['stocks'] as List<Object?>? ?? const <Object?>[]))
            StockSpec.fromJson(s! as Map<String, Object?>),
        ],
        pieces: <PieceSpec>[
          for (final Object? p in (j['pieces'] as List<Object?>? ?? const <Object?>[]))
            PieceSpec.fromJson(p! as Map<String, Object?>),
        ],
        constraints: j['constraints'] == null
            ? const CutConstraints()
            : CutConstraints.fromJson(
                j['constraints']! as Map<String, Object?>),
      );
}

/// One placed piece with explicit coordinates.
///
/// 1D: [xM] is the position from the bar start, [wM] the cut length,
/// [yM]/[hM] are 0 (bar axis only). 2D: top-left corner + size in sheet
/// coordinates, [rotated] marks a 90° placement.
class PiecePlacement {
  const PiecePlacement({
    required this.pieceId,
    required this.label,
    required this.stockSpecId,
    required this.stockOrdinal,
    required this.xM,
    required this.yM,
    required this.wM,
    required this.hM,
    this.rotated = false,
    this.sequenceIndex = 0,
    this.requestIndex = 0,
    this.outlineM,
    this.holesM,
    this.rotationRad = 0,
  });

  final String pieceId;
  final String label;
  final String stockSpecId;

  /// Which opened instance of [stockSpecId] (0-based, stable order of
  /// opening — this is the bar/sheet number shown in the UI).
  final int stockOrdinal;
  final double xM;
  final double yM;
  final double wM;
  final double hM;
  final bool rotated;
  final int sequenceIndex;
  final int requestIndex;

  /// Polygon jobs (Phase 08): the placed outline in SHEET coordinates
  /// as `[x, y, …]` metres — exactly what the solver produced, so the
  /// results painter and the DXF/PDF exports draw the real geometry.
  /// `xM/yM/wM/hM` remain the placement's bounding box (labels, hit
  /// testing); [outlineM] is the authority for shape and area.
  final List<double>? outlineM;
  final List<List<double>>? holesM;

  /// Rotation actually applied, radians CCW about the piece origin.
  final double rotationRad;

  Map<String, Object?> toJson() => <String, Object?>{
        'pieceId': pieceId,
        'label': label,
        'stockSpecId': stockSpecId,
        'stockOrdinal': stockOrdinal,
        'xM': xM,
        'yM': yM,
        'wM': wM,
        'hM': hM,
        'rotated': rotated,
        'sequenceIndex': sequenceIndex,
        'requestIndex': requestIndex,
        if (outlineM != null) 'outlineM': outlineM,
        if (holesM != null) 'holesM': holesM,
        'rotationRad': rotationRad,
      };

  factory PiecePlacement.fromJson(Map<String, Object?> j) => PiecePlacement(
        pieceId: j['pieceId']! as String,
        label: (j['label'] ?? '') as String,
        stockSpecId: j['stockSpecId']! as String,
        stockOrdinal: (j['stockOrdinal'] as num?)?.toInt() ?? 0,
        xM: (j['xM'] as num?)!.toDouble(),
        yM: (j['yM'] as num?)!.toDouble(),
        wM: (j['wM'] as num?)!.toDouble(),
        hM: (j['hM'] as num?)!.toDouble(),
        rotated: (j['rotated'] ?? false) as bool,
        sequenceIndex: (j['sequenceIndex'] as num?)?.toInt() ?? 0,
        requestIndex: (j['requestIndex'] as num?)?.toInt() ?? 0,
        outlineM: (j['outlineM'] as List<Object?>?)
            ?.map((Object? v) => (v! as num).toDouble())
            .toList(),
        holesM: (j['holesM'] as List<Object?>?)
            ?.map((Object? ring) => (ring! as List<Object?>)
                .map((Object? v) => (v! as num).toDouble())
                .toList())
            .toList(),
        rotationRad: (j['rotationRad'] as num?)?.toDouble() ?? 0,
      );
}

/// A reusable remnant left on a consumed stock (or a sub-minimum sliver
/// recorded separately as waste).
class OffcutRecord {
  const OffcutRecord({
    required this.stockSpecId,
    required this.stockOrdinal,
    required this.xM,
    required this.yM,
    required this.wM,
    required this.hM,
  });

  final String stockSpecId;
  final int stockOrdinal;
  final double xM;
  final double yM;
  final double wM;
  final double hM;

  double get areaM2 => wM * hM;

  Map<String, Object?> toJson() => <String, Object?>{
        'stockSpecId': stockSpecId,
        'stockOrdinal': stockOrdinal,
        'xM': xM,
        'yM': yM,
        'wM': wM,
        'hM': hM,
      };

  factory OffcutRecord.fromJson(Map<String, Object?> j) => OffcutRecord(
        stockSpecId: j['stockSpecId']! as String,
        stockOrdinal: (j['stockOrdinal'] as num?)?.toInt() ?? 0,
        xM: (j['xM'] as num?)!.toDouble(),
        yM: (j['yM'] as num?)!.toDouble(),
        wM: (j['wM'] as num?)!.toDouble(),
        hM: (j['hM'] as num?)!.toDouble(),
      );
}

/// One executed cut (2D guillotine sequence; 1D uses bar cut positions).
class CutStep {
  const CutStep({
    required this.orientation, // 'v' | 'h'
    required this.positionM,
    required this.xM,
    required this.yM,
    required this.lengthM,
    required this.stockSpecId,
    required this.stockOrdinal,
  });

  final String orientation;
  final double positionM;
  final double xM;
  final double yM;
  final double lengthM;
  final String stockSpecId;
  final int stockOrdinal;

  Map<String, Object?> toJson() => <String, Object?>{
        'orientation': orientation,
        'positionM': positionM,
        'xM': xM,
        'yM': yM,
        'lengthM': lengthM,
        'stockSpecId': stockSpecId,
        'stockOrdinal': stockOrdinal,
      };

  factory CutStep.fromJson(Map<String, Object?> j) => CutStep(
        orientation: j['orientation']! as String,
        positionM: (j['positionM'] as num).toDouble(),
        xM: (j['xM'] as num?)?.toDouble() ?? 0,
        yM: (j['yM'] as num?)?.toDouble() ?? 0,
        lengthM: (j['lengthM'] as num?)?.toDouble() ?? 0,
        stockSpecId: (j['stockSpecId'] ?? '') as String,
        stockOrdinal: (j['stockOrdinal'] as num?)?.toInt() ?? 0,
      );
}

/// A piece that could not be placed, with the shortfall quantity.
class UnplacedPiece {
  const UnplacedPiece({
    required this.pieceId,
    required this.label,
    required this.missingQty,
    required this.reason,
  });

  final String pieceId;
  final String label;
  final int missingQty;
  final String reason;

  Map<String, Object?> toJson() => <String, Object?>{
        'pieceId': pieceId,
        'label': label,
        'missingQty': missingQty,
        'reason': reason,
      };

  factory UnplacedPiece.fromJson(Map<String, Object?> j) => UnplacedPiece(
        pieceId: j['pieceId']! as String,
        label: (j['label'] ?? '') as String,
        missingQty: (j['missingQty'] as num?)?.toInt() ?? 0,
        reason: (j['reason'] ?? '') as String,
      );
}

/// Material accounting for one plan.
///
/// Denominators (documented, tested):
///  * [utilization] = parts / **used stock** (never untouched stock).
///  * [wasteFraction] = non-reusable waste / used stock; waste includes
///    kerf, trim and sub-minimum slivers, and **excludes** reusable
///    offcuts (they are inventory, counted once).
///  * untouched stock is reported separately and appears in no ratio.
class PlanMetrics {
  const PlanMetrics({
    required this.usedStockCount,
    required this.usedStockM,
    required this.partsM,
    required this.kerfLossM,
    required this.trimLossM,
    required this.nonReusableWasteM,
    required this.reusableOffcutM,
    required this.untouchedStockCount,
    required this.untouchedStockM,
    required this.unplacedCount,
    required this.utilization,
    required this.wasteFraction,
    required this.offcutCount,
    this.estimatedCost,
    this.currency = '',
  });

  final int usedStockCount;
  final double usedStockM; // length (1D) or area (2D)
  final double partsM;
  final double kerfLossM;
  final double trimLossM;
  final double nonReusableWasteM;
  final double reusableOffcutM;
  final int untouchedStockCount;
  final double untouchedStockM;
  final int unplacedCount;
  final double utilization; // parts / usedStock
  final double wasteFraction; // nonReusableWaste / usedStock
  final int offcutCount;

  /// Null unless every consumed stock carried a unit cost.
  final double? estimatedCost;
  final String currency;

  Map<String, Object?> toJson() => <String, Object?>{
        'usedStockCount': usedStockCount,
        'usedStockM': usedStockM,
        'partsM': partsM,
        'kerfLossM': kerfLossM,
        'trimLossM': trimLossM,
        'nonReusableWasteM': nonReusableWasteM,
        'reusableOffcutM': reusableOffcutM,
        'untouchedStockCount': untouchedStockCount,
        'untouchedStockM': untouchedStockM,
        'unplacedCount': unplacedCount,
        'utilization': utilization,
        'wasteFraction': wasteFraction,
        'offcutCount': offcutCount,
        'estimatedCost': estimatedCost,
        'currency': currency,
      };

  factory PlanMetrics.fromJson(Map<String, Object?> j) => PlanMetrics(
        usedStockCount: (j['usedStockCount'] as num?)?.toInt() ?? 0,
        usedStockM: (j['usedStockM'] as num?)?.toDouble() ?? 0,
        partsM: (j['partsM'] as num?)?.toDouble() ?? 0,
        kerfLossM: (j['kerfLossM'] as num?)?.toDouble() ?? 0,
        trimLossM: (j['trimLossM'] as num?)?.toDouble() ?? 0,
        nonReusableWasteM: (j['nonReusableWasteM'] as num?)?.toDouble() ?? 0,
        reusableOffcutM: (j['reusableOffcutM'] as num?)?.toDouble() ?? 0,
        untouchedStockCount: (j['untouchedStockCount'] as num?)?.toInt() ?? 0,
        untouchedStockM: (j['untouchedStockM'] as num?)?.toDouble() ?? 0,
        unplacedCount: (j['unplacedCount'] as num?)?.toInt() ?? 0,
        utilization: (j['utilization'] as num?)?.toDouble() ?? 0,
        wasteFraction: (j['wasteFraction'] as num?)?.toDouble() ?? 0,
        offcutCount: (j['offcutCount'] as num?)?.toInt() ?? 0,
        estimatedCost: (j['estimatedCost'] as num?)?.toDouble(),
        currency: (j['currency'] ?? '') as String,
      );
}

/// The solver's complete, honest output.
class CutPlanResult {
  const CutPlanResult({
    required this.mode,
    required this.strategy,
    required this.solverVersion,
    required this.placements,
    required this.offcuts,
    required this.cutSteps,
    required this.unplaced,
    required this.metrics,
    required this.complete,
    required this.limitations,
    required this.conservationError,
  });

  final CutMode mode;
  final String strategy;
  final int solverVersion;
  final List<PiecePlacement> placements;
  final List<OffcutRecord> offcuts;
  final List<CutStep> cutSteps;
  final List<UnplacedPiece> unplaced;
  final PlanMetrics metrics;

  /// True only when every requested piece found a place.
  final bool complete;
  final List<String> limitations;

  /// |used stock − parts − kerf − trim − waste − offcut| in metres or
  /// square metres — must stay within [kConservationTol].
  final double conservationError;

  Map<String, Object?> toJson() => <String, Object?>{
        'mode': mode == CutMode.cut1d
            ? '1d'
            : (mode == CutMode.cut2d ? '2d' : 'polygon'),
        'strategy': strategy,
        'solverVersion': solverVersion,
        'placements': placements.map((PiecePlacement p) => p.toJson()).toList(),
        'offcuts': offcuts.map((OffcutRecord o) => o.toJson()).toList(),
        'cutSteps': cutSteps.map((CutStep c) => c.toJson()).toList(),
        'unplaced': unplaced.map((UnplacedPiece u) => u.toJson()).toList(),
        'metrics': metrics.toJson(),
        'complete': complete,
        'limitations': limitations,
        'conservationError': conservationError,
      };

  factory CutPlanResult.fromJson(Map<String, Object?> j) => CutPlanResult(
        mode: switch (j['mode'] as String?) {
          '2d' => CutMode.cut2d,
          'polygon' => CutMode.cutPolygon,
          _ => CutMode.cut1d,
        },
        strategy: (j['strategy'] ?? '') as String,
        solverVersion: (j['solverVersion'] as num?)?.toInt() ?? 0,
        placements: <PiecePlacement>[
          for (final Object? p in (j['placements'] as List<Object?>? ?? const <Object?>[]))
            PiecePlacement.fromJson(p! as Map<String, Object?>),
        ],
        offcuts: <OffcutRecord>[
          for (final Object? o in (j['offcuts'] as List<Object?>? ?? const <Object?>[]))
            OffcutRecord.fromJson(o! as Map<String, Object?>),
        ],
        cutSteps: <CutStep>[
          for (final Object? c in (j['cutSteps'] as List<Object?>? ?? const <Object?>[]))
            CutStep.fromJson(c! as Map<String, Object?>),
        ],
        unplaced: <UnplacedPiece>[
          for (final Object? u in (j['unplaced'] as List<Object?>? ?? const <Object?>[]))
            UnplacedPiece.fromJson(u! as Map<String, Object?>),
        ],
        metrics: j['metrics'] == null
            ? const PlanMetrics(
                usedStockCount: 0,
                usedStockM: 0,
                partsM: 0,
                kerfLossM: 0,
                trimLossM: 0,
                nonReusableWasteM: 0,
                reusableOffcutM: 0,
                untouchedStockCount: 0,
                untouchedStockM: 0,
                unplacedCount: 0,
                utilization: 0,
                wasteFraction: 0,
                offcutCount: 0,
              )
            : PlanMetrics.fromJson(j['metrics']! as Map<String, Object?>),
        complete: (j['complete'] ?? false) as bool,
        limitations: <String>[
          for (final Object? l in (j['limitations'] as List<Object?>? ?? const <Object?>[]))
            l! as String,
        ],
        conservationError: (j['conservationError'] as num?)?.toDouble() ?? 0,
      );
}

/// Conservation tolerance (m or m²) accepted by validators.
const double kConservationTol = 1e-6;

/// Solver build tag recorded in every plan.
const int kCutSolverVersion = 1;

/// Bounded work guard: refuse jobs whose expanded piece count exceeds
/// this (protects the isolate and the UI from pathological inputs).
const int kMaxExpandedPieces = 20000;

/// Bounded work guard: opened stock instances per plan.
const int kMaxOpenedStocks = 4000;
