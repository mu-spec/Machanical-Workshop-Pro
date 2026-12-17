/// Backup format v7 (Phase 07): the current build's sections round-trip,
/// a v6 file parses with every Phase 07 section null (keep-current on
/// restore), a v5 file keeps the Phase 06 keep-current semantics, and
/// dangling Phase 06 links are typed rejections. Not executed in the
/// authoring workspace (analyze/test are owner-run).
library;

import 'dart:convert';
import 'dart:typed_data';

// ignore: library_prefixes
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(BackupFormat.encode(doc)));

/// Re-signs a mutated document so the rejection under test is the one the
/// test means to reach — a real editor would not fix the hash, but a
/// hand-mutated fixture has to.
Map<String, Object?> _sign(Map<String, Object?> doc) {
  final Map<String, Object?> unsigned = Map<String, Object?>.from(doc)
    ..remove('checksum');
  final String checksum =
      crypto.sha256.convert(utf8.encode(BackupFormat.canonicalJson(unsigned))).toString();
  return <String, Object?>{...unsigned, 'checksum': checksum};
}

BackupSettings _settings({bool withWorkshop = true}) => BackupSettings(
      unitSystem: 'metric',
      onboardingCompleted: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
      workshopPresent: withWorkshop,
      workshopName: withWorkshop ? 'Foundry Works' : null,
      defaultCurrency: withWorkshop ? 'USD' : null,
      quoteValidityDays: withWorkshop ? 30 : null,
      docQuotePrefix: withWorkshop ? 'Q' : null,
      docQuoteSeq: withWorkshop ? 7 : null,
    );

BackupCustomer _customer(String id) => BackupCustomer(
      id: id,
      name: 'Customer $id',
      businessName: null,
      phone: null,
      email: null,
      address: null,
      notes: '',
      createdAt: DateTime.utc(2026, 2, 1),
      updatedAt: DateTime.utc(2026, 2, 1),
      archivedAt: null,
    );

BackupQuotation _quote(
  String id, {
  String? customerId,
  String? projectId,
  String? number,
  String status = 'draft',
}) =>
    BackupQuotation(
      id: id,
      projectId: projectId,
      customerId: customerId,
      groupId: 'g-$id',
      supersedesId: null,
      number: number,
      revision: 1,
      status: status,
      title: 'Quote $id',
      currency: 'USD',
      taxRatePpm: 0,
      discountRatePpm: 0,
      overheadMinor: 0,
      markupPpm: 0,
      validityDays: 30,
      terms: '',
      subtotalMinor: 1000,
      discountMinor: 0,
      taxMinor: 0,
      totalMinor: 1000,
      costMinor: 0,
      sourceOutdated: false,
      issuedAt: status == 'draft' ? null : DateTime.utc(2026, 3, 1),
      customerSnapshotJson: null,
      workshopSnapshotJson: null,
      projectSnapshotJson: null,
      createdAt: DateTime.utc(2026, 3, 1),
      updatedAt: DateTime.utc(2026, 3, 1),
    );

BackupQuoteLine _line(String id, String quoteId) => BackupQuoteLine(
      id: id,
      quoteId: quoteId,
      kind: 'material',
      description: 'Plate',
      quantityMicros: 1000000,
      unit: 'pc',
      unitPriceMinor: 1000,
      unitCostMinor: null,
      discountRatePpm: 0,
      currency: 'USD',
      sourceKind: null,
      sourceRefId: null,
      sourceRevision: null,
      sortOrder: 0,
      createdAt: DateTime.utc(2026, 3, 1),
      updatedAt: DateTime.utc(2026, 3, 1),
    );

BackupProject _project(String id) => BackupProject(
      id: id,
      name: 'Project $id',
      createdAt: DateTime.utc(2026, 1, 5),
      updatedAt: DateTime.utc(2026, 1, 6),
      deletedAt: null,
    );

void main() {
  group('v6 round trip', () {
    test('every Phase 06 section survives build → encode → parse', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1, 12),
        customers: <BackupCustomer>[_customer('c1')],
        quotations: <BackupQuotation>[
          _quote('q1', customerId: 'c1', projectId: 'p1'),
        ],
        quoteLines: <BackupQuoteLine>[_line('l1', 'q1')],
        invoices: <BackupInvoice>[
          BackupInvoice(
            id: 'v1',
            kind: 'invoice',
            number: 'INV-0001',
            quoteId: 'q1',
            projectId: 'p1',
            customerId: 'c1',
            status: 'recorded',
            amountMinor: 1000,
            currency: 'USD',
            issuedDate: DateTime.utc(2026, 3, 2),
            dueDate: null,
            paidDate: null,
            reference: '',
            notes: '',
            sourceQuoteSnapshotJson: null,
            customerSnapshotJson: null,
            workshopSnapshotJson: null,
            createdAt: DateTime.utc(2026, 3, 2),
            updatedAt: DateTime.utc(2026, 3, 2),
          ),
        ],
        serviceLinks: <BackupServiceLink>[
          BackupServiceLink(
            id: 's1',
            projectId: 'p1',
            kind: 'machine',
            label: 'Press 2',
            refId: null,
            createdAt: DateTime.utc(2026, 3, 3),
          ),
        ],
      );

      final ParsedBackup parsed = BackupFormat.parse(_bytes(doc));
      expect(parsed.customers, hasLength(1));
      expect(parsed.customers!.single.name, 'Customer c1');
      expect(parsed.quotations, hasLength(1));
      expect(parsed.quotations!.single.id, 'q1');
      expect(parsed.quotations!.single.customerId, 'c1');
      expect(parsed.quoteLines, hasLength(1));
      expect(parsed.quoteLines!.single.quantityMicros, 1000000);
      expect(parsed.invoices, hasLength(1));
      expect(parsed.invoices!.single.number, 'INV-0001');
      expect(parsed.serviceLinks, hasLength(1));
      expect(parsed.serviceLinks!.single.label, 'Press 2');

      // The workshop profile travels in settings…
      expect(parsed.settings, isNotNull);
      expect(parsed.settings!.workshopPresent, isTrue);
      expect(parsed.settings!.workshopName, 'Foundry Works');
      expect(parsed.settings!.defaultCurrency, 'USD');
      expect(parsed.settings!.docQuoteSeq, 7);
    });
  });

  group('legacy v5 files (keep-current profile)', () {
    test('a v5 file parses and reports workshopPresent = false', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1, 12),
      );
      // Simulate a Phase 05 file: format 5 and no workshop keys in the
      // settings JSON (v5's toJson never wrote them).
      doc['formatVersion'] = 5;
      doc['schemaVersion'] = 6; // v5 files record schema 6
      // A genuine v5 file carries no Phase 06 or Phase 07 sections or
      // manifest counts — strip them the way every legacy fixture does.
      final Map<String, Object?> contents5 =
          doc['contents']! as Map<String, Object?>;
      for (final String key in <String>[
        'customers', 'quotations', 'quoteLines', 'invoices',
        'projectServiceLinks', 'machines', 'investigations', 'inspections',
        'serviceRecords', 'maintenanceSchedules', 'modelDocuments',
        'drawingDocuments', 'drawingAnnotations', 'nestingJobs',
        'nestingPlans', 'mechanicalAssemblies',
      ]) {
        contents5.remove(key);
      }
      final Map<String, Object?> manifest5 =
          doc['manifest']! as Map<String, Object?>;
      for (final String key in <String>[
        'customerCount', 'quotationCount', 'quoteLineCount', 'invoiceCount',
        'serviceLinkCount', 'machineCount', 'investigationCount',
        'inspectionCount', 'serviceRecordCount', 'scheduleCount',
        'modelDocumentCount', 'drawingDocumentCount',
        'drawingAnnotationCount', 'nestingJobCount', 'nestingPlanCount',
        'mechanicalAssemblyCount',
      ]) {
        manifest5.remove(key);
      }
      final Map<String, Object?> settings =
          contents5['settings']! as Map<String, Object?>;
      const List<String> workshopKeys = <String>[
        'workshopName', 'workshopLogoPath', 'workshopAddress',
        'workshopPhone', 'workshopEmail', 'workshopTaxId',
        'defaultCurrency', 'quotationTerms', 'quoteValidityDays',
        'paymentInstructions', 'docQuotePrefix', 'docInvoicePrefix',
        'docReceiptPrefix', 'docQuoteSeq', 'docInvoiceSeq',
        'docReceiptSeq',
      ];
      for (final String k in workshopKeys) {
        settings.remove(k);
      }

      final ParsedBackup parsed = BackupFormat.parse(_bytes(_sign(doc)));
      expect(parsed.settings, isNotNull);
      expect(parsed.settings!.workshopPresent, isFalse,
          reason: 'a v5 restore must keep the current profile, not '
              'overwrite it with defaults');
      expect(parsed.settings!.workshopName, isNull);
      expect(parsed.settings!.docQuoteSeq, isNull);
      // Core v5 fields still parse.
      expect(parsed.settings!.unitSystem, 'metric');
      expect(parsed.projects, hasLength(1));
    });
  });

  group('dangling links and duplicate ids are typed rejections', () {
    test('a quotation pointing at an unknown customer is rejected', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1),
        customers: <BackupCustomer>[_customer('c1')],
        quotations: <BackupQuotation>[
          _quote('q1', customerId: 'missing-customer'),
        ],
        quoteLines: <BackupQuoteLine>[],
        invoices: <BackupInvoice>[],
        serviceLinks: <BackupServiceLink>[],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        throwsA(isA<BackupFormatException>().having(
          (BackupFormatException e) => e.reason,
          'reason',
          BackupRejection.invalidQuoteRecord,
        )),
      );
    });

    test('a quote line pointing at an unknown quotation is rejected', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1),
        customers: <BackupCustomer>[],
        quotations: <BackupQuotation>[],
        quoteLines: <BackupQuoteLine>[_line('l1', 'missing-quote')],
        invoices: <BackupInvoice>[],
        serviceLinks: <BackupServiceLink>[],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        throwsA(isA<BackupFormatException>().having(
          (BackupFormatException e) => e.reason,
          'reason',
          BackupRejection.invalidQuoteRecord,
        )),
      );
    });

    test('a duplicated quotation id is rejected', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1),
        customers: <BackupCustomer>[_customer('c1')],
        quotations: <BackupQuotation>[
          _quote('q1', customerId: 'c1'),
          _quote('q1', customerId: 'c1'),
        ],
        quoteLines: <BackupQuoteLine>[],
        invoices: <BackupInvoice>[],
        serviceLinks: <BackupServiceLink>[],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        throwsA(isA<BackupFormatException>().having(
          (BackupFormatException e) => e.reason,
          'reason',
          BackupRejection.duplicateQuoteId,
        )),
      );
    });

    test('an issued quotation without a number is rejected', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1),
        customers: <BackupCustomer>[_customer('c1')],
        quotations: <BackupQuotation>[
          _quote('q1', customerId: 'c1', status: 'issued', number: null),
        ],
        quoteLines: <BackupQuoteLine>[],
        invoices: <BackupInvoice>[],
        serviceLinks: <BackupServiceLink>[],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        throwsA(isA<BackupFormatException>().having(
          (BackupFormatException e) => e.reason,
          'reason',
          BackupRejection.invalidQuoteRecord,
        )),
      );
    });

    test('the Phase 06 sections are required in a v6 file', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_project('p1')],
        settings: _settings(),
        createdAt: DateTime.utc(2026, 6, 1),
      )..remove('quotations');
      // The build always writes them; dropping one simulates a hand-
      // edited or truncated file, which must not restore silently.
      final Map<String, Object?> contents =
          doc['contents']! as Map<String, Object?>;
      contents.remove('quotations');
      expect(
        () => BackupFormat.parse(_bytes(_sign(doc))),
        throwsA(isA<BackupFormatException>().having(
          (BackupFormatException e) => e.reason,
          'reason',
          BackupRejection.invalidStructure,
        )),
      );
    });
  });
}
