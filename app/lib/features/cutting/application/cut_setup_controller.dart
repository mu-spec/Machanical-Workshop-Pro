/// Cut job setup state (m48/mcut-pieces): mode, constraints, stock
/// specs, piece rows with stable ids, bounded CSV import preview and
/// the field validation the Optimize button enforces.
///
/// Pure Riverpod; no Flutter imports.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/id.dart';
import '../domain/cut_types.dart';
import '../domain/csv_io.dart';

/// One editable piece row. [id] is stable for the row's whole life —
/// renaming or editing never changes it, which is what lets a saved
/// plan's placements keep matching the setup after edits.
class PieceRow {
  const PieceRow({
    required this.id,
    required this.label,
    required this.lengthText,
    required this.widthText,
    required this.heightText,
    required this.quantityText,
    required this.materialId,
    required this.allowRotation,
    required this.grainSensitive,
  });

  final String id;
  final String label;
  final String lengthText; // 1D
  final String widthText; // 2D
  final String heightText; // 2D
  final String quantityText;
  final String materialId;
  final bool allowRotation;
  final bool grainSensitive;

  PieceRow copyWith({
    String? label,
    String? lengthText,
    String? widthText,
    String? heightText,
    String? quantityText,
    String? materialId,
    bool? allowRotation,
    bool? grainSensitive,
  }) =>
      PieceRow(
        id: id,
        label: label ?? this.label,
        lengthText: lengthText ?? this.lengthText,
        widthText: widthText ?? this.widthText,
        heightText: heightText ?? this.heightText,
        quantityText: quantityText ?? this.quantityText,
        materialId: materialId ?? this.materialId,
        allowRotation: allowRotation ?? this.allowRotation,
        grainSensitive: grainSensitive ?? this.grainSensitive,
      );
}

/// One editable stock row (sheet or bar).
class StockRow {
  const StockRow({
    required this.id,
    required this.label,
    required this.lengthText,
    required this.widthText,
    required this.heightText,
    required this.quantityText,
    required this.materialId,
    this.unitCostText = '',
  });

  final String id;
  final String label;
  final String lengthText; // bar length (1D) / sheet width (2D shares width)
  final String widthText;
  final String heightText;
  final String quantityText;
  final String materialId;
  final String unitCostText;

  StockRow copyWith({
    String? label,
    String? lengthText,
    String? widthText,
    String? heightText,
    String? quantityText,
    String? materialId,
    String? unitCostText,
  }) =>
      StockRow(
        id: id,
        label: label ?? this.label,
        lengthText: lengthText ?? this.lengthText,
        widthText: widthText ?? this.widthText,
        heightText: heightText ?? this.heightText,
        quantityText: quantityText ?? this.quantityText,
        materialId: materialId ?? this.materialId,
        unitCostText: unitCostText ?? this.unitCostText,
      );
}

class CutSetupState {
  const CutSetupState({
    required this.name,
    required this.mode,
    required this.units,
    required this.trimText,
    required this.kerfText,
    required this.minOffcutText,
    required this.rotationAllowed,
    required this.guillotine,
    required this.grainMarked,
    required this.stocks,
    required this.pieces,
    required this.csvErrors,
    required this.csvPreview,
    this.csvPreviewRaw = '',
  });

  final String name;
  final CutMode mode;
  final String units; // 'mm' | 'in'
  final String trimText;
  final String kerfText;
  final String minOffcutText;
  final bool rotationAllowed;
  final bool guillotine;
  final bool grainMarked;
  final List<StockRow> stocks;
  final List<PieceRow> pieces;

  /// Import preview: errors block "apply"; rows show before committing.
  final List<CsvRowError> csvErrors;
  final List<PieceCsvRow> csvPreview;
  final String csvPreviewRaw;

  CutSetupState copyWith({
    String? name,
    CutMode? mode,
    String? units,
    String? trimText,
    String? kerfText,
    String? minOffcutText,
    bool? rotationAllowed,
    bool? guillotine,
    bool? grainMarked,
    List<StockRow>? stocks,
    List<PieceRow>? pieces,
    List<CsvRowError>? csvErrors,
    List<PieceCsvRow>? csvPreview,
    String? csvPreviewRaw,
  }) =>
      CutSetupState(
        name: name ?? this.name,
        mode: mode ?? this.mode,
        units: units ?? this.units,
        trimText: trimText ?? this.trimText,
        kerfText: kerfText ?? this.kerfText,
        minOffcutText: minOffcutText ?? this.minOffcutText,
        rotationAllowed: rotationAllowed ?? this.rotationAllowed,
        guillotine: guillotine ?? this.guillotine,
        grainMarked: grainMarked ?? this.grainMarked,
        stocks: stocks ?? this.stocks,
        pieces: pieces ?? this.pieces,
        csvErrors: csvErrors ?? this.csvErrors,
        csvPreview: csvPreview ?? this.csvPreview,
        csvPreviewRaw: csvPreviewRaw ?? this.csvPreviewRaw,
      );
}

/// Field-level validation errors, keyed by a short field id the screen
/// uses to highlight the offending row/field.
class CutSetupValidation {
  const CutSetupValidation(this.errors);
  final Map<String, String> errors;
  bool get ok => errors.isEmpty;
}

class CutSetupController extends Notifier<CutSetupState> {
  @override
  CutSetupState build() => CutSetupState(
        name: 'Untitled cut job',
        mode: CutMode.cut2d,
        units: 'mm',
        trimText: '0',
        kerfText: '3',
        minOffcutText: '100',
        rotationAllowed: true,
        guillotine: true,
        grainMarked: false,
        stocks: <StockRow>[
          StockRow(
            id: newUuidV4(),
            label: 'Sheet 2440×1220',
            lengthText: '2440',
            widthText: '1220',
            heightText: '1',
            quantityText: '10',
            materialId: 'A36',
          ),
        ],
        pieces: <PieceRow>[
          PieceRow(
            id: newUuidV4(),
            label: 'Part A',
            lengthText: '600',
            widthText: '600',
            heightText: '400',
            quantityText: '4',
            materialId: '',
            allowRotation: true,
            grainSensitive: false,
          ),
        ],
        csvErrors: const <CsvRowError>[],
        csvPreview: const <PieceCsvRow>[],
      );

  double get _toM => state.units == 'in' ? 0.0254 : 0.001;

  double? _dim(String raw) {
    final double? v = double.tryParse(raw.trim());
    if (v == null || !v.isFinite || v <= 0) return null;
    return v * _toM;
  }

  double? _dimOrZero(String raw) {
    final double? v = double.tryParse(raw.trim());
    if (v == null || !v.isFinite || v < 0) return null;
    return v * _toM;
  }

  void setName(String v) => state = state.copyWith(name: v);

  void setUnits(String units) {
    // Unit switches re-label the form; stored text stays as typed — the
    // conversion factor applies at parse time, exactly like Phase 04.
    state = state.copyWith(units: units);
  }

  void setMode(CutMode mode) {
    state = state.copyWith(mode: mode, csvErrors: const <CsvRowError>[], csvPreview: const <PieceCsvRow>[]);
  }

  void setTrim(String v) => state = state.copyWith(trimText: v);
  void setKerf(String v) => state = state.copyWith(kerfText: v);
  void setMinOffcut(String v) => state = state.copyWith(minOffcutText: v);
  void setRotationAllowed(bool v) => state = state.copyWith(rotationAllowed: v);
  void setGuillotine(bool v) => state = state.copyWith(guillotine: v);
  void setGrainMarked(bool v) => state = state.copyWith(grainMarked: v);

  // ── stocks ───────────────────────────────────────────────────────────

  void addStock() {
    final CutMode mode = state.mode;
    state = state.copyWith(
      stocks: <StockRow>[
        ...state.stocks,
        StockRow(
          id: newUuidV4(),
          label: mode == CutMode.cut1d ? 'Bar' : 'Sheet',
          lengthText: mode == CutMode.cut1d ? '6000' : '2440',
          widthText: mode == CutMode.cut1d ? '' : '1220',
          heightText: mode == CutMode.cut1d ? '' : '1',
          quantityText: '1',
          materialId: 'A36',
        ),
      ],
    );
  }

  void updateStock(String id, StockRow Function(StockRow) fn) {
    state = state.copyWith(
      stocks: <StockRow>[
        for (final StockRow r in state.stocks)
          if (r.id == id) fn(r) else r,
      ],
    );
  }

  void removeStock(String id) {
    state = state.copyWith(
      stocks: <StockRow>[for (final StockRow r in state.stocks) if (r.id != id) r],
    );
  }

  // ── pieces (stable ids) ──────────────────────────────────────────────

  void addPiece() {
    state = state.copyWith(
      pieces: <PieceRow>[
        ...state.pieces,
        PieceRow(
          id: newUuidV4(),
          label: 'Part ${String.fromCharCode(65 + state.pieces.length)}',
          lengthText: '',
          widthText: '',
          heightText: '',
          quantityText: '1',
          materialId: '',
          allowRotation: true,
          grainSensitive: false,
        ),
      ],
    );
  }

  void updatePiece(String id, PieceRow Function(PieceRow) fn) {
    state = state.copyWith(
      pieces: <PieceRow>[
        for (final PieceRow r in state.pieces)
          if (r.id == id) fn(r) else r,
      ],
    );
  }

  void removePiece(String id) {
    state = state.copyWith(
      pieces: <PieceRow>[for (final PieceRow r in state.pieces) if (r.id != id) r],
    );
  }

  /// Replaces the piece list wholesale — the ONLY path CSV apply takes.
  /// New rows get fresh ids (they are new pieces); the preview is kept
  /// verbatim so what was shown is what is applied.
  void applyCsvPreview() {
    if (state.csvErrors.isNotEmpty || state.csvPreview.isEmpty) return;
    final CutMode mode = state.mode;
    state = state.copyWith(
      pieces: <PieceRow>[
        for (final PieceCsvRow r in state.csvPreview)
          PieceRow(
            id: newUuidV4(),
            label: r.label,
            lengthText: mode == CutMode.cut1d
                ? (r.lengthM / _toM).toStringAsFixed(2)
                : '',
            widthText: mode == CutMode.cut2d
                ? (r.widthM / _toM).toStringAsFixed(2)
                : '',
            heightText: mode == CutMode.cut2d
                ? (r.heightM / _toM).toStringAsFixed(2)
                : '',
            quantityText: '${r.quantity}',
            materialId: r.materialId,
            allowRotation: r.allowRotation,
            grainSensitive: r.grainSensitive,
          ),
      ],
      csvErrors: const <CsvRowError>[],
      csvPreview: const <PieceCsvRow>[],
      csvPreviewRaw: '',
    );
  }

  void clearCsvPreview() {
    state = state.copyWith(
      csvErrors: const <CsvRowError>[],
      csvPreview: const <PieceCsvRow>[],
      csvPreviewRaw: '',
    );
  }

  /// Parse [text] into the preview. Errors never touch [state.pieces] —
  /// the user sees the row problems and decides.
  void importCsv(String text) {
    final CsvImportResult result = parsePiecesCsv(
      text,
      mode: state.mode,
      unit: state.units,
    );
    state = state.copyWith(
      csvErrors: result.errors,
      csvPreview: result.rows,
      csvPreviewRaw: text,
    );
  }

  /// Fabrication → cutting handoff (m45): preset one rectangular-blank
  /// piece row per pattern piece. The caller has already verified every
  /// piece IS a rectangular blank — irregular shapes are refused at the
  /// handoff, never silently approximated.
  void presetBlankJob({
    required String name,
    required List<({String label, double wM, double hM, int qty})> blanks,
  }) {
    state = state.copyWith(
      name: name,
      mode: CutMode.cut2d,
      units: 'mm',
      pieces: <PieceRow>[
        for (final ({String label, double wM, double hM, int qty}) b in blanks)
          PieceRow(
            id: newUuidV4(),
            label: b.label,
            lengthText: '',
            widthText: (b.wM * 1000).toStringAsFixed(1),
            heightText: (b.hM * 1000).toStringAsFixed(1),
            quantityText: '${b.qty}',
            materialId: '',
            allowRotation: true,
            grainSensitive: false,
          ),
      ],
      csvErrors: const <CsvRowError>[],
      csvPreview: const <PieceCsvRow>[],
      csvPreviewRaw: '',
    );
  }

  // ── validation ───────────────────────────────────────────────────────

  CutSetupValidation validate() {
    final Map<String, String> errs = <String, String>{};
    final CutMode mode = state.mode;
    final double? trim = _dimOrZero(state.trimText);
    final double? kerf = _dim(state.kerfText) == null
        ? (_dimOrZero(state.kerfText) == 0 ? 0 : null)
        : _dim(state.kerfText);
    final double? minOffcut = _dim(state.minOffcutText);

    if (trim == null) errs['trim'] = 'Trim must be zero or a positive number.';
    if (kerf == null) errs['kerf'] = 'Kerf must be zero or a positive number.';
    if (minOffcut == null) {
      errs['minOffcut'] = 'Minimum offcut must be a positive number.';
    }

    if (state.stocks.isEmpty) {
      errs['stocks'] = 'At least one stock row is required.';
    }
    final List<StockSpec> specs = <StockSpec>[];
    for (int i = 0; i < state.stocks.length; i++) {
      final StockRow r = state.stocks[i];
      final String key = 'stock-$i';
      if (r.label.trim().isEmpty) {
        errs['$key-label'] = 'Stock name is required.';
      }
      final double? qty = double.tryParse(r.quantityText.trim());
      if (qty == null || !qty.isFinite || qty != qty.roundToDouble() || qty < 1) {
        errs['$key-qty'] = 'Quantity must be a whole number ≥ 1.';
        continue;
      }
      if (mode == CutMode.cut1d) {
        final double? len = _dim(r.lengthText);
        if (len == null) {
          errs['$key-len'] = 'Bar length must be a positive number.';
        } else if (trim != null && kerf != null && len - 2 * trim <= kerf) {
          errs['$key-len'] =
              'Length must exceed 2×trim + kerf (${((2 * trim + kerf) / _toM).toStringAsFixed(1)} ${state.units}).';
        } else {
          specs.add(StockSpec(
            id: r.id,
            label: r.label.trim(),
            kind: StockKind.bar,
            lengthM: len,
            materialId: r.materialId,
            quantity: qty.toInt(),
            unitCost: double.tryParse(r.unitCostText.trim()),
            currency: r.unitCostText.trim().isEmpty ? '' : 'PKR',
          ));
        }
      } else {
        final double? w = _dim(r.lengthText);
        final double? h = _dim(r.widthText);
        if (w == null || h == null) {
          errs['$key-dim'] = 'Sheet width and height must be positive.';
        } else if (trim != null && kerf != null &&
            (w - 2 * trim <= kerf || h - 2 * trim <= kerf)) {
          errs['$key-dim'] =
              'Sheet must exceed 2×trim + kerf on both sides.';
        } else {
          specs.add(StockSpec(
            id: r.id,
            label: r.label.trim(),
            kind: StockKind.sheet,
            widthM: w,
            heightM: h,
            materialId: r.materialId,
            quantity: qty.toInt(),
            unitCost: double.tryParse(r.unitCostText.trim()),
            currency: r.unitCostText.trim().isEmpty ? '' : 'PKR',
          ));
        }
      }
    }

    if (state.pieces.isEmpty) {
      errs['pieces'] = 'At least one piece row is required.';
    }
    final List<PieceSpec> pieces = <PieceSpec>[];
    bool hasGrainSensitive = false;
    for (int i = 0; i < state.pieces.length; i++) {
      final PieceRow r = state.pieces[i];
      final String key = 'piece-$i';
      if (r.label.trim().isEmpty) errs['$key-label'] = 'Piece name is required.';
      final double? qty = double.tryParse(r.quantityText.trim());
      if (qty == null || !qty.isFinite || qty != qty.roundToDouble() || qty < 1) {
        errs['$key-qty'] = 'Quantity must be a whole number ≥ 1.';
        continue;
      }
      if (mode == CutMode.cut1d) {
        final double? len = _dim(r.lengthText);
        if (len == null) {
          errs['$key-len'] = 'Length must be a positive number.';
        } else if (trim != null && len > 0 && specs.isNotEmpty &&
            specs.any((StockSpec s) => len > s.lengthM - 2 * trim)) {
          errs['$key-len'] = 'Longer than the usable stock.';
        } else {
          pieces.add(PieceSpec(
            id: r.id,
            label: r.label.trim(),
            lengthM: len,
            quantity: qty.toInt(),
            materialId: r.materialId,
          ));
        }
      } else {
        final double? w = _dim(r.widthText);
        final double? h = _dim(r.heightText);
        if (w == null || h == null) {
          errs['$key-dim'] = 'Width and height must be positive numbers.';
        } else {
          if (r.grainSensitive) hasGrainSensitive = true;
          pieces.add(PieceSpec(
            id: r.id,
            label: r.label.trim(),
            widthM: w,
            heightM: h,
            quantity: qty.toInt(),
            materialId: r.materialId,
            allowRotation: r.allowRotation,
            grainSensitive: r.grainSensitive,
          ));
        }
      }
    }

    // Grain warning is informational (screen shows it separately) but a
    // grain-marked stock with a grain-sensitive piece and no rotation is
    // a real dead end for many layouts — surface it as an error only when
    // rotation is off as well.
    if (state.grainMarked && hasGrainSensitive && !state.rotationAllowed) {
      errs['grain'] =
          'Grain-locked pieces with rotation off may not fit — check the layout results.';
    }

    return CutSetupValidation(errs);
  }

  /// Build the solver input, or null when validation fails (errors are
  /// in [validate]).
  CutJobInput? buildInput() {
    final CutSetupValidation v = validate();
    if (!v.ok) return null;
    final CutMode mode = state.mode;
    final double toM = _toM;
    final double trim = _dimOrZero(state.trimText) ?? 0;
    final double kerf = _dimOrZero(state.kerfText) ?? 0;
    final double minOffcut = _dim(state.minOffcutText) ?? 0;

    final List<StockSpec> specs = <StockSpec>[];
    for (final StockRow r in state.stocks) {
      final int qty = int.parse(r.quantityText.trim());
      if (mode == CutMode.cut1d) {
        specs.add(StockSpec(
          id: r.id,
          label: r.label.trim(),
          kind: StockKind.bar,
          lengthM: double.parse(r.lengthText.trim()) * toM,
          materialId: r.materialId,
          quantity: qty,
          unitCost: double.tryParse(r.unitCostText.trim()),
          currency: r.unitCostText.trim().isEmpty ? '' : 'PKR',
        ));
      } else {
        specs.add(StockSpec(
          id: r.id,
          label: r.label.trim(),
          kind: StockKind.sheet,
          widthM: double.parse(r.lengthText.trim()) * toM,
          heightM: double.parse(r.widthText.trim()) * toM,
          materialId: r.materialId,
          quantity: qty,
          unitCost: double.tryParse(r.unitCostText.trim()),
          currency: r.unitCostText.trim().isEmpty ? '' : 'PKR',
        ));
      }
    }

    final List<PieceSpec> pieces = <PieceSpec>[];
    for (final PieceRow r in state.pieces) {
      final int qty = int.parse(r.quantityText.trim());
      if (mode == CutMode.cut1d) {
        pieces.add(PieceSpec(
          id: r.id,
          label: r.label.trim(),
          lengthM: double.parse(r.lengthText.trim()) * toM,
          quantity: qty,
          materialId: r.materialId,
        ));
      } else {
        pieces.add(PieceSpec(
          id: r.id,
          label: r.label.trim(),
          widthM: double.parse(r.widthText.trim()) * toM,
          heightM: double.parse(r.heightText.trim()) * toM,
          quantity: qty,
          materialId: r.materialId,
          allowRotation: r.allowRotation,
          grainSensitive: r.grainSensitive,
        ));
      }
    }

    return CutJobInput(
      name: state.name.trim().isEmpty ? 'Untitled cut job' : state.name.trim(),
      mode: mode,
      constraints: CutConstraints(
        trimM: trim,
        kerfM: kerf,
        minOffcutM: minOffcut,
        rotationAllowed: state.rotationAllowed,
        guillotine: state.guillotine,
        grainMarked: state.grainMarked,
      ),
      stocks: specs,
      pieces: pieces,
      units: state.units,
    );
  }
}

final NotifierProvider<CutSetupController, CutSetupState> cutSetupProvider =
    NotifierProvider<CutSetupController, CutSetupState>(
        CutSetupController.new);

/// Strategies offered for the current mode (the comparison screen picks
/// two of these).
List<String> strategiesForMode(CutMode mode) => mode == CutMode.cut1d
    ? const <String>['ffd', 'bfd', 'nf']
    : const <String>['guillotine-bssf', 'guillotine-baf'];
