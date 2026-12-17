/// BOM PDF for the massembly-export screen (Phase 09 §8).
///
/// Text-layout bill of materials built with the app's own text PDF
/// writer — grouped quantities, dimensions in millimetres, material
/// and verified-catalogue references exactly as stored. Educational
/// disclosure on the sheet; no manufacturing or certification claims.
library;

import 'dart:typed_data';

import '../../workshop/export/text_pdf.dart';
import '../domain/bom.dart';
import '../domain/assembly_dto.dart';

Uint8List buildAssemblyBomPdf(MechanicalAssembly assembly) {
  const double left = 56;
  const double top = 64;
  const double contentW = kA4WidthPt - 112;
  const double bottomLimit = kA4HeightPt - 56;

  final List<PdfTextPage> pages = <PdfTextPage>[PdfTextPage()];
  PdfTextPage getPage() => pages.last;
  double y = top;

  void line(String text,
      {double size = 10, bool bold = false, double gap = 14}) {
    for (final String l in wrapText(text, contentW, size, bold: bold)) {
      if (y > bottomLimit) {
        pages.add(PdfTextPage());
        y = top;
      }
      getPage().text(PdfTextElement(
        x: left,
        y: y,
        text: l,
        size: size,
        bold: bold,
      ));
      y += gap;
    }
  }

  final List<BomRow> rows = buildBom(assembly);

  line('BILL OF MATERIALS — ${assembly.name}', size: 15, bold: true, gap: 20);
  line(
      'Grouped quantities of the saved configuration. Educational BOM: '
      'no part numbers, manufacturer specifications, tolerances or '
      'certification are implied.',
      size: 9,
      gap: 13);
  y += 4;
  getPage().rule(PdfRuleElement(
      x1: left, y1: y, x2: left + contentW, y2: y, gray: 0.7));
  y += 16;

  if (rows.isEmpty) {
    line('No components — nothing to list.', size: 10);
  } else {
    for (final BomRow r in rows) {
      line('QTY ${r.quantity}  ×  ${r.description}',
          size: 11, bold: true, gap: 15);
      line('    ${r.kind.label} · ${r.dimensionsText}',
          size: 9.5, gap: 12);
      if (r.materialRef != null) {
        line('    Material ref: ${r.materialRef} (${r.provenance})',
            size: 9.5, gap: 12);
      }
      if (r.catalogRef != null) {
        line('    Catalogue ref: ${r.catalogRef}', size: 9.5, gap: 12);
      }
      y += 4;
    }
  }

  final PdfTextDocument doc =
      PdfTextDocument(pages: pages, title: 'BOM — ${assembly.name}');
  return buildTextPdf(doc);
}
