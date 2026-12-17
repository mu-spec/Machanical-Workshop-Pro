/// Bounded CSV import/export for cut jobs.
///
/// Import uses a **documented template** (no fuzzy mapping): the header
/// row must name the columns exactly, in any order, from the known set —
/// anything else is a row- or file-level error with a line number. Units
/// are declared once for the whole file (`mm` or `in`) and converted to
/// metres on the way in. Malformed rows are NEVER silently dropped: they
/// come back as [CsvRowError]s and the preview shows exactly which rows
/// will be created.
library;

import 'dart:convert';

import 'cut_types.dart';

const int kCsvMaxBytes = 256 * 1024;
const int kCsvMaxRows = 2000;

class CsvRowError {
  const CsvRowError({required this.line, required this.message});
  final int line;
  final String message;
  @override
  String toString() => 'line $line: $message';
}

class PieceCsvRow {
  const PieceCsvRow({
    required this.label,
    required this.lengthM,
    required this.widthM,
    required this.heightM,
    required this.quantity,
    required this.materialId,
    required this.allowRotation,
    required this.grainSensitive,
    required this.line,
  });

  final String label;
  final double lengthM;
  final double widthM;
  final double heightM;
  final int quantity;
  final String materialId;
  final bool allowRotation;
  final bool grainSensitive;
  final int line;
}

class CsvImportResult {
  const CsvImportResult({required this.rows, required this.errors});
  final List<PieceCsvRow> rows;
  final List<CsvRowError> errors;
  bool get ok => errors.isEmpty;
}

/// Documented template for [mode] — this exact header is required.
String piecesCsvTemplate(CutMode mode) => mode == CutMode.cut1d
    ? 'label,length,quantity\n'
    : 'label,width,height,quantity,rotation,grain\n';

Set<String> _knownColumns(CutMode mode) => mode == CutMode.cut1d
    ? <String>{'label', 'length', 'quantity', 'material'}
    : <String>{
        'label',
        'width',
        'height',
        'quantity',
        'material',
        'rotation',
        'grain',
      };

/// Parse [text] against the template for [mode]. [unit] is 'mm' or 'in'
/// for every dimension column.
CsvImportResult parsePiecesCsv(
  String text, {
  required CutMode mode,
  String unit = 'mm',
}) {
  final List<CsvRowError> errors = <CsvRowError>[];
  if (text.isEmpty) {
    return const CsvImportResult(rows: <PieceCsvRow>[], errors: <CsvRowError>[]);
  }
  if (utf8.encode(text).length > kCsvMaxBytes) {
    return CsvImportResult(
      rows: const <PieceCsvRow>[],
      errors: <CsvRowError>[
        CsvRowError(line: 0, message: 'File exceeds the 256 KB import limit.'),
      ],
    );
  }
  final List<String> rawLines = text.replaceAll('\r\n', '\n').split('\n');
  // Find the header line (first non-empty).
  int headerIdx = -1;
  for (int i = 0; i < rawLines.length; i++) {
    if (rawLines[i].trim().isNotEmpty) {
      headerIdx = i;
      break;
    }
  }
  if (headerIdx < 0) {
    return const CsvImportResult(
        rows: <PieceCsvRow>[], errors: <CsvRowError>[]);
  }
  final List<String> header = rawLines[headerIdx]
      .split(',')
      .map((String c) => c.trim().toLowerCase())
      .toList();
  final Set<String> known = _knownColumns(mode);
  final Set<String> seen = <String>{};
  for (final String col in header) {
    if (col.isEmpty) {
      errors.add(CsvRowError(
          line: headerIdx + 1, message: 'Empty column name in the header.'));
      continue;
    }
    if (!known.contains(col)) {
      errors.add(CsvRowError(
        line: headerIdx + 1,
        message: 'Unknown column "$col". Expected from: '
            '${known.join(', ')}.',
      ));
      continue;
    }
    if (!seen.add(col)) {
      errors.add(CsvRowError(
          line: headerIdx + 1, message: 'Duplicate column "$col".'));
    }
  }
  final bool needCols = mode == CutMode.cut1d
      ? (seen.contains('label') && seen.contains('length') && seen.contains('quantity'))
      : (seen.contains('label') &&
          seen.contains('width') &&
          seen.contains('height') &&
          seen.contains('quantity'));
  if (!needCols) {
    errors.add(CsvRowError(
      line: headerIdx + 1,
      message: mode == CutMode.cut1d
          ? 'Required columns: label, length, quantity.'
          : 'Required columns: label, width, height, quantity.',
    ));
    return CsvImportResult(rows: const <PieceCsvRow>[], errors: errors);
  }
  if (errors.isNotEmpty) {
    return CsvImportResult(rows: const <PieceCsvRow>[], errors: errors);
  }

  final double toM = unit == 'in' ? 0.0254 : 0.001;
  final List<PieceCsvRow> rows = <PieceCsvRow>[];
  int dataRows = 0;
  for (int i = headerIdx + 1; i < rawLines.length; i++) {
    final String line = rawLines[i];
    if (line.trim().isEmpty) continue;
    final int lineNo = i + 1;
    if (++dataRows > kCsvMaxRows) {
      errors.add(CsvRowError(
          line: lineNo, message: 'More than $kCsvMaxRows data rows.'));
      break;
    }
    final List<String> cells = line.split(',').map((String c) => c.trim()).toList();
    if (cells.length > header.length) {
      errors.add(CsvRowError(
          line: lineNo,
          message: 'Has ${cells.length} cells but the header defines '
              '${header.length}.'));
      continue;
    }
    final Map<String, String> vals = <String, String>{};
    for (int c = 0; c < header.length; c++) {
      vals[header[c]] = c < cells.length ? cells[c] : '';
    }
    String? str(String key, {required bool required}) {
      final String? v = vals[key];
      if (v == null || v.isEmpty) {
        if (required) {
          errors.add(
              CsvRowError(line: lineNo, message: 'Missing "$key".'));
          return null;
        }
        return '';
      }
      return v;
    }

    final String? label = str('label', required: true);
    final String? qtyRaw = str('quantity', required: true);
    int? qty;
    if (qtyRaw != null) {
      final double? qd = double.tryParse(qtyRaw);
      if (qd == null || qd != qd.roundToDouble() || qd < 1) {
        errors.add(CsvRowError(
            line: lineNo, message: 'quantity must be a whole number ≥ 1.'));
      } else {
        qty = qd.toInt();
      }
    }

    double parseDim(String key) {
      final String? v = str(key, required: true);
      if (v == null) return double.nan;
      final double? d = double.tryParse(v);
      if (d == null || !d.isFinite || d <= 0) {
        errors.add(CsvRowError(
            line: lineNo, message: '$key must be a positive number.'));
        return double.nan;
      }
      return d * toM;
    }

    double length = 0, width = 0, height = 0;
    if (mode == CutMode.cut1d) {
      length = parseDim('length');
    } else {
      width = parseDim('width');
      height = parseDim('height');
    }

    final String material = str('material', required: false) ?? '';
    bool allowRotation = true;
    bool grain = false;
    if (mode == CutMode.cut2d) {
      final String rot = (vals['rotation'] ?? '').toLowerCase();
      if (rot.isNotEmpty && rot != 'allowed' && rot != 'yes' && rot != 'true' &&
          rot != 'restricted' && rot != 'no' && rot != 'false') {
        errors.add(CsvRowError(
            line: lineNo, message: 'rotation must be allowed or restricted.'));
      }
      allowRotation = !(rot == 'restricted' || rot == 'no' || rot == 'false');
      final String g = (vals['grain'] ?? '').toLowerCase();
      if (g.isNotEmpty && g != 'yes' && g != 'true' && g != 'no' && g != 'false' &&
          g != 'sensitive' && g != 'none') {
        errors.add(CsvRowError(
            line: lineNo, message: 'grain must be yes/no (sensitive/none).'));
      }
      grain = g == 'yes' || g == 'true' || g == 'sensitive';
    }

    if (errors.any((CsvRowError e) => e.line == lineNo)) continue;
    rows.add(PieceCsvRow(
      label: label!,
      lengthM: mode == CutMode.cut1d ? length : 0,
      widthM: mode == CutMode.cut2d ? width : 0,
      heightM: mode == CutMode.cut2d ? height : 0,
      quantity: qty ?? 1,
      materialId: material,
      allowRotation: allowRotation,
      grainSensitive: grain,
      line: lineNo,
    ));
  }
  if (rows.isEmpty && errors.isEmpty) {
    errors.add(CsvRowError(line: headerIdx + 1, message: 'No data rows found.'));
  }
  return CsvImportResult(rows: rows, errors: errors);
}

/// Export CSV for a saved/current plan: requested pieces, placements
/// with coordinates, offcuts, unplaced rows and the material list.
String planToCsv(CutJobInput input, CutPlanResult plan) {
  final StringBuffer b = StringBuffer();
  void row(List<Object?> cells) {
    b.writeln(cells.map((Object? c) {
      final String s = c?.toString() ?? '';
      return s.contains(',') || s.contains('"') || s.contains('\n')
          ? '"${s.replaceAll('"', '""')}"'
          : s;
    }).join(','));
  }

  b.writeln('# MWP cut plan export — solver v${plan.solverVersion}, '
      'strategy ${plan.strategy}, mode '
      '${plan.mode == CutMode.cut1d
          ? '1D'
          : plan.mode == CutMode.cutPolygon
              ? 'Polygon'
              : '2D'}');
  b.writeln('# units: metres; kerf ${input.constraints.kerfM} m, '
      'trim ${input.constraints.trimM} m');
  b.writeln();
  final bool is2d = input.mode != CutMode.cut1d;
  b.writeln('section,stock,ordinal,piece,label,x_or_start,length_or_w'
      ',y,height,rotated,rotation_deg,sequence,outline_mm');
  for (final PiecePlacement p in plan.placements) {
    String outline = '';
    final List<double>? om = p.outlineM;
    if (om != null && om.length >= 6) {
      // Plan coordinates in millimetres: x,y pairs, semicolon-separated.
      final List<String> pts = <String>[];
      for (int k = 0; k + 1 < om.length; k += 2) {
        pts.add('${(om[k] * 1000).toStringAsFixed(2)},'
            '${(om[k + 1] * 1000).toStringAsFixed(2)}');
      }
      outline = pts.join(';');
    }
    row(<Object?>[
      'placement',
      p.stockSpecId,
      p.stockOrdinal,
      p.pieceId,
      p.label,
      p.xM,
      p.wM,
      is2d ? p.yM : '',
      is2d ? p.hM : '',
      p.rotated ? 'yes' : 'no',
      is2d ? ((p.rotationRad * 180 / 3.141592653589793).toStringAsFixed(1)) : '',
      p.sequenceIndex,
      outline,
    ]);
  }
  for (final OffcutRecord o in plan.offcuts) {
    row(<Object?>[
      'offcut',
      o.stockSpecId,
      o.stockOrdinal,
      '',
      'offcut',
      o.xM,
      o.wM,
      o.yM,
      o.hM,
      '',
      '',
    ]);
  }
  for (final UnplacedPiece u in plan.unplaced) {
    row(<Object?>[
      'unplaced',
      '',
      '',
      u.pieceId,
      u.label,
      u.missingQty,
      '',
      '',
      '',
      '',
      u.reason,
    ]);
  }
  b.writeln();
  b.writeln('metric,value');
  final PlanMetrics m = plan.metrics;
  row(<Object?>['metric', 'usedStock', m.usedStockM]);
  row(<Object?>['metric', 'parts', m.partsM]);
  row(<Object?>['metric', 'kerfLoss', m.kerfLossM]);
  row(<Object?>['metric', 'trimLoss', m.trimLossM]);
  row(<Object?>['metric', 'nonReusableWaste', m.nonReusableWasteM]);
  row(<Object?>['metric', 'reusableOffcut', m.reusableOffcutM]);
  row(<Object?>['metric', 'untouchedStock', m.untouchedStockM]);
  row(<Object?>['metric', 'utilization', m.utilization]);
  row(<Object?>['metric', 'wasteFraction', m.wasteFraction]);
  row(<Object?>['metric', 'estimatedCost', m.estimatedCost ?? '']);
  row(<Object?>['metric', 'complete', plan.complete]);
  b.writeln();
  b.writeln('material,stock_label,spec_id,qty_used,unit_cost,currency');
  final Map<String, int> opened = <String, int>{};
  for (final PiecePlacement p in plan.placements) {
    opened['${p.stockSpecId}#${p.stockOrdinal}'] = 1;
  }
  final Map<String, int> perSpec = <String, int>{};
  for (final String key in opened.keys) {
    final String specId = key.split('#').first;
    perSpec[specId] = (perSpec[specId] ?? 0) + 1;
  }
  for (final StockSpec s in input.stocks) {
    final int n = perSpec[s.id] ?? 0;
    if (n == 0) continue;
    row(<Object?>[
      s.materialId.isEmpty ? 'unspecified' : s.materialId,
      s.label,
      s.id,
      n,
      s.unitCost ?? '',
      s.currency,
    ]);
  }
  return b.toString();
}
