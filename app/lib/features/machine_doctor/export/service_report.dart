/// Service report PDF for a saved service record (m64/m63 history), built
/// on the Phase 06 text-PDF engine with its own layout.
///
/// Preview and export render from the SAME line list (m54 rule): the
/// preview dialog shows [serviceReportLines] verbatim, the export wraps
/// those lines into A4 pages. Every field is what the user typed — the
/// report never adds readings, signatures or verdicts it does not have.
library;

import 'dart:typed_data';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/workshop/export/text_pdf.dart';

/// The lines the preview shows and the export lays out, in order.
List<String> serviceReportLines({
  required MachineRow machine,
  required ServiceRecordRow record,
  List<ServicePartRow> parts = const <ServicePartRow>[],
  Map<String, String> partNames = const <String, String>{},
}) {
  String date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final List<String> lines = <String>[
    'SERVICE REPORT',
    '',
    'Machine: ${machine.name} (${machine.assetId})',
    if (machine.model.isNotEmpty) 'Model: ${machine.model}',
    if (machine.serialNumber.isNotEmpty)
      'Serial: ${machine.serialNumber}',
    if (machine.location.isNotEmpty) 'Location: ${machine.location}',
    '',
    'Date: ${date(record.serviceDate)}',
    'Type: ${record.serviceType}',
    if (record.technician.isNotEmpty) 'Technician: ${record.technician}',
    if (record.reportedIssue.isNotEmpty)
      'Reported issue: ${record.reportedIssue}',
    if (record.workPerformed.isNotEmpty)
      'Work performed: ${record.workPerformed}',
    if (record.observations.isNotEmpty)
      'Observations: ${record.observations}',
    if (record.findings.isNotEmpty) 'Findings: ${record.findings}',
    if (record.unresolved.isNotEmpty)
      'Unresolved carried forward: ${record.unresolved}',
    if (record.nextServiceDate != null)
      'Next service: ${date(record.nextServiceDate!)}',
    '',
  ];
  if (parts.isNotEmpty) {
    lines.add('Parts replaced:');
    for (final ServicePartRow p in parts) {
      final String name = partNames[p.stockItemId] ?? p.stockItemId;
      lines.add('- $name x ${p.quantity}'
          '${p.note.isNotEmpty ? ' (${p.note})' : ''}');
    }
    lines.add('');
  }
  if (record.labourMinor != 0 ||
      record.partsMinor != 0 ||
      record.otherMinor != 0) {
    lines.add('Expenses (${record.currency.isEmpty ? 'as recorded' : record.currency}):');
    if (record.labourMinor != 0) lines.add('- Labour: ${record.labourMinor} minor');
    if (record.partsMinor != 0) lines.add('- Parts: ${record.partsMinor} minor');
    if (record.otherMinor != 0) lines.add('- Other: ${record.otherMinor} minor');
    lines.add('');
  }
  lines.addAll(<String>[
    'Recorded in the workshop app from the work as typed by the person who '
        'did it. No automated diagnosis, readings or signatures are part of '
        'this report.',
    'Machine record created ${date(machine.createdAt)}.',
  ]);
  return lines;
}

/// A4 pages of those lines (preview == export content).
PdfTextDocument buildServiceReportDocument({
  required MachineRow machine,
  required ServiceRecordRow record,
  List<ServicePartRow> parts = const <ServicePartRow>[],
  Map<String, String> partNames = const <String, String>{},
}) {
  final List<String> lines = serviceReportLines(
    machine: machine,
    record: record,
    parts: parts,
    partNames: partNames,
  );
  const double left = 56;
  const double top = 64;
  const double contentW = kA4WidthPt - 112;
  const double lineH = 14;
  const double bottom = kA4HeightPt - 56;

  final List<PdfTextPage> pages = <PdfTextPage>[];
  PdfTextPage page = PdfTextPage();
  double y = top;
  for (final String raw in lines) {
    final bool heading = raw == 'SERVICE REPORT' ||
        (raw.endsWith(':') && raw.length < 40 && !raw.startsWith('-'));
    final List<String> wrapped =
        wrapText(raw.isEmpty ? ' ' : raw, contentW, heading ? 13 : 10);
    for (final String line in wrapped) {
      if (y > bottom) {
        pages.add(page);
        page = PdfTextPage();
        y = top;
      }
      page.text(
        PdfTextElement(
          x: left,
          y: y,
          text: line,
          size: heading ? 13 : 10,
          bold: heading,
        ),
      );
      y += heading ? lineH + 3 : lineH;
    }
  }
  pages.add(page);
  return PdfTextDocument(
    pages: pages,
    title: 'Service report — ${machine.assetId}',
  );
}

/// Export bytes for [doc] (the Phase 06 engine's writer).
Uint8List serviceReportPdfBytes(PdfTextDocument doc) => buildTextPdf(doc);
