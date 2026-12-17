/// Local customer records: create/update, search, archive/unarchive, and
/// the deletion integrity rule — a referenced customer can only be
/// archived, never hard-deleted, so no issued document or project ever
/// loses its link. Not executed in the authoring workspace (analyze/test
/// are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/data/repositories/customer_repository.dart';
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/data/repositories/quotation_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';

void main() {
  late AppDatabase db;
  late DriftCustomerRepository customers;
  late DriftProjectRepository projects;
  late DriftQuotationRepository quotations;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    customers = DriftCustomerRepository(db);
    projects = DriftProjectRepository(db);
    quotations = DriftQuotationRepository(db, DriftSettingsRepository(db));
  });

  tearDown(() => db.close());

  group('CRUD', () {
    test('create stores the row and trims nothing it should not', () async {
      final CustomerRow c = await customers.create(
        name: '  Acme Fabrication  ',
        businessName: 'Acme Fab',
        phone: '+1 555 0100',
        email: 'orders@acme.example',
        address: '12 Foundry Road',
        notes: 'Net 30',
      );
      expect(c.name, 'Acme Fabrication', reason: 'name is trimmed');
      expect(c.businessName, 'Acme Fab');
      expect(c.archivedAt, isNull);

      final CustomerRow? loaded =
          await customers.watchById(c.id).first;
      expect(loaded, isNotNull);
      expect(loaded!.email, 'orders@acme.example');
    });

    test('name is required — empty is rejected, not stored', () async {
      expect(
        () => customers.create(name: '   '),
        throwsA(isA<Exception>()),
      );
      expect(await customers.watchList().first, isEmpty);
    });

    test('update changes fields in place', () async {
      final CustomerRow c = await customers.create(name: 'Old Name');
      await customers.update(
        c.id,
        name: 'New Name',
        phone: '+1 555 0199',
        notes: 'updated',
      );
      final CustomerRow loaded = (await customers.watchList().first).single;
      expect(loaded.id, c.id, reason: 'same row, not a second customer');
      expect(loaded.name, 'New Name');
      expect(loaded.phone, '+1 555 0199');
      expect(loaded.notes, 'updated');
    });
  });

  group('search and archive', () {
    test('search matches name, business, phone and email', () async {
      await customers.create(
        name: 'Beta Works',
        businessName: 'Beta Industrial',
        phone: '+44 20 7946 0000',
        email: 'hello@beta.example',
      );
      await customers.create(name: 'Gamma Shop');

      expect((await customers.watchList(search: 'beta').first), hasLength(1));
      expect(
          (await customers.watchList(search: '7946').first), hasLength(1));
      expect(
          (await customers.watchList(search: 'hello@beta').first),
          hasLength(1));
      expect((await customers.watchList(search: 'nope').first), isEmpty);
    });

    test('LIKE wildcards in the query are escaped, not interpreted', () async {
      await customers.create(name: '100% Legit');
      await customers.create(name: 'Discount');

      // A bare '%' must not match everything.
      expect((await customers.watchList(search: '%').first), hasLength(1));
      expect(
        (await customers.watchList(search: '%').first).single.name,
        '100% Legit',
      );
    });

    test('archive hides the row; unarchive brings it back', () async {
      final CustomerRow c = await customers.create(name: 'Seasonal Ltd');
      await customers.archive(c.id);

      expect(await customers.watchList().first, isEmpty);
      expect(
        (await customers.watchList(includeArchived: true).first).single.id,
        c.id,
      );

      await customers.unarchive(c.id);
      expect((await customers.watchList().first).single.id, c.id);
      expect(
        (await customers.watchList(includeArchived: true).first)
            .single
            .archivedAt,
        isNull,
      );
    });
  });

  group('deletion integrity', () {
    test('an unreferenced customer can be hard-deleted', () async {
      final CustomerRow c = await customers.create(name: 'One-off');
      await customers.delete(c.id);
      expect(await customers.watchList(includeArchived: true).first, isEmpty);
    });

    test('a customer referenced by a project refuses deletion', () async {
      final CustomerRow c = await customers.create(name: 'Linked');
      final Project p = await projects.create('Job for linked customer');
      await projects.updateMetadata(
        p.id,
        name: p.name,
        customerId: c.id,
        status: 'active',
        priority: 'normal',
      );

      final CustomerUsage usage = await customers.usage(c.id);
      expect(usage.projectCount, 1);
      expect(usage.isReferenced, isTrue);

      await expectLater(
        customers.delete(c.id),
        throwsA(isA<CustomerInUseException>()),
      );
      // The row survives — archive is the honest alternative.
      expect(
        (await customers.watchList(includeArchived: true).first).single.id,
        c.id,
      );
    });

    test('a customer referenced by a quotation refuses deletion too',
        () async {
      final CustomerRow c = await customers.create(name: 'Quoted');
      final QuotationRow q =
          await quotations.createDraft(customerId: c.id, currency: 'USD');

      final CustomerUsage usage = await customers.usage(c.id);
      expect(usage.quotationCount, 1);

      await expectLater(
        customers.delete(c.id),
        throwsA(isA<CustomerInUseException>()),
      );
      // The quotation keeps its customer id — no dangling reference.
      final QuotationRow loaded = (await quotations.watchList().first)
          .singleWhere((QuotationRow r) => r.id == q.id);
      expect(loaded.customerId, c.id);
    });

    test('usage counts zero for a fresh customer', () async {
      final CustomerRow c = await customers.create(name: 'Fresh');
      final CustomerUsage usage = await customers.usage(c.id);
      expect(usage.projectCount, 0);
      expect(usage.quotationCount, 0);
      expect(usage.invoiceCount, 0);
      expect(usage.isReferenced, isFalse);
    });
  });
}
