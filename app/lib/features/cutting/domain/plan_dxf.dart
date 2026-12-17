/// DXF export of a cut plan (Phase 08, spec §14).
///
/// ASCII DXF (AC1015) sharing the Phase 04 writer's discipline —
/// millimetre coordinates (`$INSUNITS = 4`), explicit layer names —
/// but built from a [CutPlanResult] rather than a PatternDesign:
///
/// * stock boundaries on layer `STOCK`,
/// * placed pieces on layer `CUT` (real polygon outlines when the
///   placement carries one, exact rectangles otherwise),
/// * unplaced pieces reported on layer `NOT_PLACED` as an honest note
///   block (they exist — the export never hides them).
///
/// Coordinates are plan coordinates ×1000 (metres → millimetres), the
/// same convention as the rest of the app's exports.
library;

import 'dart:math' as math;

import 'cut_types.dart';

String planToDxf(CutJobInput input, CutPlanResult plan) {
  final StringBuffer b = StringBuffer();
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  double minX = 0, minY = 0, maxX = 1000, maxY = 1000;
  for (final StockSpec s in input.stocks) {
    maxX = math.max(maxX, s.widthM * 1000);
    maxY = math.max(maxY, s.heightM * 1000);
  }

  pair(0, 'SECTION');
  pair(2, 'HEADER');
  pair(9, '\$ACADVER');
  pair(1, 'AC1015');
  pair(9, '\$INSUNITS');
  pair(70, '4'); // millimetres
  pair(9, '\$MEASUREMENT');
  pair(70, '1'); // metric
  pair(9, '\$EXTMIN');
  pair(10, _f(minX));
  pair(20, _f(minY));
  pair(30, '0');
  pair(9, '\$EXTMAX');
  pair(10, _f(maxX));
  pair(20, _f(maxY));
  pair(30, '0');
  pair(0, 'ENDSEC');

  pair(0, 'SECTION');
  pair(2, 'TABLES');
  pair(0, 'TABLE');
  pair(2, 'LAYER');
  pair(70, '3');
  for (final (String name, int color) in <(String, int)>[
    ('CUT', 1),
    ('STOCK', 8),
    ('NOT_PLACED', 3),
  ]) {
    pair(0, 'LAYER');
    pair(2, name);
    pair(70, '0');
    pair(62, '$color');
    pair(6, 'CONTINUOUS');
  }
  pair(0, 'ENDTAB');
  pair(0, 'ENDSEC');

  pair(0, 'SECTION');
  pair(2, 'ENTITIES');

  // Stock boundaries (sheet outlines in plan coordinates).
  final Map<String, StockSpec> specs = <String, StockSpec>{
    for (final StockSpec s in input.stocks) s.id: s,
  };
  final Set<String> drawnStocks = <String>{};
  for (final PiecePlacement p in plan.placements) {
    final String key = '${p.stockSpecId}#${p.stockOrdinal}';
    if (!drawnStocks.add(key)) {
      continue;
    }
    final StockSpec? spec = specs[p.stockSpecId];
    if (spec == null) {
      continue;
    }
    _polyline(pair, 'STOCK', <double>[
      0, 0,
      spec.widthM * 1000, 0,
      spec.widthM * 1000, spec.heightM * 1000,
      0, spec.heightM * 1000,
    ], closed: true);
  }

  // Placed pieces — real outlines.
  for (final PiecePlacement p in plan.placements) {
    final List<double>? outline = p.outlineM;
    final List<double> mm = <double>[];
    if (outline != null && outline.length >= 6) {
      for (int k = 0; k + 1 < outline.length; k += 2) {
        mm.add(outline[k] * 1000);
        mm.add(outline[k + 1] * 1000);
      }
    } else {
      mm.addAll(<double>[
        p.xM * 1000, p.yM * 1000,
        (p.xM + p.wM) * 1000, p.yM * 1000,
        (p.xM + p.wM) * 1000, (p.yM + p.hM) * 1000,
        p.xM * 1000, (p.yM + p.hM) * 1000,
      ]);
    }
    _polyline(pair, 'CUT', mm, closed: true);
    // Label as TEXT at the first vertex (plan coordinates, mm).
    pair(0, 'TEXT');
    pair(8, 'CUT');
    pair(10, _f(mm[0]));
    pair(20, _f(mm[1] + 40));
    pair(40, '35');
    pair(1, p.label.replaceAll(RegExp(r'[^\x20-\x7E]'), '?'));
  }

  // Unplaced pieces: honest record — a rectangle at the sheet corner
  // labelled NOT_PLACED would lie about geometry we do not have, so we
  // emit a TEXT note only.
  if (plan.unplaced.isNotEmpty) {
    pair(0, 'TEXT');
    pair(8, 'NOT_PLACED');
    pair(10, '0');
    pair(20, _f(-(120 + 60.0 * plan.unplaced.length)));
    pair(40, '40');
    final String note = 'NOT PLACED: '
        '${plan.unplaced.map((UnplacedPiece u) => u.pieceId).join(', ')}';
    pair(1, note.replaceAll(RegExp(r'[^\x20-\x7E]'), '?'));
  }

  pair(0, 'ENDSEC');
  pair(0, 'EOF');
  return b.toString();
}

void _polyline(
  void Function(int, String) pair,
  String layer,
  List<double> mmXY, {
  required bool closed,
}) {
  final int count = mmXY.length ~/ 2;
  pair(0, 'LWPOLYLINE');
  pair(8, layer);
  pair(90, '$count');
  pair(70, closed ? '1' : '0');
  for (int i = 0; i < count; i++) {
    pair(10, _f(mmXY[i * 2]));
    pair(20, _f(mmXY[i * 2 + 1]));
  }
}

String _f(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e12) {
    return v.toStringAsFixed(0);
  }
  return v.toStringAsFixed(3);
}
