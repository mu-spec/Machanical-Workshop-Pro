/// Report and document export: CSV exactness (RFC 4180 quoting, formula
/// neutralisation), file-name safety, and real PDF bytes (magic header,
/// trailer, the same text on the page the preview showed). The save
/// dialog itself — including its cancel path — needs a platform channel
/// and is covered by source inspection, not this file. Not executed in
/// the authoring workspace (analyze/test are owner-run).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/workshop/export/document_exporter.dart';
import 'package:mwp_workshop/features/workshop/export/document_layouts.dart';
import 'package:mwp_workshop/features/workshop/export/quotation_document.dart';
import 'package:mwp_workshop/features/workshop/export/text_pdf.dart';

QuotationDocument _doc({bool draft = true, bool outdated = false}) {
  return QuotationDocument(
    numberLine: draft ? 'Not issued yet' : 'Q-0001',
    revisionText: 'Revision 1',
    status: draft ? 'draft' : 'issued',
    issuedDateText: draft ? '—' : '2026-03-01',
    validityText: draft ? '—' : '2026-03-31',
    title: 'Bracket set',
    workshopLines: <String>['Workshop Co', '1 Foundry Road'],
    customerTitle: 'Acme Fab',
    customerLines: <String>['Acme Fab Ltd'],
    projectLine: 'Booth frame · JOB-2026-014',
    lines: <QuotationLineView>[
      const QuotationLineView(
        kindLabel: 'Material',
        description: 'Plate 1000×1000',
        quantityText: '2',
        unit: 'sheet',
        unitPriceText: '45.00',
        discountText: '—',
        amountText: '90.00',
      ),
    ],
    totals: const QuotationTotalsView(
      subtotalText: '90.00',
      discountText: '—',
      taxText: '—',
      overheadText: '—',
      totalText: '90.00',
      currency: 'USD',
      hasMarkup: false,
      markupText: '—',
      marginText: '—',
      costText: '—',
    ),
    terms: 'Valid 30 days.',
    paymentInstructions: 'Bank transfer.',
    currency: 'USD',
    isDraft: draft,
    outdated: outdated,
  );
}

void main() {
  group('buildCsv', () {
    test('rows join with CRLF and quote only what needs it', () {
      final String csv = DocumentExporter.buildCsv(<List<String>>[
        <String>['name', 'qty'],
        <String>['plain', '1'],
        <String>['has,comma', '2'],
        <String>['has "quote"', '3'],
        <String>['line\nbreak', '4'],
      ]);
      expect(csv, contains('name,qty\r\n'));
      expect(csv, contains('"has,comma",2'));
      expect(csv, contains('"has ""quote""",3'));
      expect(csv, contains('"line\nbreak",4'));
      expect(csv.split('\r\n').length, 5,
          reason: 'header + 4 rows, joined without a trailing CRLF');
    });

    test('spreadsheet formula starters are neutralised', () {
      final String csv = DocumentExporter.buildCsv(<List<String>>[
        <String>['=SUM(A1:A9)'],
        <String>['+1'],
        <String>['-1'],
        <String>['@cmd'],
        <String>['safe'],
      ]);
      expect(csv, contains("'=SUM(A1:A9)"));
      expect(csv, contains("'+1"));
      expect(csv, contains("'-1"));
      expect(csv, contains("'@cmd"));
      expect(csv, contains('safe'));
      expect(csv.split('\r\n').first, "'=SUM(A1:A9)",
          reason: 'the cell never starts with a bare =');
    });
  });

  group('safeFileName', () {
    test('keeps a sane stem and the requested extension', () {
      expect(DocumentExporter.safeFileName('Q-0001', 'pdf'), 'Q-0001.pdf');
      expect(DocumentExporter.safeFileName('Q-0001.pdf', 'pdf'),
          'Q-0001.pdf');
      expect(
        DocumentExporter.safeFileName('weird name/../x', 'csv'),
        'weird-name-..-x.csv',
        reason: 'path separators become dashes; no slash ever remains',
      );
      expect(DocumentExporter.safeFileName('', 'pdf'), 'document.pdf');
      final String long =
          DocumentExporter.safeFileName('a' * 200, 'pdf');
      expect(long.length, lessThanOrEqualTo('document.pdf'.length + 60));
      expect(long.endsWith('.pdf'), isTrue);
    });
  });

  group('PDF bytes', () {
    test('the shared engine produces a real PDF with header and trailer',
        () {
      final Uint8List pdf = buildTextPdf(PdfTextDocument(
        pages: <PdfTextPage>[PdfTextPage()..text(const PdfTextElement(
              x: 72,
              y: 720,
              text: 'Hello fixture',
              size: 12,
            ))],
        title: 'Fixture',
      ));
      final String head = String.fromCharCodes(pdf.sublist(0, 8));
      expect(head, startsWith('%PDF-1.4'));
      final String tail = String.fromCharCodes(
          pdf.sublist(pdf.length - 64 > 0 ? pdf.length - 64 : 0));
      expect(tail, contains('%%EOF'));
      final String all = utf8.decode(pdf, allowMalformed: true);
      expect(all, contains('/Type /Catalog'));
      expect(all, contains('/Type /Page'));
      expect(all, contains('Hello fixture'));
    });

    test('quotation layout renders the same text the preview shows',
        () {
      final QuotationDocument doc = _doc();
      final List<PdfTextPage> pages = layoutQuotationPdf(doc);
      expect(pages, isNotEmpty);

      final String allText = pages
          .expand((PdfTextPage p) => p.elements)
          .whereType<PdfTextElement>()
          .map((PdfTextElement e) => e.text)
          .join('\n');
      expect(allText, contains('Bracket set'));
      expect(allText, contains('Acme Fab'));
      expect(allText, contains('Plate 1000×1000'),
          reason: 'the element keeps the real text; pdfEscape turns it '
              'into ? only when the bytes are written');
      expect(allText, contains('90.00'));
      expect(allText, contains('Terms: Valid 30 days.'));

      final Uint8List pdf = buildTextPdf(
          PdfTextDocument(pages: pages, title: doc.title));
      expect(String.fromCharCodes(pdf.sublist(0, 8)), startsWith('%PDF'));
    });

    test('drafts and stale sources carry their honest stamps', () {
      final String draftText = layoutQuotationPdf(_doc(draft: true))
          .expand((PdfTextPage p) => p.elements)
          .whereType<PdfTextElement>()
          .map((PdfTextElement e) => e.text)
          .join('\n');
      expect(draftText, contains('DRAFT'));

      final String staleText = layoutQuotationPdf(
              _doc(draft: false, outdated: true))
          .expand((PdfTextPage p) => p.elements)
          .whereType<PdfTextElement>()
          .map((PdfTextElement e) => e.text)
          .join('\n');
      expect(staleText, contains('SOURCE CHANGED'));
      expect(staleText, contains('Q-0001'));
    });

    test('report layout renders blocks, rows and the currency note', () {
      final List<PdfTextPage> pages = layoutReportPdf(
        title: 'Workshop report',
        subtitle: '2026-12-12',
        filters: <String>['Source: persisted data only'],
        blocks: <ReportBlock>[
          ReportBlock(
            title: 'Quotations by status',
            rows: <ReportRow>[
              const ReportRow(cells: <String>['issued', '3']),
              const ReportRow(cells: <String>['Total (USD)', '1,234.00'],
                  emphasised: true),
            ],
          ),
        ],
        currencyNote: 'Mixed currencies are never summed.',
      );
      expect(pages, isNotEmpty);
      final String allText = pages
          .expand((PdfTextPage p) => p.elements)
          .whereType<PdfTextElement>()
          .map((PdfTextElement e) => e.text)
          .join('\n');
      expect(allText, contains('Workshop report'));
      expect(allText, contains('Quotations by status'));
      expect(allText, contains('issued'));
      expect(allText, contains('Mixed currencies are never summed.'));
    });

    test('invoice layout renders amount, status disclaimer and number', () {
      final List<PdfTextPage> pages = layoutInvoicePdf(
        number: 'INV-0001',
        kindLabel: 'Invoice',
        status: 'recorded',
        issuedDateText: '2026-03-01',
        dueDateText: '2026-03-31',
        workshopName: 'Workshop Co',
        workshopLines: <String>['1 Foundry Road'],
        customerTitle: 'Acme Fab',
        customerLines: <String>['Acme Fab Ltd'],
        projectLine: 'Booth frame',
        amountText: '1,234.56',
        currency: 'USD',
        reference: 'PO-9',
        notes: 'Delivered',
        quoteNumber: 'Q-0001',
      );
      final String allText = pages
          .expand((PdfTextPage p) => p.elements)
          .whereType<PdfTextElement>()
          .map((PdfTextElement e) => e.text)
          .join('\n');
      expect(allText, contains('INV-0001'));
      expect(allText, contains('1,234.56 USD'));
      expect(allText, contains('Record only'));
      expect(allText, contains('From quotation Q-0001'));
    });
  });
}
