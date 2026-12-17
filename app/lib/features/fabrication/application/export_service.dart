/// Export delivery: writes genuine DXF / PDF bytes through the platform
/// save-file picker (the same channel the Phase 03 backup export uses).
///
/// Guards live at the editor layer (dirty/stale/invalid blocks export);
/// this service only serialises the design it is handed and reports what
/// the picker did.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../domain/export/dxf_writer.dart';
import '../domain/export/pdf_writer.dart';
import '../domain/pattern/pattern_dto.dart';

class ExportResult {
  const ExportResult({required this.ok, required this.message});
  final bool ok;
  final String message;
}

String exportBaseName(PatternDesign design) {
  final String fam = design.familyId;
  final String stamp = design.generatedAt.toIso8601String().replaceAll(':', '-');
  return 'mwp-$fam-${design.designId.substring(0, 8)}-$stamp';
}

Future<ExportResult> exportDxf(PatternDesign design) async {
  final String text;
  try {
    text = writeDxf(design);
  } on Object catch (e) {
    return ExportResult(ok: false, message: 'Could not build the DXF: $e');
  }
  final Uint8List bytes = Uint8List.fromList(utf8.encode(text));
  final Uri? saved;
  try {
    saved = await FilePicker.saveFile(
      dialogTitle: 'Save DXF (millimetres)',
      fileName: '${exportBaseName(design)}.dxf',
      bytes: bytes,
      mimeType: 'application/dxf',
    );
  } on Object catch (e) {
    return ExportResult(ok: false, message: 'Could not write the file: $e');
  }
  if (saved == null) {
    return const ExportResult(ok: false, message: 'Save cancelled.');
  }
  return ExportResult(
    ok: true,
    message: 'DXF saved — coordinates in millimetres (header '
        r'$INSUNITS = 4), layers CUT / SEAM / CONSTRUCTION / DIMENSIONS.',
  );
}

Future<ExportResult> exportPdf(PatternDesign design) async {
  final PdfExportResult pdf;
  try {
    pdf = writePdf(design);
  } on ArgumentError catch (e) {
    return ExportResult(ok: false, message: e.message.toString());
  } on Object catch (e) {
    return ExportResult(ok: false, message: 'Could not build the PDF: $e');
  }
  final Uri? saved;
  try {
    saved = await FilePicker.saveFile(
      dialogTitle: 'Save PDF (vector, with print ruler)',
      fileName: '${exportBaseName(design)}.pdf',
      bytes: Uint8List.fromList(pdf.bytes),
      mimeType: 'application/pdf',
    );
  } on Object catch (e) {
    return ExportResult(ok: false, message: 'Could not write the file: $e');
  }
  if (saved == null) {
    return const ExportResult(ok: false, message: 'Save cancelled.');
  }
  return ExportResult(
    ok: true,
    message: 'PDF saved — ${pdf.pageCount} page(s), each with a 100 mm '
        'calibration ruler at the printed scale. Measure the ruler before '
        'cutting.',
  );
}
