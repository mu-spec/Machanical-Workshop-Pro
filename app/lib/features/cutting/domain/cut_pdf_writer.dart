/// Cut-plan PDF export: title + summary statistics + the layout drawn at
/// real sheet proportions from actual solver coordinates + numbered cut
/// sequence + piece/unplaced lists + assumptions. Single page (Letter),
/// hand-assembled PDF — no package dependency.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'cut_types.dart';

class CutPdfOutput {
  const CutPdfOutput(this.bytes, this.pageCount);
  final Uint8List bytes;
  final int pageCount;
}

const double _pw = 612;
const double _ph = 792;
const double _m = 40;

String _n(double v) {
  if (!v.isFinite) return '0';
  final double r = (v * 100).roundToDouble() / 100;
  return r == r.roundToDouble() ? r.round().toString() : r.toString();
}

String _esc(String s) {
  // PDF literal strings are byte-oriented: keep the export pure ASCII so
  // /Length matches the stream bytes exactly.
  final StringBuffer b = StringBuffer();
  for (final int u in s.codeUnits) {
    if (u == 92 || u == 40 || u == 41) {
      b.writeCharCode(92);
      b.writeCharCode(u);
    } else if (u >= 32 && u < 127) {
      b.writeCharCode(u);
    } else {
      b.writeCharCode(63); // '?'
    }
  }
  return b.toString();
}

class _Fm {
  _Fm(this.body);
  final StringBuffer body = StringBuffer();

  void raw(String s) => body.write(s);

  void setFill(num r, num g, num b) {
    body.write('${_n(r.toDouble())} ${_n(g.toDouble())} ${_n(b.toDouble())} rg\n');
  }

  void setStroke(num r, num g, num b) {
    body.write('${_n(r.toDouble())} ${_n(g.toDouble())} ${_n(b.toDouble())} RG\n');
  }

  void setWidth(num w) => body.write('${_n(w.toDouble())} w\n');
  void moveTo(num x, num y) => body.write('${_n(x.toDouble())} ${_n(y.toDouble())} m\n');
  void lineTo(num x, num y) => body.write('${_n(x.toDouble())} ${_n(y.toDouble())} l\n');
  void rect(num x, num y, num w, num h) =>
      body.write('${_n(x.toDouble())} ${_n(y.toDouble())} ${_n(w.toDouble())} ${_n(h.toDouble())} re\n');
  void stroke() => body.write('S\n');
  void fill() => body.write('f\n');
  void fillStroke() => body.write('B\n');

  void text(String s, double x, double y,
      {double size = 9, bool bold = false, String? gray}) {
    body.write('BT /${bold ? 'F2' : 'F1'} ${_n(size)} Tf ');
    if (gray != null) body.write('$gray g ');
    body.write('${_n(x)} ${_n(y)} Td (${_esc(s)}) Tj ');
    if (gray != null) body.write('0 g ');
    body.write('ET\n');
  }

  void dashed({double dash = 3, double gap = 2}) {
    body.write('[$dash $gap] 0 d\n');
  }

  void solid() => body.write('[] 0 d\n');
}

Uint8List buildCutPdf(
  CutJobInput input,
  CutPlanResult plan, {
  required String validatedBy,
}) {
  final bool is2d = input.mode != CutMode.cut1d;
  final CutConstraints c = input.constraints;
  final PlanMetrics m = plan.metrics;
  final StringBuffer content = StringBuffer();
  final _Fm fm = _Fm('');

  // ── header ───────────────────────────────────────────────────────────
  fm.text('Cut Plan', _m, _ph - 56, size: 18, bold: true);
  fm.text(
    input.mode == CutMode.cut2d
        ? '2D sheet layout'
        : input.mode == CutMode.cutPolygon
            ? 'Irregular polygon nesting'
            : '1D bar layout',
    _m,
    _ph - 72,
    size: 9,
    gray: '0.35',
  );
  fm.text(
    'Strategy ${plan.strategy} · solver v${plan.solverVersion} · '
    '${plan.complete ? 'complete' : 'INCOMPLETE'}',
    _m,
    _ph - 84,
    size: 9,
    gray: '0.35',
  );
  fm.text('Validated by $validatedBy', _m, _ph - 96, size: 8, gray: '0.35');

  // ── stats strip ──────────────────────────────────────────────────────
  double sy = _ph - 132;
  final List<(String, String)> stats = <(String, String)>[
    ('Used', '${(m.utilization * 100).toStringAsFixed(1)}%'),
    ('Waste', '${(m.wasteFraction * 100).toStringAsFixed(1)}%'),
    ('Offcut', '${plan.offcuts.length}'),
    ('Untouched', '${m.untouchedStockCount}'),
    if (m.estimatedCost != null) ('Cost', '${m.estimatedCost}'),
    if (!plan.complete) ('Unplaced', '${m.unplacedCount}'),
  ];
  final double colW = (_pw - 2 * _m) / stats.length;
  fm.setFill(0.96, 0.97, 0.99);
  fm.rect(_m, sy - 6, _pw - 2 * _m, 30);
  fm.fill();
  fm.setStroke(0.85, 0.88, 0.93);
  fm.setWidth(0.7);
  fm.rect(_m, sy - 6, _pw - 2 * _m, 30);
  fm.stroke();
  for (int i = 0; i < stats.length; i++) {
    final double x = _m + i * colW + 8;
    fm.text(stats[i].$1.toUpperCase(), x, sy + 8, size: 6.5, gray: '0.4');
    fm.text(stats[i].$2, x, sy - 1, size: 11, bold: true);
  }

  // ── layout drawing ───────────────────────────────────────────────────
  double top = sy - 24;
  double boxH = is2d ? 300 : 150;
  double boxTop = top - boxH;
  if (boxTop < 150) boxH = top - 150;
  if (boxH < 60) boxH = 60;
  boxTop = top - boxH;

  fm.setFill(0.985, 0.99, 1);
  fm.rect(_m, boxTop, _pw - 2 * _m, boxH);
  fm.fill();
  fm.setStroke(0.8, 0.84, 0.9);
  fm.rect(_m, boxTop, _pw - 2 * _m, boxH);
  fm.stroke();
  fm.text('LAYOUT (real proportions)', _m + 6, boxTop + boxH - 12,
      size: 6.5, gray: '0.4');

  // Group placements per sheet.
  final Map<String, List<PiecePlacement>> bySheet =
      <String, List<PiecePlacement>>{};
  for (final PiecePlacement p in plan.placements) {
    bySheet
        .putIfAbsent('${p.stockSpecId}#${p.stockOrdinal}',
            () => <PiecePlacement>[])
        .add(p);
  }
  final Map<String, StockSpec> stocks = <String, StockSpec>{
    for (final StockSpec s in input.stocks) s.id: s,
  };

  if (bySheet.isEmpty) {
    fm.text('No placements — every piece is unplaced.', _m + 10,
        boxTop + boxH / 2,
        size: 10, gray: '0.45');
  }

  double areaTop = boxTop + boxH - 20;
  double areaBottom = boxTop + 8;
  for (final MapEntry<String, List<PiecePlacement>> e in bySheet.entries) {
    final PiecePlacement first = e.value.first;
    final StockSpec spec = stocks[first.stockSpecId]!;
    if (is2d) {
      final double aw = _pw - 2 * _m - 24;
      final double ah = areaTop - areaBottom;
      final double sc = ah == 0 ? 1 : (aw / spec.widthM < ah / spec.heightM
          ? aw / spec.widthM
          : ah / spec.heightM);
      final double dw = spec.widthM * sc;
      final double dh = spec.heightM * sc;
      final double ox = _m + 12 + (aw - dw) / 2;
      final double oy = areaBottom + (ah - dh) / 2;

      fm.setStroke(0.35, 0.38, 0.45);
      fm.setWidth(1.1);
      fm.rect(ox, oy, dw, dh);
      fm.stroke();
      // trim dashed
      fm.setStroke(0.6, 0.62, 0.68);
      fm.dashed();
      fm.setWidth(0.6);
      fm.rect(ox + c.trimM * sc, oy + c.trimM * sc,
          dw - 2 * c.trimM * sc, dh - 2 * c.trimM * sc);
      fm.stroke();
      fm.solid();

      // parts
      for (final PiecePlacement p in e.value) {
        final double px = ox + p.xM * sc;
        final double py = oy + dh - (p.yM + p.hM) * sc;
        final double pw2 = p.wM * sc;
        final double ph2 = p.hM * sc;
        fm.setFill(0.74, 0.86, 0.99);
        fm.setStroke(0.16, 0.4, 0.85);
        fm.setWidth(0.8);
        final List<double>? outlinePdf = p.outlineM;
        if (outlinePdf != null && outlinePdf.length >= 6) {
          // Real polygon outline in plan coordinates (Y flipped into
          // the page frame) — never a rectangle stand-in.
          double sxp = ox + outlinePdf[0] * sc;
          double syp = oy + dh - outlinePdf[1] * sc;
          fm.moveTo(sxp, syp);
          for (int k = 2; k + 1 < outlinePdf.length; k += 2) {
            sxp = ox + outlinePdf[k] * sc;
            syp = oy + dh - outlinePdf[k + 1] * sc;
            fm.lineTo(sxp, syp);
          }
          fm.lineTo(ox + outlinePdf[0] * sc, oy + dh - outlinePdf[1] * sc);
          fm.fillStroke();
        } else {
          fm.rect(px, py, pw2, ph2);
          fm.fillStroke();
        }
        if (pw2 > 26 && ph2 > 12) {
          fm.text(p.label, px + pw2 / 2 - p.label.length * 2.4,
              py + ph2 / 2 - 3,
              size: 7.5, bold: true);
        }
      }
      // offcuts dashed
      for (final OffcutRecord o in plan.offcuts) {
        if (o.stockSpecId != first.stockSpecId ||
            o.stockOrdinal != first.stockOrdinal) {
          continue;
        }
        fm.setStroke(0.55, 0.57, 0.62);
        fm.dashed();
        fm.setWidth(0.7);
        fm.rect(ox + o.xM * sc, oy + dh - (o.yM + o.hM) * sc, o.wM * sc,
            o.hM * sc);
        fm.stroke();
        fm.solid();
        if (o.wM * sc > 40 && o.hM * sc > 12) {
          fm.text('offcut', ox + o.xM * sc + 4,
              oy + dh - (o.yM + o.hM) * sc + o.hM * sc / 2 - 3,
              size: 6.5, gray: '0.45');
        }
      }
      fm.text(
        'Sheet ${first.stockOrdinal + 1} · ${spec.label} · '
        '${spec.widthM} × ${spec.heightM} m',
        _m + 12,
        boxTop + 2,
        size: 7,
        gray: '0.4',
      );
      break; // single-sheet page for the export preview
    }
    // 1D bars
    final double usable = spec.lengthM - 2 * c.trimM;
    final double aw = _pw - 2 * _m - 24;
    final double sc = usable > 0 ? aw / usable : 0;
    final double barY = areaTop - 26;
    fm.setStroke(0.35, 0.38, 0.45);
    fm.setWidth(1);
    fm.rect(_m + 12, barY, spec.lengthM * sc, 26);
    fm.stroke();
    fm.setStroke(0.6, 0.62, 0.68);
    fm.dashed();
    fm.setWidth(0.6);
    fm.rect(_m + 12 + c.trimM * sc, barY, usable * sc, 26);
    fm.stroke();
    fm.solid();
    double x = _m + 12 + c.trimM * sc;
    for (final PiecePlacement p in e.value) {
      final double w = p.wM * sc;
      fm.setFill(0.74, 0.86, 0.99);
      fm.setStroke(0.16, 0.4, 0.85);
      fm.setWidth(0.7);
      fm.rect(x, barY, w, 26);
      fm.fillStroke();
      if (w > 30) {
        fm.text(p.label, x + w / 2 - p.label.length * 2.4, barY + 9,
            size: 7.5, bold: true);
      }
      // kerf mark
      fm.setStroke(0.45, 0.47, 0.52);
      fm.setWidth(0.6);
      fm.moveTo(x + w, barY);
      fm.lineTo(x + w, barY + 26);
      fm.stroke();
      x += w + c.kerfM * sc;
    }
    fm.text(
      'Bar ${first.stockOrdinal + 1} · ${spec.label} · L=${spec.lengthM} m',
      _m + 12,
      boxTop + 2,
      size: 7,
      gray: '0.4',
    );
    break; // first bar only on the export page
  }

  // ── cut sequence ─────────────────────────────────────────────────────
  double ly = boxTop - 16;
  fm.text('CUT SEQUENCE (validated)', _m, ly, size: 8, bold: true);
  ly -= 12;
  int shown = 0;
  for (final CutStep s in plan.cutSteps) {
    if (ly < 60) break;
    final String desc = is2d
        ? '${shown + 1}. ${s.orientation == 'v' ? 'Vertical' : 'Horizontal'} '
            'cut at ${_n(s.orientation == 'v' ? s.xM : s.yM)} m, '
            'length ${_n(s.lengthM)} m (sheet ${s.stockOrdinal + 1})'
        : '${shown + 1}. Cross cut at ${_n(s.positionM)} m '
            '(bar ${s.stockOrdinal + 1})';
    fm.text(desc, _m + 6, ly, size: 7.5, gray: '0.25');
    ly -= 10;
    shown++;
    if (shown >= (is2d ? 18 : 10)) {
      if (plan.cutSteps.length > shown) {
        fm.text('… ${plan.cutSteps.length - shown} more cuts in the app.',
            _m + 6, ly,
            size: 7.5, gray: '0.45');
        ly -= 10;
      }
      break;
    }
  }

  // ── piece + unplaced lists ───────────────────────────────────────────
  ly -= 4;
  fm.text('PIECES', _m, ly, size: 8, bold: true);
  fm.text('UNPLACED', _pw / 2 + 10, ly, size: 8, bold: true);
  ly -= 12;
  double ly2 = ly;
  int row = 0;
  for (final PiecePlacement p in plan.placements) {
    if (row >= 8) break;
    fm.text('${p.label}  ×1', _m + 6, ly, size: 7.5, gray: '0.25');
    ly -= 10;
    row++;
  }
  if (plan.placements.isEmpty) {
    fm.text('—', _m + 6, ly, size: 7.5, gray: '0.45');
  }
  if (plan.unplaced.isEmpty) {
    fm.text('none — plan is complete', _pw / 2 + 16, ly2, size: 7.5,
        gray: '0.45');
  } else {
    for (final UnplacedPiece u in plan.unplaced) {
      if (ly2 < 60) break;
      fm.text('${u.label} ×${u.missingQty} — ${u.reason}',
          _pw / 2 + 16, ly2,
          size: 7.5, gray: '0.25');
      ly2 -= 10;
    }
  }

  // ── assumptions ──────────────────────────────────────────────────────
  double ay = 96;
  fm.text('ASSUMPTIONS', _m, ay, size: 8, bold: true);
  ay -= 11;
  fm.text(
    'Rectangular stock and parts · kerf ${c.kerfM} m after every cut · '
    'trim ${c.trimM} m per end · minimum reusable offcut '
    '${c.minOffcutM} m · metric units.',
    _m + 6,
    ay,
    size: 7,
    gray: '0.35',
  );
  ay -= 10;
  for (final String lim in plan.limitations) {
    if (ay < 40) break;
    fm.text('· $lim', _m + 6, ay, size: 6.5, gray: '0.45');
    ay -= 9;
  }
  if (ay < 34) {
    fm.text('· Conservation check error: ${plan.conservationError} m '
        '(tolerance $kConservationTol).',
        _m + 6, ay,
        size: 6.5, gray: '0.45');
  }

  // ── footer ───────────────────────────────────────────────────────────
  fm.text('Generated by MetalWorks Pro · Cut Plan', _m, 24, size: 7,
      gray: '0.5');
  fm.text('Optimization never deducts stock — reserve/consume are '
      'separate actions.',
      _pw - _m - 250, 24, size: 6.5, gray: '0.5');

  content.write(fm.body);

  // ── assemble PDF (same structure as the Phase 04 export writer) ──────
  final List<int> offsets = <int>[];
  final BytesBuilder out = BytesBuilder();
  void put(String s) => out.add(s.codeUnits);
  void putObj(int id, String body) {
    offsets.add(out.length);
    put('$id 0 obj\n$body\nendobj\n');
  }

  put('%PDF-1.4\n');
  putObj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  putObj(2, '<< /Type /Pages /Count 1 /Kids [3 0 R] >>');
  final Uint8List cBytes = Uint8List.fromList(content.toString().codeUnits);
  putObj(4, '<< /Length ${cBytes.length} >>\nstream\n'
      '${String.fromCharCodes(cBytes)}\nendstream');
  putObj(3,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $_pw $_ph] '
      '/Resources << /Font << /F1 5 0 R /F2 6 0 R >> >> /Contents 4 0 R >>');
  putObj(5, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');
  putObj(6, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>');
  final int xrefPos = out.length;
  final StringBuffer xref = StringBuffer('xref\n0 7\n0000000000 65535 f \n');
  for (final int off in offsets) {
    xref.writeln('${off.toString().padLeft(10, '0')} 00000 n ');
  }
  put(xref.toString());
  put('trailer\n<< /Size 7 /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF');
  return CutPdfOutput(out.toBytes(), 1);
}
