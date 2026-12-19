/// Shared control regression coverage; intended for owner-side execution.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/core/theme/app_typography.dart';
import 'package:mwp_workshop/features/identify/presentation/identify_widgets.dart';
import 'package:mwp_workshop/features/tools/presentation/widgets/calc_widgets.dart';

void main() {
  test('surface-specific typography retains the Home artwork colors', () {
    expect(AppTypography.cardTitle.color, AppColors.white);
    expect(AppTypography.lightCardTitle.color, AppColors.navy900);
    expect(AppTypography.lightCardSubtitle.color, AppColors.ink600);
  });

  for (final double width in <double>[320, 360, 390, 412]) {
    for (final double scale in <double>[1, 2]) {
      testWidgets('shared controls at $width dp / ${scale}x', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final TextEditingController controller = TextEditingController();
        addTearDown(controller.dispose);
        final TextEditingController calcController = TextEditingController();
        addTearDown(calcController.dispose);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: <Widget>[
              MeasurementRow(symbol: 'd', label: 'Inner Diameter',
                controller: controller, unit: 'mm', units: const <String>['mm', 'in'],
                onUnitChanged: (_) {}, errorText: 'Enter a measured value.'),
              CalcInputRow(label: 'Density', controller: calcController,
                unit: 'kg/m³', units: const <String>['kg/m³', 'lb/in³'],
                onUnitChanged: (_) {}, errorText: 'Enter a valid density.'),
              PrimaryActionButton(label: 'Find matching components', onPressed: () {}),
              CalcPrimaryButton(label: 'Calculate and save the result', onPressed: () {}),
            ]),
          ))),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextFormField).first, '1234.56');
        await tester.pump();
        expect(controller.text, '1234.56');
        await tester.enterText(find.byType(TextFormField).last, '7850');
        await tester.pump();
        expect(calcController.text, '7850');
        expect(find.text('Enter a valid density.'), findsOneWidget);
        expect(find.text('Enter a measured value.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
