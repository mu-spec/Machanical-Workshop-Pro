/// Source-level regression coverage for owner-side execution.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/cutting/presentation/cut_setup_screen.dart';
import 'package:mwp_workshop/features/cutting/application/cut_setup_controller.dart';

void main() {
  for (final double width in <double>[320, 360, 390, 412]) {
    for (final double scale in <double>[1, 2]) {
      testWidgets('cut setup reflows at $width dp / ${scale}x', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const CutSetupScreen(),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Pieces & quantities'), findsOneWidget);
        expect(find.text('Allow rotation'), findsOneWidget);
        expect(find.text('Grain sensitive'), findsOneWidget);
        await tester.ensureVisible(find.text('Optimize'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Optimize').hitTestable(), findsOneWidget);
        await tester.ensureVisible(find.text('Layout 1D'));
        await tester.pump();
        await tester.tap(find.text('Layout 1D'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Length (mm)'), findsWidgets);
        expect(find.text('Allow rotation'), findsNothing);
        final ProviderContainer container = ProviderScope.containerOf(
            tester.element(find.byType(CutSetupScreen)));
        final String stockId = container.read(cutSetupProvider).stocks.first.id;
        final Finder stockLength = find.byKey(ValueKey<String>('stock-$stockId-length'));
        await tester.ensureVisible(stockLength);
        await tester.pump();
        expect(tester.getSize(stockLength).width, greaterThan(130));
        await tester.enterText(stockLength, '1800.5');
        await tester.pump();
        expect(container.read(cutSetupProvider).stocks.first.lengthText, '1800.5');
        await tester.enterText(stockLength, '');
        await tester.pump();
        expect(find.text('Bar length must be a positive number.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
