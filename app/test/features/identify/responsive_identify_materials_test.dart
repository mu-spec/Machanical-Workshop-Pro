/// M01-C3 responsive regression source, for owner-side execution only.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/catalog_repository.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_record.dart';
import 'package:mwp_workshop/features/identify/presentation/compare_screen.dart';
import 'package:mwp_workshop/features/identify/presentation/identify_widgets.dart';
import 'package:mwp_workshop/features/tools/domain/materials/material_library.dart';
import 'package:mwp_workshop/features/tools/presentation/materials/material_compare_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/materials/materials_library_screen.dart';

Widget _app(Widget home, double scale) => MaterialApp(
  theme: AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

Future<void> _pumps(WidgetTester tester) async {
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  for (final double width in <double>[320, 360, 390, 412]) {
    for (final double scale in <double>[1, 2]) {
      testWidgets('measurement and candidate at $width dp / ${scale}x', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        var selected = false;
        const description = 'A long technical component description with a compatible '
            'closure, dimensions, source and important qualification.';
        await tester.pumpWidget(_app(Scaffold(body: SingleChildScrollView(
          child: Padding(padding: const EdgeInsets.all(16), child: Column(children: <Widget>[
            MeasurementRow(symbol: 'D', label: 'Long outside diameter measurement',
              controller: controller, unit: 'mm', units: const <String>['mm', 'in'],
              onUnitChanged: (_) {}, errorText: 'Enter a valid measured diameter.'),
            CandidateCard(designation: 'Long bearing component designation 6204 2RS',
              description: description, evidence: '123456789.123 mm',
              reasons: const <String>['Check compatibility before substitution', 'Second source warning', 'Third warning'],
              onTap: () {}, onCompareToggled: () { selected = true; }),
          ])),
        )), scale));
        await tester.enterText(find.byType(TextFormField), '123456789.123');
        expect(controller.text, '123456789.123');
        expect(find.text('Enter a valid measured diameter.'), findsOneWidget);
        expect(tester.widget<Text>(find.text(description)).maxLines, isNull);
        expect(find.text('• Third warning'), findsOneWidget);
        await tester.ensureVisible(find.bySemanticsLabel('Compare Long bearing component designation 6204 2RS'));
        await tester.tap(find.bySemanticsLabel('Compare Long bearing component designation 6204 2RS'));
        expect(selected, isTrue);
        expect(tester.takeException(), isNull);
      });

      testWidgets('bearing measurement form at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final outcome = await CatalogRepository(db).ensureImported();
        expect(outcome.isSuccess, isTrue);
        final router = createAppRouter(initialLocation: AppRoutes.identifyBearings);
        addTearDown(() async { router.dispose(); await db.close(); });
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
        ], child: MaterialApp.router(
          theme: AppTheme.light(), routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        )));
        await _pumps(tester);
        expect(find.byType(MeasurementRow), findsNWidgets(3));
        final input = find.byType(TextFormField).first;
        await tester.ensureVisible(input);
        await tester.enterText(input, '12345.6789');
        expect(tester.widget<TextFormField>(input).controller!.text, '12345.6789');
        await tester.ensureVisible(find.text('Tolerance'));
        expect(find.text('Tolerance'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('bearing comparison associates records at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = CatalogRepository(db);
        final outcome = await repo.ensureImported();
        expect(outcome.isSuccess, isTrue);
        final records = await repo.familyRecords('bearing', limit: 3);
        expect(records.length, greaterThanOrEqualTo(2));
        final container = ProviderContainer(overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
        ]);
        addTearDown(() async { container.dispose(); await db.close(); });
        container.read(identifyControllerProvider.notifier).toggleCompare(records[0].id);
        container.read(identifyControllerProvider.notifier).toggleCompare(records[1].id);
        await tester.pumpWidget(UncontrolledProviderScope(container: container,
          child: _app(const Scaffold(body: CompareScreen()), scale)));
        await _pumps(tester);
        for (final CatalogRecord record in records.take(2)) {
          final card = find.byKey(Key('compare-record-${record.id}'));
          await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
          expect(card, findsOneWidget);
          expect(find.descendant(of: card, matching: find.text(record.designation)), findsOneWidget);
          expect(find.descendant(of: card, matching: find.text(record.sourceId)), findsOneWidget);
          expect(find.descendant(of: card, matching: find.text(record.description)), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('materials catalogue and comparison at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(const MaterialsLibraryScreen(), scale));
        await tester.pump();
        final first = kMaterialLibrary[0];
        final second = kMaterialLibrary[1];
        expect(find.byKey(Key('material-tile-${first.id}')), findsOneWidget);
        expect(find.text('${first.commonName} · ${first.condition}'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(_app(const MaterialCompareScreen(), scale));
        await tester.pump();
        await tester.ensureVisible(find.text(first.designation).first);
        await tester.tap(find.text(first.designation).first);
        await tester.pump();
        await tester.ensureVisible(find.text(second.designation).first);
        await tester.tap(find.text(second.designation).first);
        await tester.pump();
        for (final MaterialRecord record in <MaterialRecord>[first, second]) {
          final card = find.byKey(Key('material-compare-record-${record.id}'));
          expect(card, findsOneWidget);
          expect(find.descendant(of: card, matching: find.text(record.designation)), findsOneWidget);
          expect(find.descendant(of: card, matching: find.text(record.properties.first.display)), findsOneWidget);
          expect(find.descendant(of: card, matching: find.text('Source-reviewed · not signed off')), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
