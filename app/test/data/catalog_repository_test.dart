/// Catalogue repository + Global Search parts: real SQLite, real bundle.
///
/// The production asset is parsed with the same importer the app uses and
/// written through the same repository transaction, so these tests prove the
/// *storage* layer: family indexes, designation-key lookup, bounded LIKE
/// search (designation, description, family words) and the ±tolerance bands
/// the matchers depend on.
///
/// Requires the generated Drift schema (owner runs `build_runner` after
/// pulling this commit) — same precondition as every other database test.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/catalog_repository.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_import.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_record.dart';
import 'package:mwp_workshop/features/search/domain/search_index.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late CatalogRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    // Default asset bundle: the repository loads the production asset itself,
    // through the exact production path (asset → importer → transaction).
    repo = CatalogRepository(db);
    final CatalogParseResult sanity = parseCatalogueBundle(
      File('assets/catalogue/catalogue_v1.json').readAsStringSync(),
    );
    expect(sanity, isA<CatalogParseOk>(),
        reason: 'production bundle must parse before these tests run');
    final CatalogImportOutcome imported = await repo.ensureImported();
    expect(imported.isSuccess, isTrue,
        reason: 'bundled import must succeed: ${imported.error}');
    expect(imported.recordCounts[PartFamily.bearing], 25);
  });

  tearDown(() async {
    await db.close();
  });

  group('ensureImported', () {
    test('is idempotent — a second call does not duplicate or fail', () async {
      final CatalogImportOutcome again = await repo.ensureImported();
      expect(again.isSuccess, isTrue);
      expect(again.imported, isFalse, reason: 'already current, no rewrite');
      final int count = await db.countPartSpecs();
      expect(count, 114, reason: 'no duplicate rows after re-import');
    });
  });

  group('lookup', () {
    test('getPartByKey finds 6204-2RS through its normalised key', () async {
      final CatalogRecord? r = await repo.byDesignationKey('62042RS');
      expect(r, isNotNull);
      expect(r!.designation, '6204-2RS');
      expect(r.variantSuffix, '2RS');
    });

    test('family loading honours the ±tolerance band', () async {
      final List<CatalogRecord> atTight = await repo.candidates(
        family: 'bearing',
        boreM: 0.020,
        outerM: 0.047,
        widthM: 0.014,
        toleranceM: 0.00005,
        limit: 500,
      );
      final Set<String> designations =
          atTight.map((CatalogRecord r) => r.designation).toSet();
      expect(designations,
          containsAll(<String>['6204', '6204-2RS', '6204-ZZ', 'NU204']));

      // A band that excludes 47 mm must not surface the 6204 family.
      final List<CatalogRecord> narrow = await repo.candidates(
        family: 'bearing',
        boreM: 0.020,
        outerM: 0.030,
        widthM: 0.014,
        toleranceM: 0.00001,
        limit: 500,
      );
      final Set<String> narrowSet =
          narrow.map((CatalogRecord r) => r.designation).toSet();
      expect(narrowSet, isNot(contains('6204')));
      expect(narrowSet, isNot(contains('6204-2RS')));
    });

    test('searchParts matches designation, description and family words',
        () async {
      final List<PartSpecRow> byDesignation = await repo.search('6204');
      expect(byDesignation.map((PartSpecRow r) => r.designation),
          contains('6204-2RS'));

      // Family word reaches records through description/family LIKE.
      final List<PartSpecRow> byFamily = await repo.search('bearing');
      expect(byFamily, isNotEmpty);
      expect(
        byFamily.every((PartSpecRow r) => r.family == 'bearing'),
        isTrue,
      );

      final List<PartSpecRow> byPipe = await repo.search('G1/2');
      expect(byPipe.map((PartSpecRow r) => r.designation), contains('G1/2'));

      final List<PartSpecRow> none = await repo.search('zzzz-nothing');
      expect(none, isEmpty);
    });

    test('search is bounded to 30 rows', () async {
      // 'M' matches a large share of designations — the cap must hold.
      final List<PartSpecRow> many = await repo.search('M');
      expect(many.length, lessThanOrEqualTo(30));
      expect(many, isNotEmpty);
    });
  });

  group('Global Search parts entries', () {
    test('partsSearchProvider maps records to detail routes', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      final List<SearchEntry> entries =
          await container.read(partsSearchProvider('6204').future);
      expect(entries, isNotEmpty);
      final SearchEntry first =
          entries.firstWhere((SearchEntry e) => e.title == '6204-2RS');
      expect(first.category, SearchCategory.parts);
      expect(first.routeName, 'identifyPart');
      expect(first.pathParameters['id'], isNotEmpty);
      expect(first.route, AppRoutes.identifyPartPath(
          first.pathParameters['id']!));

      // Empty query is a no-op, never a whole-catalogue dump.
      expect(await container.read(partsSearchProvider('').future), isEmpty);
      // Non-matching query returns nothing — no invented filler.
      expect(
        await container.read(partsSearchProvider('qqqq-nope').future),
        isEmpty,
      );
    });
  });
}
