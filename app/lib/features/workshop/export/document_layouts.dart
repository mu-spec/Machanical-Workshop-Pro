/// Document page layouts (m53/m54/m58): quotation, invoice and report —
/// all three composed from the shared text-PDF engine, all three fed by
/// the same `QuotationDocument` model the preview renders. This is the
/// "preview must match the exported file" contract: the screen and the
/// PDF read identical strings, so they cannot disagree.
///
/// Engine facts this file honours: `PdfTextElement.align` is a string
/// ('left' | 'right' | 'center') resolved against `x` as the anchor edge;
/// there is no per-element width — wrapping happens here through
/// `wrapText`, and `PdfRuleElement` needs both `y1` and `y2`.
library;

import 'quotation_document.dart';
import 'text_pdf.dart';

const double _kMargin = 54;
const double _kContentW = kA4WidthPt - _kMargin * 2;
const double _topMargin = 58;

double _right(double value) => kA4WidthPt - _kMargin - value;

// ── Quotation (m54) ──────────────────────────────────────────────────────

/// A4 pages for one quotation. The document model owns the *content*; this
/// function owns only where the blocks land on paper.
List<PdfTextPage> layoutQuotationPdf(QuotationDocument doc) {
  final List<PdfTextPage> pages = <PdfTextPage>[];
  PdfTextPage page = PdfTextPage();
  double y = _topMargin;

  void header(String line) {
    page.text(PdfTextElement(
      x: _right(0),
      y: y,
      text: line,
      size: 8.5,
      gray: 0.35,
      align: 'right',
    ));
    y += 11;
  }

  // Identity band.
  page.text(PdfTextElement(
    x: _kMargin,
    y: y,
    text: doc.title,
    size: 18,
    bold: true,
  ));
  y += 16;
  header(doc.numberLine);
  header('${doc.revisionText} · ${doc.status.toUpperCase()} · '
      'Issued ${doc.issuedDateText} · Valid until ${doc.validityText}');
  y += 4;
  page.rule(PdfRuleElement(x1: _kMargin, x2: _right(0), y1: y, y2: y));
  y += 16;

  // Bill to (left) / From (right).
  double leftY = y;
  double rightY = y;
  page.text(PdfTextElement(
    x: _kMargin,
    y: leftY,
    text: doc.customerTitle,
    size: 10,
    bold: true,
  ));
  leftY += 12;
  for (final String line in doc.customerLines) {
    page.text(PdfTextElement(x: _kMargin, y: leftY, text: line, size: 9, gray: 0.2));
    leftY += 11;
  }
  for (final String line in doc.workshopLines) {
    page.text(PdfTextElement(
      x: _right(0),
      y: rightY,
      text: line,
      size: 9,
      gray: 0.2,
      align: 'right',
    ));
    rightY += 11;
  }
  if (doc.projectLine.isNotEmpty) {
    page.text(PdfTextElement(
      x: _kMargin,
      y: leftY + 4,
      text: 'Project: ${doc.projectLine}',
      size: 9,
      gray: 0.25,
    ));
    leftY += 15;
  }
  final double blockBottom = leftY > rightY ? leftY : rightY;
  y = blockBottom > y ? blockBottom + 14 : y + 8;

  // Line items. Columns: description | qty unit | unit price | disc | amount.
  const List<String> heads = <String>[
    'Item', 'Qty', 'Unit price', 'Disc', 'Amount',
  ];
  const List<double> widths = <double>[190, 60, 80, 55, 80];
  final List<double> colLeft = <double>[];
  final List<double> colRight = <double>[];
  double cursor = _kMargin;
  for (final double w in widths) {
    colLeft.add(cursor);
    colRight.add(cursor + w);
    cursor += w;
  }

  void tableHead() {
    for (int c = 0; c < heads.length; c++) {
      page.text(PdfTextElement(
        x: c == 0 ? colLeft[c] : colRight[c],
        y: y,
        text: heads[c],
        size: 8,
        gray: 0.4,
        align: c == 0 ? 'left' : 'right',
      ));
    }
    y += 10;
    page.rule(PdfRuleElement(x1: _kMargin, x2: _right(0), y1: y, y2: y));
    y += 6;
  }

  tableHead();
  int pageNo = 1;
  for (final QuotationLineView line in doc.lines) {
    final String cell0 = line.description.isEmpty
        ? line.kindLabel
        : '${line.kindLabel} · ${line.description}';
    final String qtyCell =
        line.quantityText.isEmpty ? '—' : '${line.quantityText} ${line.unit}';
    final List<String> texts = <String>[
      cell0,
      qtyCell,
      line.unitPriceText,
      line.discountText,
      line.amountText,
    ];
    final List<String> wrapped = wrapText(texts[0], widths[0], 9);
    final double rowH = 8 + wrapped.length * 11.0;
    if (y + rowH > kA4HeightPt - 120) {
      // Footer is stamped once at the end for every page — never here.
      page = PdfTextPage();
      pages.add(page);
      pageNo += 1;
      y = _topMargin;
      header('${doc.numberLine} · ${doc.revisionText} · continued');
      tableHead();
    }
    for (int r = 0; r < wrapped.length; r++) {
      page.text(PdfTextElement(
        x: colLeft[0],
        y: y,
        text: wrapped[r],
        size: 9,
      ));
      if (r == 0) {
        for (int c = 1; c < texts.length; c++) {
          page.text(PdfTextElement(
            x: colRight[c],
            y: y,
            text: texts[c],
            size: 9,
            align: 'right',
          ));
        }
      }
      y += 11;
    }
    y += 2;
    page.rule(PdfRuleElement(
        x1: _kMargin, x2: _right(0), y1: y, y2: y, gray: 0.88));
    y += 4;
  }
  pages.add(page);

  // Totals + terms — after the possible page break so they always land
  // on the page that is actually last.
  if (y > kA4HeightPt - 240) {
    page = PdfTextPage();
    pages.add(page);
    y = _topMargin;
  }
  final PdfTextPage last = pages.last;
  final double tx = _right(180);

  void totalRow(String label, String value, {bool bold = false}) {
    last.text(PdfTextElement(
      x: tx,
      y: y,
      text: label,
      size: 9.5,
      bold: bold,
      gray: bold ? 0.0 : 0.25,
    ));
    last.text(PdfTextElement(
      x: _right(0),
      y: y,
      text: value,
      size: 9.5,
      bold: bold,
      align: 'right',
    ));
    y += 12;
  }

  totalRow('Subtotal', doc.totals.subtotalText);
  if (doc.totals.discountText != '—') {
    totalRow('Discount', doc.totals.discountText);
  }
  if (doc.totals.taxText != '—') totalRow('Tax', doc.totals.taxText);
  if (doc.totals.overheadText != '—') {
    totalRow('Overhead', doc.totals.overheadText);
  }
  last.rule(PdfRuleElement(x1: tx, x2: _right(0), y1: y, y2: y));
  y += 8;
  totalRow('Total', doc.totals.totalText, bold: true);
  if (doc.totals.hasMarkup) {
    final String costLine = 'Cost ${doc.totals.costText} · '
        'markup ${doc.totals.markupText} · '
        'margin ${doc.totals.marginText} (estimates)';
    for (final String l in wrapText(costLine, _right(0) - tx, 7.5)) {
      last.text(PdfTextElement(x: tx, y: y, text: l, size: 7.5, gray: 0.4));
      y += 9;
    }
  }

  if (doc.terms.isNotEmpty) {
    y += 6;
    for (final String line in wrapText('Terms: ${doc.terms}', _kContentW, 9)) {
      last.text(PdfTextElement(x: _kMargin, y: y, text: line, size: 9, gray: 0.2));
      y += 11;
    }
  }
  if (doc.paymentInstructions.isNotEmpty) {
    y += 4;
    for (final String line
        in wrapText('Payment: ${doc.paymentInstructions}', _kContentW, 9)) {
      last.text(PdfTextElement(x: _kMargin, y: y, text: line, size: 9, gray: 0.2));
      y += 11;
    }
  }

  final String stamp = doc.isDraft
      ? 'DRAFT — not an offer until issued'
      : (doc.outdated ? 'SOURCE CHANGED — see quotation history' : '');
  for (int i = 0; i < pages.length; i++) {
    _footer(pages[i], i + 1, pages.length, stamp);
  }
  return pages;
}

// ── Invoice / receipt record ─────────────────────────────────────────────

List<PdfTextPage> layoutInvoicePdf({
  required String number,
  required String kindLabel,
  required String status,
  required String issuedDateText,
  required String dueDateText,
  required String workshopName,
  required List<String> workshopLines,
  required String customerTitle,
  required List<String> customerLines,
  required String projectLine,
  required String amountText,
  required String currency,
  required String reference,
  required String notes,
  required String quoteNumber,
}) {
  final PdfTextPage page = PdfTextPage();
  double y = _topMargin;

  void put(String text,
      {double size = 10,
      bool bold = false,
      double gray = 0.0,
      double x = _kMargin,
      String align = 'left'}) {
    page.text(PdfTextElement(
      x: x,
      y: y,
      text: text,
      size: size,
      bold: bold,
      gray: gray,
      align: align,
    ));
    y += size + 4;
  }

  put('Workshop records · ${kindLabel.toUpperCase()}',
      size: 8.5, gray: 0.4);
  put('$number — $status', size: 18, bold: true);
  put('Issued $issuedDateText · Due $dueDateText', size: 9, gray: 0.3);
  page.rule(PdfRuleElement(x1: _kMargin, x2: _right(0), y1: y, y2: y));
  y += 14;

  put(customerTitle, size: 11, bold: true);
  for (final String line in customerLines) put(line, size: 9, gray: 0.2);
  y += 6;
  put('From', size: 8.5, gray: 0.4);
  if (workshopName.isNotEmpty) put(workshopName, size: 9.5, bold: true);
  for (final String line in workshopLines) put(line, size: 9, gray: 0.2);
  if (projectLine.isNotEmpty) {
    y += 4;
    put('Project: $projectLine', size: 9, gray: 0.25);
  }
  y += 8;
  page.rule(PdfRuleElement(x1: _kMargin, x2: _right(0), y1: y, y2: y));
  y += 14;

  put('Amount due', size: 8.5, gray: 0.4);
  put('$amountText $currency', size: 20, bold: true);
  y += 6;
  if (quoteNumber.isNotEmpty) {
    put('From quotation $quoteNumber', size: 9, gray: 0.25);
  }
  if (reference.isNotEmpty) put('Reference: $reference', size: 9, gray: 0.25);
  for (final String line in wrapText('Notes: $notes', _kContentW, 9)) {
    put(line, size: 9, gray: 0.2);
  }

  y = kA4HeightPt - 70;
  for (final String line in wrapText(
    'Record only — this document does not send an invoice or take a '
    'payment. Amounts as recorded; no tax or banking action is claimed.',
    _kContentW,
    7.5,
  )) {
    page.text(PdfTextElement(x: _kMargin, y: y, text: line, size: 7.5, gray: 0.45));
    y += 9;
  }
  return <PdfTextPage>[page];
}

// ── Reports (m58) ────────────────────────────────────────────────────────

class ReportBlock {
  const ReportBlock({required this.title, required this.rows});

  final String title;

  /// Each row: already-formatted cells, one line in the report.
  final List<ReportRow> rows;
}

class ReportRow {
  const ReportRow({required this.cells, this.emphasised = false});

  final List<String> cells;
  final bool emphasised;
}

List<PdfTextPage> layoutReportPdf({
  required String title,
  required String subtitle,
  required List<String> filters,
  required List<ReportBlock> blocks,
  required String currencyNote,
}) {
  final List<PdfTextPage> pages = <PdfTextPage>[];
  PdfTextPage page = PdfTextPage();
  double y = _topMargin;

  page.text(PdfTextElement(x: _kMargin, y: y, text: title, size: 17, bold: true));
  y += 16;
  page.text(PdfTextElement(x: _kMargin, y: y, text: subtitle, size: 9, gray: 0.35));
  y += 12;
  for (final String f in filters) {
    page.text(PdfTextElement(x: _kMargin, y: y, text: f, size: 8.5, gray: 0.35));
    y += 11;
  }
  y += 2;
  page.rule(PdfRuleElement(x1: _kMargin, x2: _right(0), y1: y, y2: y));
  y += 16;

  for (final ReportBlock block in blocks) {
    if (y > kA4HeightPt - 120) {
      page = PdfTextPage();
      pages.add(page);
      y = _topMargin;
    }
    page.text(PdfTextElement(x: _kMargin, y: y, text: block.title, size: 12, bold: true));
    y += 15;
    if (block.rows.isEmpty) {
      page.text(PdfTextElement(
        x: _kMargin,
        y: y,
        text: 'No rows for the current filters.',
        size: 9,
        gray: 0.4,
      ));
      y += 16;
      continue;
    }
    // First column wide (label), the rest share the remainder; the last
    // column is right-aligned to the content edge.
    final int cols = block.rows.first.cells.length;
    final double firstW = cols <= 1 ? _kContentW : _kContentW * 0.55;
    final double restW = cols <= 1 ? 0 : (_kContentW - firstW) / (cols - 1);
    for (final ReportRow row in block.rows) {
      final List<String> wrapped =
          wrapText(row.cells.isEmpty ? '' : row.cells.first, firstW, 9);
      final double rowH = 6 + wrapped.length * 11.0;
      if (y + rowH > kA4HeightPt - 120) {
        page = PdfTextPage();
        pages.add(page);
        y = _topMargin;
      }
      for (int r = 0; r < wrapped.length; r++) {
        page.text(PdfTextElement(
          x: _kMargin,
          y: y,
          text: wrapped[r],
          size: 9,
          bold: row.emphasised && r == 0,
        ));
        for (int c = 1; c < row.cells.length; c++) {
          final bool lastCol = c == row.cells.length - 1;
          page.text(PdfTextElement(
            x: lastCol ? _right(0) : _kMargin + firstW + restW * (c - 1),
            y: y,
            text: row.cells[c],
            size: 9,
            bold: row.emphasised,
            gray: row.emphasised ? 0.0 : 0.15,
            align: lastCol ? 'right' : 'left',
          ));
        }
        y += 11;
      }
      y += 4;
      page.rule(PdfRuleElement(
          x1: _kMargin, x2: _right(0), y1: y, y2: y, gray: 0.9));
      y += 4;
    }
    y += 10;
  }

  if (currencyNote.isNotEmpty) {
    if (y > kA4HeightPt - 90) {
      page = PdfTextPage();
      pages.add(page);
      y = _topMargin;
    }
    for (final String line in wrapText(currencyNote, _kContentW, 8)) {
      page.text(PdfTextElement(x: _kMargin, y: y, text: line, size: 8, gray: 0.4));
      y += 10;
    }
  }

  pages.add(page);
  for (int i = 0; i < pages.length; i++) {
    _footer(pages[i], i + 1, pages.length, '');
  }
  return pages;
}

// ── shared ───────────────────────────────────────────────────────────────

void _footer(PdfTextPage page, int pageNo, int pages, String stamp) {
  page.rule(PdfRuleElement(
    x1: _kMargin,
    x2: kA4WidthPt - _kMargin,
    y1: kA4HeightPt - 46,
    y2: kA4HeightPt - 46,
    gray: 0.85,
  ));
  page.text(PdfTextElement(
    x: _kMargin,
    y: kA4HeightPt - 38,
    text: stamp.isEmpty
        ? 'Page $pageNo of $pages'
        : '$stamp · Page $pageNo of $pages',
    size: 7.5,
    gray: 0.45,
  ));
}
