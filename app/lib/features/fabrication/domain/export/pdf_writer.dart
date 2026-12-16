/// Hand-written vector PDF 1.4 export — no packages, no raster.
///
/// * Coordinates: patterns are SI metres; PDF user units are points
///   (1 mm = 2.834645669 pt). Every page draws at an explicit scale that
///   is printed in the title block, together with a 100 mm calibration
///   ruler drawn at that same scale so a printed page can be verified with
///   a real ruler.
/// * Tiling: when the pattern does not fit one A4 page at 1:1, the writer
///   emits an overlapping page grid (10 mm overlap) instead of silently
///   shrinking below the fit scale — each tile repeats the ruler and the
///   scale statement.
/// * Fonts: the standard Helvetica base font (no embedding needed).
///
/// The bytes are built as text with a correct xref table; structure tests
/// parse the object graph back out.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';

class PdfPageSpec {
  const PdfPageSpec._(this.widthPt, this.heightPt, this.name);
  final double widthPt;
  final double heightPt;
  final String name;
  static const PdfPageSpec a4 = PdfPageSpec._(595.276, 841.89, 'A4');
}

class PdfExportResult {
  const PdfExportResult({required this.bytes, required this.pageCount});
  final List<int> bytes;
  final int pageCount;
}

const double kPtPerMm = 2.834645669;
const double kTileOverlapMm = 10;

/// Write the pattern as a multi-page PDF. [scale] is the drawing scale
/// (1.0 = 1:1). When the pattern exceeds one page at that scale, tiles
/// are generated automatically.
PdfExportResult writePdf(PatternDesign design,
    {double scale = 1.0, PdfPageSpec page = PdfPageSpec.a4}) {
  // Scale sanity: finite, positive, bounded to a band a print workflow can
  // actually use (1:100 … 100:1). Anything else falls back to 1:1 rather
  // than producing NaN pages or an "Infinity" scale note.
  final double s =
      (scale.isFinite && scale > 0) ? math.min(math.max(scale, 0.01), 100) : 1.0;
  double minX = double.infinity, minY = double.infinity;
  double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
  for (final PatternPiece p in design.pieces) {
    minX = math.min(minX, p.bbox.minX);
    minY = math.min(minY, p.bbox.minY);
    maxX = math.max(maxX, p.bbox.maxX);
    maxY = math.max(maxY, p.bbox.maxY);
  }
  if (!minX.isFinite) {
    minX = 0;
    minY = 0;
    maxX = 0.1;
    maxY = 0.1;
  }
  // Non-finite or negative extents (a degenerate contour) become an empty
  // drawing area instead of NaN tile counts.
  final double patternW =
      (maxX - minX).isFinite ? math.max(0, maxX - minX) : 0;
  final double patternH =
      (maxY - minY).isFinite ? math.max(0, maxY - minY) : 0;

  // Page margins for the drawing area (pt).
  const double margin = 28;
  final double usableW = page.widthPt - 2 * margin;
  final double usableH = page.heightPt - 2 * margin - 70; // title block
  final double patternWpt = patternW * 1000 * s * kPtPerMm;
  final double patternHpt = patternH * 1000 * s * kPtPerMm;

  int cols = patternWpt <= usableW ? 1 : (patternWpt / usableW).ceil();
  int rows = patternHpt <= usableH ? 1 : (patternHpt / usableH).ceil();
  if (cols < 1) cols = 1;
  if (rows < 1) rows = 1;

  // Page-count cap: a pattern that would need more tiles than this at the
  // requested scale is not printable in one sheet set — say so instead of
  // emitting a multi-thousand-page file. 1000 A4 tiles is far past any
  // sheet a workshop tapes together; the message tells the caller what to
  // change.
  const int kMaxTiles = 1000;
  if (cols * rows > kMaxTiles) {
    throw ArgumentError(
      'Pattern needs ${cols * rows} A4 tiles at 1:${(1 / s).toStringAsFixed(2)} '
      '- choose a smaller scale before exporting.',
    );
  }

  // Tile size in pattern space (metres), with overlap.
  final double tileW =
      cols == 1 ? patternW : usableW / (s * 1000 * kPtPerMm);
  final double tileH =
      rows == 1 ? patternH : usableH / (s * 1000 * kPtPerMm);
  final double stepX = cols == 1
      ? tileW
      : (tileW - kTileOverlapMm / 1000) <= 0
          ? tileW
          : tileW - kTileOverlapMm / 1000;
  final double stepY = rows == 1
      ? tileH
      : (tileH - kTileOverlapMm / 1000) <= 0
          ? tileH
          : tileH - kTileOverlapMm / 1000;

  final List<String> pageStreams = <String>[];
  for (int r = 0; r < rows; r++) {
    for (int c = 0; c < cols; c++) {
      final double tileMinX = minX + c * stepX;
      final double tileMinY = minY + r * stepY;
      pageStreams.add(_pageStream(
        design: design,
        tileMinX: tileMinX,
        tileMinY: tileMinY,
        // Clamp to ≥ 0: floating-point step accumulation can leave the last
        // tile a hair negative, which would mirror the drawing.
        tileW: math.max(0, math.min(tileW, patternW - c * stepX)),
        tileH: math.max(0, math.min(tileH, patternH - r * stepY)),
        scale: s,
        page: page,
        margin: margin,
        tileLabel: cols == 1 && rows == 1
            ? null
            : 'Tile ${r * cols + c + 1} of ${cols * rows} '
                '(row ${r + 1}, column ${c + 1})',
        scaleNote: cols == 1 && rows == 1
            ? 'Scale 1:${(1 / s).toStringAsFixed(s >= 0.1 ? 1 : 2)}'
            : 'Scale 1:${(1 / s).toStringAsFixed(s >= 0.1 ? 1 : 2)} '
                '— overlapping tiles (${kTileOverlapMm.toStringAsFixed(0)} mm '
                'overlap)',
      ));
    }
  }
  return PdfExportResult(
    bytes: _assemblePdf(pageStreams, page),
    pageCount: pageStreams.length,
  );
}

String _pageStream({
  required PatternDesign design,
  required double tileMinX,
  required double tileMinY,
  required double tileW,
  required double tileH,
  required double scale,
  required PdfPageSpec page,
  required double margin,
  required String? tileLabel,
  required String scaleNote,
}) {
  final StringBuffer s = StringBuffer();
  // Drawing origin: pattern metres → page points, y-up (PDF is y-up and
  // patterns are y-up too).
  final double originX = margin;
  final double originY = margin + 70;
  double X(double mx) => originX + (mx - tileMinX) * 1000 * scale * kPtPerMm;
  double Y(double my) => originY + (my - tileMinY) * 1000 * scale * kPtPerMm;

  // Clip to the drawing area.
  s.writeln('q');
  s.writeln('$margin ${margin + 70} ${page.widthPt - 2 * margin} '
      '${page.heightPt - 2 * margin - 70} re W n');
  s.writeln('1 w 0 0 0 RG 0 0 0 G');

  for (final PatternPiece p in design.pieces) {
    for (final Contour2 c in p.outerContours) {
      _strokeContour(s, c, X, Y, scale, solid: true);
    }
    for (final Contour2 c in p.holes) {
      _strokeContour(s, c, X, Y, scale, solid: true);
    }
    for (final LineAnnotation line in p.lines) {
      if (line.role == 'seam') {
        s.writeln('0 0 1 RG'); // blue
      } else if (line.role == 'construction') {
        s.writeln('0.6 0.6 0.6 RG');
      }
      s.writeln('${X(line.a.x)} ${Y(line.a.y)} m '
          '${X(line.b.x)} ${Y(line.b.y)} l S');
      s.writeln('0 0 0 RG');
    }
    for (final DimensionAnnotation dim in p.dimensions) {
      s.writeln('0.2 0.5 0.2 RG');
      s.writeln('${X(dim.a.x)} ${Y(dim.a.y)} m '
          '${X(dim.b.x)} ${Y(dim.b.y)} l S');
      s.writeln('0 0 0 RG');
      s.writeln('BT /F1 7 Tf ${X((dim.a.x + dim.b.x) / 2)} '
          '${Y((dim.a.y + dim.b.y) / 2) + 3} Td (${_esc(dim.text)}) Tj ET');
    }
  }
  s.writeln('Q');

  // ── calibration ruler: 100 mm at the applied scale ──────────────────
  final double rulerLen = 100 * scale * kPtPerMm;
  final double rulerX = margin;
  final double rulerY = 40;
  s.writeln('1.2 w');
  s.writeln('$rulerX $rulerY m ${rulerX + rulerLen} $rulerY l S');
  for (int i = 0; i <= 10; i++) {
    final double x = rulerX + rulerLen * i / 10;
    final double h = i % 5 == 0 ? 6 : 3.5;
    s.writeln('$x $rulerY m $x ${rulerY + h} l S');
  }
  s.writeln('1 w');
  s.writeln('BT /F1 7 Tf ${rulerX} ${rulerY - 12} Td '
      '(100 mm calibration - verify with a ruler after printing at 100%) '
      'Tj ET');

  // ── title block ──────────────────────────────────────────────────────
  final String family = design.familyId;
  final String grade = design.material.grade;
  final double massPer = design.material.densityKgM3 > 0
      ? design.material.densityKgM3 *
          design.pieces.fold<double>(0, (a, p) => a + p.netAreaM2) *
          design.thicknessM
      : 0;
  final List<String> lines = <String>[
    'MWP Fabrication Studio — ${design.canonicalDims.isNotEmpty ? family : family} '
        'pattern · design ${design.designId} rev ${design.revision}',
    'Material: ${design.material.grade} (${design.material.condition}) · '
        't = ${(design.thicknessM * 1000).toStringAsFixed(2)} mm · qty '
        '${design.quantity} · engine ${design.engineId} v${design.engineVersion}',
    scaleNote +
        (tileLabel != null ? ' · $tileLabel' : '') +
        ' · theoretical mass ${massPer.toStringAsFixed(3)} kg/piece @ '
        '${design.material.densityKgM3.toStringAsFixed(0)} kg/m³',
    'Pattern data is model geometry — verify on stock before cutting.',
  ];
  double ty = page.heightPt - 40;
  for (final String line in lines) {
    s.writeln('BT /F1 8 Tf ${margin} $ty Td (${_esc(line)}) Tj ET');
    ty -= 11;
  }
  return s.toString();
}

void _strokeContour(
  StringBuffer s,
  Contour2 c,
  double Function(double) X,
  double Function(double) Y,
  double scale, {
  required bool solid,
}) {
  final List<Vec2> pts = c.sample();
  if (pts.length < 2) return;
  s.writeln('${X(pts.first.x)} ${Y(pts.first.y)} m');
  for (int i = 1; i < pts.length; i++) {
    s.writeln('${X(pts[i].x)} ${Y(pts[i].y)} l');
  }
  s.writeln('h S'); // close + stroke
}

String _esc(String t) => t
    .replaceAll('\\', '\\\\')
    .replaceAll('(', '\\(')
    .replaceAll(')', '\\)');

List<int> _assemblePdf(List<String> pageStreams, PdfPageSpec page) {
  final BytesBuilder out = BytesBuilder();
  final List<int> offsets = <int>[];

  void add(String s) => out.add(s.codeUnits);

  add('%PDF-1.4\n');
  // Binary comment line as recommended by the spec.
  out.add(<int>[0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

  int objNum = 0;
  int writeObj(List<String> body) {
    objNum += 1;
    offsets.add(out.length);
    add('$objNum 0 obj\n');
    for (final String l in body) {
      add(l);
      add('\n');
    }
    add('endobj\n');
    return objNum;
  }

  // Object ids: 1 catalog, 2 pages, then per page: page, content; font last.
  final int pageCount = pageStreams.length;
  final int fontId = 3 + pageCount * 2;
  final List<int> pageIds = <int>[];
  final List<int> contentIds = <int>[];
  for (int i = 0; i < pageCount; i++) {
    pageIds.add(3 + i * 2);
    contentIds.add(4 + i * 2);
  }

  writeObj(<String>['<< /Type /Catalog /Pages 2 0 R >>']);
  writeObj(<String>[
    '<< /Type /Pages /Kids [${pageIds.map((int id) => '$id 0 R').join(' ')}] '
        '/Count $pageCount >>',
  ]);
  for (int i = 0; i < pageCount; i++) {
    writeObj(<String>[
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${page.widthPt} '
          '${page.heightPt}] /Contents ${contentIds[i]} 0 R '
          '/Resources << /Font << /F1 ${fontId} 0 R >> >> >>',
    ]);
    final List<int> streamBytes = pageStreams[i].codeUnits;
    writeObj(<String>[
      '<< /Length ${streamBytes.length + 1} >>', // body + trailing newline
      'stream',
      pageStreams[i],
      'endstream',
    ]);
  }
  writeObj(<String>[
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding '
        '/WinAnsiEncoding >>',
  ]);

  final int xrefStart = out.length;
  // Objects written: catalog + pages + page/content pairs + font;
  // xref adds one free entry at index 0.
  final int count = 4 + pageCount * 2;
  final StringBuffer xref = StringBuffer();
  xref.writeln('xref');
  xref.writeln('0 $count');
  xref.writeln('0000000000 65535 f ');
  for (int i = 0; i < count - 1; i++) {
    final String off = offsets[i].toString().padLeft(10, '0');
    xref.writeln('$off 00000 n ');
  }
  assert(offsets.length == count - 1);
  xref.writeln('trailer');
  xref.writeln('<< /Size $count /Root 1 0 R >>');
  xref.writeln('startxref');
  xref.writeln('$xrefStart');
  xref.write('%%EOF');
  add(xref.toString());
  return out.toBytes();
}
