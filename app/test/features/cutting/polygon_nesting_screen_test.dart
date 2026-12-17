/// m70 widget smoke: sheet/piece sections, the Fabrication bridge
/// entry, constraint disclosures, refusal display, result chrome keys
/// and export controls.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/presentation/polygon_nesting/polygon_nesting_screen.dart';

void main() {
  testWidgets('renders sheet setup, pieces, constraints and solve cards',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: PolygonNestingScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('m70.back')), findsOneWidget);
    expect(find.text('Irregular Nesting'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.addStock')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.addPiece')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.importPattern')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.rotation')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.grain')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('m70.run')), findsOneWidget);
    expect(find.text('Kerf is applied once, by this solver'),
        findsNothing,
        reason: 'copy is inside a longer paragraph — check substring');
    expect(
      find.textContaining('Kerf is applied once'),
      findsOneWidget,
    );
    expect(
      find.textContaining('no guillotine claim'),
      findsOneWidget,
    );
  });

  testWidgets('running with zero pieces refuses with an honest message',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: PolygonNestingScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('m70.run')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Add at least one stock sheet'),
        findsOneWidget);
  });

  testWidgets('the add-piece dialog offers rect, circle and polygon',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: PolygonNestingScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('m70.addPiece')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('m70.addPieceOk')),
        findsOneWidget);
    expect(find.text('Rectangle'), findsOneWidget);
    expect(find.text('Circle / disc'), findsOneWidget);
    expect(find.text('Polygon'), findsOneWidget);
    // Polygon mode never silently substitutes a bounding box — the
    // vertices field is explicit.
    expect(find.textContaining('Vertices'), findsOneWidget);
  });

  testWidgets('export controls appear only with a plan (absent before a '
      'run)', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: PolygonNestingScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('m70.exportCsv')),
        findsNothing);
    expect(find.byKey(const ValueKey<String>('m70.exportPdf')),
        findsNothing);
    expect(find.byKey(const ValueKey<String>('m70.exportDxf')),
        findsNothing);
    expect(find.byKey(const ValueKey<String>('m70.quote')), findsNothing);
    expect(find.byKey(const ValueKey<String>('m70.canvas')), findsNothing);
  });
}
