/// M01-C2 regression source. Owner-side execution required; not run in Arena.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/tools/presentation/formula/formula_library_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/widgets/calc_widgets.dart';

Widget _scaled(Widget child, double scale) => MaterialApp(
  theme: AppTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!),
  home: child,
);

void main() {
  for (final double width in <double>[320, 360, 390, 412]) {
    for (final double scale in <double>[1, 2]) {
      testWidgets('long calculator result at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_scaled(const Scaffold(body: Padding(
          padding: EdgeInsets.all(24),
          child: CalcResultRow(label: 'Long calculated engineering result label',
            value: '123456789012345.6789', unit: 'mm', primary: true),
        )), scale));
        expect(find.text('123456789012345.6789 mm'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('formula editor fields at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(overrides: <Override>[
          customFormulasProvider.overrideWith((Ref ref) =>
            Stream<List<CustomFormulaRow>>.value(<CustomFormulaRow>[])),
        ], child: _scaled(const FormulaLibraryScreen(), scale)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('formula-create')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('formula-expression')),
          'width * height * density + width * height * density');
        await tester.ensureVisible(find.byKey(const Key('formula-var-label-0')));
        await tester.enterText(find.byKey(const Key('formula-var-label-0')),
          'Long variable label for a workshop calculation');
        expect(find.byKey(const Key('formula-output-unit')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('fabrication stock controls at $width / $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final router = createAppRouter(
          initialLocation: AppRoutes.fabricationFamilyPath('cylinder'));
        addTearDown(router.dispose);
        await tester.pumpWidget(ProviderScope(child: MaterialApp.router(
          theme: AppTheme.light(), routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        )));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('field-thickness')));
        await tester.enterText(find.byKey(const Key('field-thickness')), '12345678.9');
        await tester.ensureVisible(find.byKey(const Key('field-quantity')));
        await tester.enterText(find.byKey(const Key('field-quantity')), '1234567');
        await tester.ensureVisible(find.byKey(const Key('material-select')));
        expect(find.byKey(const Key('generate')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
