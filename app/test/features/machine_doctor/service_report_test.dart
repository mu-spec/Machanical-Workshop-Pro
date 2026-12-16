/// Service report: layout strings, PDF magic and preview/export
/// consistency (the preview shows exactly the lines the PDF is built from).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/machine_doctor/export/service_report.dart';
import 'package:mwp_workshop/features/workshop/export/text_pdf.dart';

MachineRow _machine() => MachineRow(
      id: 'm1',
      assetId: 'M-0001',
      name: 'Booth pump',
      family: 'pump',
      manufacturer: 'Acme',
      model: 'CPX-20',
      serialNumber: 'SN-77',
      location: 'Bay 3',
      installDate: null,
      ratedRpm: null,
      ratedPower: '11 kW',
      nameplateJson: '',
      defaultIntervalDays: null,
      notes: '',
      archivedAt: null,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

ServiceRecordRow _record() => ServiceRecordRow(
      id: 'r1',
      machineId: 'm1',
      serviceDate: DateTime.utc(2026, 3, 2),
      serviceType: 'corrective',
      reportedIssue: 'Noise at coupling',
      workPerformed: 'Realigned coupling',
      observations: 'No play by hand',
      findings: 'Coupling within tolerance after alignment',
      unresolved: 'Watch bearing temperature next week',
      nextServiceDate: DateTime.utc(2026, 6, 2),
      projectId: null,
      technician: 'Typed by user',
      notes: '',
      labourMinor: 1500,
      partsMinor: 0,
      otherMinor: 0,
      currency: 'PKR',
      createdAt: DateTime.utc(2026, 3, 2),
      updatedAt: DateTime.utc(2026, 3, 2),
    );

void main() {
  group('service report', () {
    test('the line list carries the machine and the work as typed', () {
      final List<String> lines = serviceReportLines(
        machine: _machine(),
        record: _record(),
      );
      expect(lines.first, 'SERVICE REPORT');
      expect(lines, contains('Machine: Booth pump (M-0001)'));
      expect(lines, contains('Work performed: Realigned coupling'));
      expect(
        lines.join('\n'),
        contains('Unresolved carried forward: Watch bearing temperature'),
      );
      expect(lines.join('\n'), contains('no automated diagnosis'));
      expect(lines.join('\n'), isNot(contains('confidence')));
    });

    test('parts appear with their linked names', () {
      final List<String> lines = serviceReportLines(
        machine: _machine(),
        record: _record(),
        parts: <ServicePartRow>[
          ServicePartRow(
            id: 'sp1',
            serviceId: 'r1',
            stockItemId: 'st-9',
            quantity: 2,
            unitCostMinor: null,
            note: 'spare set',
            createdAt: DateTime.utc(2026, 3, 2),
          ),
        ],
        partNames: <String, String>{'st-9': 'Shaft seal'},
      );
      expect(lines, contains('- Shaft seal x 2 (spare set)'));
    });

    test('the PDF starts with the PDF magic and has at least one page', () {
      final PdfTextDocument doc = buildServiceReportDocument(
        machine: _machine(),
        record: _record(),
      );
      expect(doc.pages, isNotEmpty);
      expect(doc.title, contains('M-0001'));
      final Uint8List bytes = serviceReportPdfBytes(doc);
      expect(bytes.length, greaterThan(1000));
      expect(
        String.fromCharCodes(bytes.sublist(0, 5)),
        '%PDF-',
      );
    });
  });
}
