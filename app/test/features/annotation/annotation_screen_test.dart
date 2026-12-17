/// m69 widget smoke: the required chrome (import CTA, tool chips,
/// calibrate control, undo/redo, save/export), the honest empty state
/// and the calibration warning copy.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/annotation/presentation/annotation_screen.dart';

void main() {
  testWidgets('empty state invites an import and states preservation',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: AnnotationScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('annotation.empty')),
        findsOneWidget);
    expect(find.text('Import a PDF or photo'), findsOneWidget);
    expect(
      find.textContaining('original is preserved'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('annotation.importCta')),
      findsOneWidget,
    );
  });

  testWidgets('tool chips, calibrate, undo/redo and header controls exist',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: AnnotationScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('annotation.tool.select')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.tool.dimension')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.tool.text')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.tool.line')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.tool.marker')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.calibrate')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.undo')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.redo')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.import')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.reopen')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.save')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('annotation.export')),
        findsOneWidget);
    expect(find.text('Drawing & Measurement'), findsOneWidget);
    expect(
      find.text('Calibrated annotation — estimates, not metrology'),
      findsOneWidget,
    );
  });

  testWidgets('choosing Dimension without calibration warns before use',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: AnnotationScreen()),
    ));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey<String>('annotation.tool.dimension')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('No calibration'), findsOneWidget);
    expect(
      find.textContaining('not a measurement'),
      findsWidgets,
      reason: 'the warning must say what a number would NOT be',
    );
  });
}
