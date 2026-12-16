/// Hand-written text-document PDF (Phase 06) — quotations, invoices and
/// reports share this engine, following the Phase 04/05 pattern of building
/// PDF 1.4 bytes directly with no package and a correct xref table.
///
/// The document model is text-first: every producer lays out Helvetica lines
/// and hairline rules on A4 pages, which is what a quotation and a report
/// actually need. Pagination is explicit — callers receive [PdfTextDocument]
/// with all pages, so preview and export render from the same element list
/// (m54: "the preview must match the exported file").
///
/// Coordinate system: PDF points, origin top-left for layout convenience
/// (converted to PDF's bottom-left origin when the content stream is
/// written).
library;

import 'dart:typed_data';

const double kA4WidthPt = 595.276;
const double kA4HeightPt = 841.89;

/// One positioned element on a page.
class PdfTextElement {
  const PdfTextElement({
    required this.x,
    required this.y,
    required this.text,
    this.size = 10,
    this.bold = false,
    this.gray = 0,
    this.align = 'left',
  });

  final double x;
  final double y;
  final String text;
  final double size;
  final bool bold;

  /// 0 = black, 1 = white (0…1 grayscale stroke/fill).
  final double gray;

  /// left | right | center — right/center are resolved against [x] as the
  /// anchor edge/centre by the writer.
  final String align;
}

class PdfRuleElement {
  const PdfRuleElement({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    this.widthPt = 0.7,
    this.gray = 0.8,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double widthPt;
  final double gray;
}

class PdfBoxElement {
  const PdfBoxElement({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.filled = false,
    this.gray = 0.95,
    this.strokeGray = 0.85,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final bool filled;
  final double gray;
  final double strokeGray;
}

/// A laid-out page: elements in paint order.
class PdfTextPage {
  PdfTextPage();

  final List<Object> elements = <Object>[];

  void text(PdfTextElement e) => elements.add(e);
  void rule(PdfRuleElement e) => elements.add(e);
  void box(PdfBoxElement e) => elements.add(e);
}

class PdfTextDocument {
  const PdfTextDocument({required this.pages, required this.title});

  final List<PdfTextPage> pages;
  final String title;
}

/// Escapes a PDF literal-string body. Non-ASCII is dropped to '?' so the
/// file stays 7-bit clean without embedding a font subset — quotations print
/// the workshop's own text, and the layout tells the user when a character
/// cannot be represented.
String pdfEscape(String input) {
  final StringBuffer out = StringBuffer();
  for (final int rune in input.runes) {
    if (rune == 0x28 || rune == 0x29 || rune == 0x5c) {
      out.write('\\${String.fromCharCode(rune)}');
    } else if (rune >= 32 && rune < 127) {
      out.writeCharCode(rune);
    } else {
      out.write('?');
    }
  }
  return out.toString();
}

/// Width of [text] in Helvetica points at [size] — good enough for column
/// alignment (average glyph ≈ 0.52 em; tabular digits are 0.556 em).
double approximateTextWidth(String text, double size, {bool bold = false}) {
  double w = 0;
  for (final int rune in text.runes) {
    final bool digit = rune >= 48 && rune <= 57;
    if (digit) {
      w += 0.556;
    } else if (rune == 32) {
      w += 0.278;
    } else if (rune >= 65 && rune <= 90) {
      w += bold ? 0.722 : 0.667;
    } else if (rune >= 97 && rune <= 122) {
      w += bold ? 0.556 : 0.5;
    } else {
      w += 0.5;
    }
  }
  return w * size;
}

/// Wraps [text] to [maxWidth] at [size], breaking on spaces and hard-
/// splitting words that cannot fit. Never returns an empty list for
/// non-empty input.
List<String> wrapText(String text, double maxWidth, double size,
    {bool bold = false}) {
  final String normalized = text.replaceAll('\n', ' ').trim();
  if (normalized.isEmpty) return <String>[''];
  final List<String> words = normalized.split(RegExp(r'\s+'));
  final List<String> lines = <String>[];
  String current = '';
  for (final String word in words) {
    final String candidate =
        current.isEmpty ? word : '$current $word';
    if (approximateTextWidth(candidate, size, bold: bold) <= maxWidth) {
      current = candidate;
      continue;
    }
    if (current.isNotEmpty) {
      lines.add(current);
      current = '';
    }
    if (approximateTextWidth(word, size, bold: bold) <= maxWidth) {
      current = word;
      continue;
    }
    // Hard-split an over-long word (paths, reference codes).
    String chunk = '';
    for (final int rune in word.runes) {
      final String next = chunk + String.fromCharCode(rune);
      if (approximateTextWidth(next, size, bold: bold) > maxWidth &&
          chunk.isNotEmpty) {
        lines.add(chunk);
        chunk = String.fromCharCode(rune);
      } else {
        chunk = next;
      }
    }
    current = chunk;
  }
  if (current.isNotEmpty) lines.add(current);
  return lines.isEmpty ? <String>[''] : lines;
}

/// Assembles the pages into PDF 1.4 bytes: one font, one page object per
/// sheet, content streams in paint order, correct xref offsets.
Uint8List buildTextPdf(PdfTextDocument document) {
  final BytesBuilder out = BytesBuilder();
  final List<int> offsets = <int>[];

  void put(String s) => out.add(s.codeUnits);

  put('%PDF-1.4\n');
  // Binary comment marks the file as binary-capable (spec recommendation).
  out.add(<int>[0x25, 0xe2, 0xe3, 0xcf, 0xd3, 0x0a]);

  // Object numbering: 1 = catalog, 2 = pages, 3 = regular font, 4 = bold
  // font, 5.. = page + content pairs.
  final int pageCount = document.pages.length;
  final int firstPageObj = 5;
  final List<int> pageObjIds = <int>[
    for (int i = 0; i < pageCount; i++) firstPageObj + i * 2,
  ];
  final List<int> contentObjIds = <int>[
    for (int i = 0; i < pageCount; i++) firstPageObj + i * 2 + 1,
  ];

  int objNum = 0;
  void beginObject() {
    objNum += 1;
    offsets.add(out.length);
    put('$objNum 0 obj\n');
  }

  void endObject() => put('endobj\n');

  beginObject(); // 1: catalog
  put('<< /Type /Catalog /Pages 2 0 R >>\n');
  endObject();

  beginObject(); // 2: pages tree
  final String kids =
      pageObjIds.map((int id) => '$id 0 R').join(' ');
  put('<< /Type /Pages /Count $pageCount /Kids [$kids] >>\n');
  endObject();

  beginObject(); // 3: base font
  put('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\n');
  endObject();

  beginObject(); // 4: bold font — base-14 family, no embedding needed
  put('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\n');
  endObject();

  for (int i = 0; i < pageCount; i++) {
    final PdfTextPage page = document.pages[i];
    beginObject(); // page object
    put(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $kA4WidthPt $kA4HeightPt] '
      '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
      '/Contents ${contentObjIds[i]} 0 R >>\n',
    );
    endObject();

    final StringBuffer content = StringBuffer();
    for (final Object el in page.elements) {
      if (el is PdfTextElement) {
        // Convert top-left layout y to PDF bottom-left y.
        final double pdfY = kA4HeightPt - el.y;
        final String font = el.bold ? '/F2' : '/F1';
        double x = el.x;
        if (el.align == 'right') {
          x = el.x - approximateTextWidth(el.text, el.size, bold: el.bold);
        } else if (el.align == 'center') {
          x = el.x - approximateTextWidth(el.text, el.size, bold: el.bold) / 2;
        }
        content.writeln(
          'BT $font ${el.size} Tf ${el.gray} g 1 0 0 1 ${x.toStringAsFixed(2)} '
          '${pdfY.toStringAsFixed(2)} Tm (${pdfEscape(el.text)}) Tj ET',
        );
      } else if (el is PdfRuleElement) {
        final double y1 = kA4HeightPt - el.y1;
        final double y2 = kA4HeightPt - el.y2;
        content.writeln(
          '${el.gray} G ${el.widthPt} w ${el.x1.toStringAsFixed(2)} '
          '${y1.toStringAsFixed(2)} m ${el.x2.toStringAsFixed(2)} '
          '${y2.toStringAsFixed(2)} l S',
        );
      } else if (el is PdfBoxElement) {
        final double y = kA4HeightPt - el.y - el.height;
        if (el.filled) {
          content.writeln(
            '${el.gray} g ${el.x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} '
            '${el.width.toStringAsFixed(2)} ${el.height.toStringAsFixed(2)} re f 0 g',
          );
        } else {
          content.writeln(
            '${el.strokeGray} G 0.7 w ${el.x.toStringAsFixed(2)} '
            '${y.toStringAsFixed(2)} ${el.width.toStringAsFixed(2)} '
            '${el.height.toStringAsFixed(2)} re S',
          );
        }
      }
    }
    final String stream = content.toString();
    beginObject(); // content object
    put('<< /Length ${stream.codeUnits.length} >>\nstream\n');
    put(stream);
    put('endstream\n');
    endObject();
  }

  final int xrefPos = out.length;
  final int size = objNum + 1;
  final StringBuffer xref = StringBuffer('xref\n0 $size\n');
  xref.writeln('0000000000 65535 f ');
  for (final int off in offsets) {
    xref.writeln('${off.toString().padLeft(10, '0')} 00000 n ');
  }
  put(xref.toString());
  put('trailer\n<< /Size $size /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF');
  return out.toBytes();
}
