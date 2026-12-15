/// Phase 03 acceptance on the UI side: two taps from the Tools dashboard to
/// a calculator, and the PRD gear example driven through the real template.
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
///
/// The engine-side gate (fixtures, invalid inputs, unit round-trip) lives
/// in `calculator_registry_test.dart`; this file proves the screen wiring
/// uses that same engine: whatever `runCalculation` returns is what the
/// result card renders.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/tools/domain/calculators/registry.dart';
import 'package:mwp_workshop/features/tools/presentation/calculators/calculator_detail_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/calculators/calculator_library_screen.dart';
import 'package:mwp_workshop/features/tools/presentation/tools_screen.dart';

/// The registry id of the gear calculator — the PRD acceptance example.
const String kGearId = 'c01-gear-ratio';

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
  tester.view.devicePixelRatio = 3;
  tester.view.viewInsets = FakeViewPadding.zero;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);

  final GoRouter router = createAppRouter(initialLocation: '/tools');
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      // The detail screen watches this at build time; the database behind
      // it is not touched until a save, which this test never performs.
      overrides: <Override>[
        presetsProvider(kGearId)
            .overrideWith((Ref ref) => Stream<List<CalcPresetRow>>.value(
                  const <CalcPresetRow>[],
                )),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('two taps from Tools reach the gear calculator', (tester) async {
    await _pumpApp(tester);
    expect(find.byType(ToolsScreen), findsOneWidget);

    // Tap 1: the Calculators module opens its grouped library.
    await tester.tap(find.byKey(const Key('tool-tile-calculators')));
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorLibraryScreen), findsOneWidget);

    // Tap 2: the gear calculator opens the shared template.
    await tester.tap(find.byKey(const Key('calculator-tile-$kGearId')));
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorDetailScreen), findsOneWidget);

    // The template's own parts are on screen — diagram, inputs, Calculate.
    expect(find.byKey(const Key('calculator-diagram')), findsOneWidget);
    expect(find.byKey(const Key('calc-input-driverTeeth')), findsOneWidget);
    expect(find.byKey(const Key('calc-input-drivenTeeth')), findsOneWidget);
    expect(find.byKey(const Key('calc-input-driverSpeed')), findsOneWidget);
    expect(find.byKey(const Key('calculator-calculate')), findsOneWidget);
    expect(find.text('Source-reviewed · not signed off'), findsWidgets);
  });

  testWidgets('PRD gear example: 20/40 teeth at 1500 RPM → 750 RPM, ×2',
      (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.byKey(const Key('tool-tile-calculators')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calculator-tile-$kGearId')));
    await tester.pumpAndSettle();

    // The three fields sit below the diagram — bring them into view.
    await tester.ensureVisible(find.byKey(const Key('calc-input-driverTeeth')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('calc-input-driverTeeth')),
      '20',
    );
    await tester.enterText(
      find.byKey(const Key('calc-input-drivenTeeth')),
      '40',
    );
    await tester.enterText(
      find.byKey(const Key('calc-input-driverSpeed')),
      '1500',
    );
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('calculator-calculate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calculator-calculate')));
    await tester.pumpAndSettle();

    // Result card: the acceptance numbers, exactly as the engine formats
    // them — 750 RPM (not the 750.0000000000001 a naive round-trip shows),
    // ideal torque multiplier 2, speed factor 0.5, −50 % speed change.
    expect(find.byKey(const Key('calc-result-outputSpeed')), findsOneWidget);
    expect(find.text('750 RPM'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('0.5'), findsOneWidget);
    expect(find.text('-50%'), findsOneWidget);

    // The idealisation is stated next to the number, not buried.
    expect(find.text('Idealised result'), findsOneWidget);
    expect(
      find.textContaining('no slip and no losses'),
      findsOneWidget,
    );

    // Save and reopen affordances exist and the save action is live.
    expect(find.byKey(const Key('calculator-save')), findsOneWidget);
    expect(find.byKey(const Key('calculator-save-project')), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(find.byKey(const Key('calculator-save')))
          .onPressed,
      isNotNull,
    );
  });
}
