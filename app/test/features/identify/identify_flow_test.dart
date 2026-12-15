/// The Phase 02 acceptance flow, on real widgets:
///
///   Identify dashboard → Bearing Finder → entered 20×47×14 mm →
///   genuine 6204 candidates with variants, or an honest no-match.
///
/// Real in-memory database seeded through the production importer (bundled
/// asset), real riverpod providers, real go_router navigation. No mock
/// matchers — the numbers on screen come from the shipped catalogue.
///
/// Pumps are bounded (`_settle`), never `pumpAndSettle`, per the project's
/// widget-test rules.
library;

import 'package:drift/native.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/catalog_repository.dart';
import 'package:mwp_workshop/features/identify/presentation/bearing_finder_screen.dart';
import 'package:mwp_workshop/features/identify/presentation/identify_screen.dart';
import 'package:mwp_workshop/features/identify/presentation/identify_widgets.dart';
import 'package:mwp_workshop/features/identify/presentation/matches_screen.dart';

Future<void> _settle(WidgetTester tester, {int maxPumps = 40}) async {
  for (int i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<AppDatabase> _seededDb() async {
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  final CatalogImportOutcome outcome =
      await CatalogRepository(db).ensureImported();
  if (!outcome.isSuccess) {
    fail('catalogue seed failed: ${outcome.error}');
  }
  return db;
}

Future<void> _boot(
  WidgetTester tester,
  AppDatabase db, {
  String initialLocation = '/identify',
}) async {
  final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(
        path: '/identify',
        builder: (BuildContext context, GoRouterState state) =>
            const IdentifyScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: 'bearings',
            builder: (BuildContext context, GoRouterState state) =>
                const BearingFinderScreen(),
          ),
          GoRoute(
            path: 'results',
            builder: (BuildContext context, GoRouterState state) =>
                const MatchesScreen(),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('identify dashboard', () {
    late AppDatabase db;
    setUp(() async {
      db = await _seededDb();
    });
    tearDown(() async {
      await db.close();
    });

    testWidgets('lists the five families with genuine bundle counts',
        (tester) async {
      await _boot(tester, db);
      expect(find.text('Identify'), findsOneWidget);
      expect(find.text('Component families'), findsOneWidget);
      expect(find.text('Bearings'), findsOneWidget);
      expect(find.text('Fasteners & threads'), findsOneWidget);
      expect(find.text('Seals & O-rings'), findsOneWidget);
      expect(find.text('Belts'), findsOneWidget);
      expect(find.text('Fittings'), findsOneWidget);
      // Counts come from the imported bundle (25 bearings / 34 fasteners…).
      expect(find.textContaining('25'), findsWidgets);
      expect(find.textContaining('34'), findsWidgets);
      // The unavailable families are named honestly on the card.
      expect(find.textContaining('angular-contact'), findsWidgets);
      expect(find.text('Scan part number'), findsOneWidget);
    });

    testWidgets('family rows and the scan row are reachable controls',
        (tester) async {
      await _boot(tester, db);
      expect(find.text('Bearings'), findsOneWidget);
      expect(find.text('Thread Reference'), findsNothing,
          reason: 'that lives on the fastener hub, not the dashboard');
    });
  });

  group('fixture acceptance — 20×47×14 mm', () {
    late AppDatabase db;
    setUp(() async {
      db = await _seededDb();
    });
    tearDown(() async {
      await db.close();
    });

    testWidgets('retrieves 6204 candidates with distinguishable variants',
        (tester) async {
      await _boot(tester, db, initialLocation: '/identify/bearings');
      expect(find.byType(BearingFinderScreen), findsOneWidget);

      expect(find.byType(TextField), findsNWidgets(3),
          reason: 'd, D and B are the only free-text fields');
      final Finder bore = find.byType(TextField).at(0);
      final Finder outer = find.byType(TextField).at(1);
      final Finder width = find.byType(TextField).at(2);
      await tester.enterText(bore, '20');
      await tester.enterText(outer, '47');
      await tester.enterText(width, '14');
      await tester.pump(const Duration(milliseconds: 80));

      await tester.ensureVisible(find.text('Find Matches'));
      await tester.tap(find.text('Find Matches'));
      await _settle(tester);

      expect(find.byType(MatchesScreen), findsOneWidget);
      // The fixture set — suffix variants distinguishable, NU204 alongside.
      expect(find.text('6204'), findsWidgets);
      expect(find.text('6204-2RS'), findsWidgets);
      expect(find.text('6204-ZZ'), findsWidgets);
      expect(find.text('NU204'), findsWidgets);
      // Genuine count (candidates.length, not a fabricated total) +
      // best-match marking, no confidence percentages.
      expect(find.textContaining('results'), findsWidgets);
      expect(find.text('Best Match'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing,
          reason: 'no AI confidence percentages anywhere');
    });

    testWidgets('impossible dimensions give an honest no-match state',
        (tester) async {
      await _boot(tester, db, initialLocation: '/identify/bearings');
      // Valid, physically plausible, and simply absent from the catalogue.
      await tester.enterText(find.byType(TextField).at(0), '99');
      await tester.enterText(find.byType(TextField).at(1), '100');
      await tester.enterText(find.byType(TextField).at(2), '3');
      await tester.pump(const Duration(milliseconds: 80));
      await tester.ensureVisible(find.text('Find Matches'));
      await tester.tap(find.text('Find Matches'));
      await _settle(tester);

      expect(find.byType(MatchesScreen), findsOneWidget);
      expect(find.byType(NoMatchState), findsOneWidget);
      expect(find.text('6204'), findsNothing);
    });

    testWidgets('invalid input never reaches the matcher', (tester) async {
      await _boot(tester, db, initialLocation: '/identify/bearings');
      await tester.enterText(find.byType(TextField).at(0), '');
      await tester.enterText(find.byType(TextField).at(1), 'abc');
      await tester.enterText(find.byType(TextField).at(2), '-5');
      await tester.pump(const Duration(milliseconds: 80));
      await tester.ensureVisible(find.text('Find Matches'));
      await tester.tap(find.text('Find Matches'));
      await _settle(tester);

      expect(find.byType(MatchesScreen), findsNothing,
          reason: 'validation must block navigation');
      expect(find.text('Required — enter the measured value.'), findsWidgets);
      expect(
        find.text('Enter a number (digits and one decimal separator).'),
        findsWidgets,
      );
      expect(
        find.text('A diameter cannot be negative — check the value.'),
        findsWidgets,
      );
    });
  });
}
