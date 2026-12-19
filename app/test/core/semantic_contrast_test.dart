/// Source-authored contrast regressions; execute with the owner's toolchain.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_colors.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/core/theme/app_typography.dart';
import 'package:mwp_workshop/features/machine_doctor/presentation/fault_tree_screen.dart';
import 'package:mwp_workshop/features/identify/presentation/identify_widgets.dart';
import 'package:mwp_workshop/features/tools/presentation/widgets/calc_widgets.dart';

double _contrast(Color foreground, Color background) {
  final double a = foreground.computeLuminance();
  final double b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  test('opaque semantic pairs meet ordinary text contrast', () {
    final List<(Color, Color)> pairs = <(Color, Color)>[
      (AppTypography.lightCardTitle.color!, AppColors.white),
      (AppTypography.lightCardSubtitle.color!, AppColors.canvas),
      (AppTypography.warningBody.color!, const Color(0xFFFFF7E8)),
      (AppColors.statusWarningFg, AppColors.statusWarningBg),
      (AppColors.statusInfoFg, AppColors.statusInfoBg),
      (AppColors.danger, AppColors.dangerBg),
      (AppColors.white, AppColors.blue600),
      (AppColors.ink700, AppColors.white),
      (AppColors.navy900, const Color(0xFFFFC94A)),
      (Color.alphaBlend(Colors.black87, const Color(0xFFF59E0B)),
          const Color(0xFFF59E0B)),
    ];
    for (final (Color foreground, Color background) in pairs) {
      expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5),
          reason: '$foreground on $background');
    }
    expect(AppTypography.cardTitle.color, AppColors.white,
        reason: 'Home artwork still uses the white title');
  });

  testWidgets('Machine Doctor safety warning uses readable semantic ink',
      (WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(child: MaterialApp(
      theme: AppTheme.light(),
      home: const FaultTreeScreen(),
    )));
    await tester.pump();
    final Finder panel = find.byKey(const Key('fault-tree-safety'));
    final Finder warning = find.descendant(
        of: panel, matching: find.textContaining('Isolate hazardous energy'));
    final Text text = tester.widget<Text>(warning);
    expect(text.style?.color, AppColors.statusWarningFg);
    final Icon icon = tester.widget<Icon>(find.descendant(
        of: panel, matching: find.byIcon(Icons.warning_amber_rounded)));
    expect(icon.color, AppColors.statusWarningFg);
    final Container container = tester.widget<Container>(panel);
    final Color background = (container.decoration! as BoxDecoration).color!;
    expect(_contrast(text.style!.color!, background), greaterThanOrEqualTo(4.5));
    expect(_contrast(icon.color!, background), greaterThanOrEqualTo(3));
  });

  testWidgets('calculator selected and unselected labels contrast',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: CalcSelectRow(
        label: 'Mode', options: const <String>['Selected', 'Other'],
        value: 'Selected', onChanged: (_) {},
      )),
    ));
    await tester.pump();
    final Text selected = tester.widget<Text>(find.text('Selected'));
    final Text other = tester.widget<Text>(find.text('Other'));
    expect(_contrast(selected.style!.color!, AppColors.blue600), greaterThanOrEqualTo(4.5));
    expect(_contrast(other.style!.color!, AppColors.white), greaterThanOrEqualTo(4.5));
  });

  testWidgets('disabled shared actions retain readable labels',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(body: Column(children: <Widget>[
        PrimaryActionButton(label: 'Find', onPressed: null),
        CalcPrimaryButton(label: 'Calculate', onPressed: null),
      ])),
    ));
    await tester.pump();
    for (final String label in <String>['Find', 'Calculate']) {
      final Text text = tester.widget<Text>(find.text(label));
      expect(_contrast(text.style!.color!, AppColors.surface100),
          greaterThanOrEqualTo(4.5));
    }
  });


  testWidgets('calculator warning title and body use the warning palette',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(body: CalcNoticeCard(
        title: 'Caution', lines: <String>['Review the limits.'],
        kind: CalcNoticeKind.warning,
      )),
    ));
    await tester.pump();
    final Text title = tester.widget<Text>(find.text('Caution'));
    final Text body = tester.widget<Text>(find.text('Review the limits.'));
    expect(title.style!.color, AppColors.statusWarningFg);
    expect(body.style!.color, AppColors.statusWarningFg);
    expect(_contrast(title.style!.color!, AppColors.statusWarningBg),
        greaterThanOrEqualTo(4.5));
    expect(_contrast(body.style!.color!, AppColors.statusWarningBg),
        greaterThanOrEqualTo(4.5));
  });

}
