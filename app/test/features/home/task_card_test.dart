/// Task card unit/widget tests.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/home/domain/task_card_data.dart';
import 'package:mwp_workshop/features/home/presentation/widgets/task_card.dart';

void main() {
  test('all three cards have distinct ids and non-empty copy', () {
    expect(TaskCardData.all, hasLength(3));
    final Set<String> ids = TaskCardData.all.map((TaskCardData c) => c.id).toSet();
    expect(ids, hasLength(3));
    for (final TaskCardData c in TaskCardData.all) {
      expect(c.title, isNotEmpty);
      expect(c.subtitle, isNotEmpty);
      expect(c.assetPath, startsWith('assets/images/'));
    }
  });

  test('artwork heights are per-asset, not a single shared slot', () {
    // This is the regression guard for the Phase 00 finding: equal frames made
    // the motor read small because the assets carry different padding.
    final Set<double> heights =
        TaskCardData.all.map((TaskCardData c) => c.artworkHeightNormal).toSet();
    expect(
      heights.length,
      greaterThan(1),
      reason: 'artwork heights must be tuned per asset',
    );
  });

  testWidgets('card fires its callback exactly once per tap',
      (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: TaskCard(
          data: TaskCardData.all.first,
          compact: false,
          height: 120,
          artworkScale: 1,
          onTap: () => taps++,
        ),
      ),
    ),);

    await tester.tap(find.byType(TaskCard));
    // The press animation is finite, so a bounded settle is correct here.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(taps, 1);
  });

  testWidgets('card exposes a single combined semantics label',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: TaskCard(
          data: TaskCardData.all.first,
          compact: false,
          height: 120,
          artworkScale: 1,
          onTap: () {},
        ),
      ),
    ),);

    // Title and both subtitle lines are announced as one control, not four
    // separate fragments.
    expect(
      find.bySemanticsLabel(RegExp(r'Find a Part\. Bearings')),
      findsOneWidget,
    );
  });
}
