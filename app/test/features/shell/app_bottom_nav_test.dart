/// Regression tests for the P0 bottom-navigation overflow.
///
/// The nav chip put a fixed-height Column (icon + 12sp label) in a 44dp box. At
/// 200% text scale the label alone needs ~34dp, so the Column overflowed by 8px.
/// These tests lock in that the bar and chip grow with the text scaler, that
/// nothing clips, and that the approved proportions are exact at 100%.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/theme/app_spacing.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/features/home/domain/home_section.dart';
import 'package:mwp_workshop/features/shell/presentation/app_bottom_nav.dart';
import 'package:flutter_svg/flutter_svg.dart';

Widget _host({
  required double textScale,
  double width = 390,
  HomeSection current = HomeSection.home,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, 844),
      textScaler: TextScaler.linear(textScale),
      devicePixelRatio: 3,
    ),
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        // The bar is normally a bottomNavigationBar; mounting it at the bottom
        // of a Scaffold body reproduces the same constraints the shell gives it.
        body: Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNav(current: current, onSelected: (_) {}),
        ),
      ),
    ),
  );
}

void main() {
  group('Bottom navigation does not overflow at any text scale', () {
    for (final double scale in <double>[1.0, 1.3, 1.5, 2.0]) {
      for (final double width in <double>[320, 360, 390, 412]) {
        testWidgets(
            'no overflow at ${width}dp / text scale $scale',
            (WidgetTester tester) async {
          await tester.pumpWidget(_host(textScale: scale, width: width));
          await tester.pump();

          // A RenderFlex overflow throws during layout; reaching here means the
          // Column fitted. This is the exact failure being guarded against.
          expect(tester.takeException(), isNull);

          // All four destinations, each with its approved Lucide glyph.
          for (final String label in <String>[
            'Home',
            'Tools',
            'Projects',
            'Library',
          ]) {
            expect(find.text(label), findsOneWidget, reason: label);
          }
          expect(find.byType(SvgPicture), findsNWidgets(4));
        });
      }
    }
  });

  testWidgets('bar height is exactly the approved 66dp at 100% scale',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(textScale: 1.0));
    await tester.pump();

    final Size bar = tester.getSize(find.byType(AppBottomNav));
    expect(
      bar.height,
      closeTo(AppSizes.navBarHeight, 0.01),
      reason: 'approved nav bar proportion must be untouched at normal scale',
    );
  });

  testWidgets('bar grows at 200% scale rather than clipping',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(textScale: 2.0));
    await tester.pump();

    final Size bar = tester.getSize(find.byType(AppBottomNav));
    expect(
      bar.height,
      greaterThan(AppSizes.navBarHeight),
      reason: 'the bar must yield to the scaled label, not clip it',
    );
  });

  testWidgets('labels stay at least 12sp and are never scaled down',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(textScale: 1.0));
    await tester.pump();

    final Size labelBox = tester.getSize(find.text('Library'));
    expect(labelBox.height, greaterThan(0));

    // The base style is 12; confirm nothing in the nav shrinks it.
    final Text widget = tester.widget<Text>(find.text('Library'));
    expect(widget.style!.fontSize, greaterThanOrEqualTo(12.0));
  });

  testWidgets('only the current destination carries the blue chip',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(textScale: 1.0, current: HomeSection.tools));
    await tester.pump();

    // The approved treatment is a chip on the selected tab only, not a sliding
    // indicator. Assert the gradient is present exactly once.
    final Iterable<AnimatedContainer> chips = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer));
    final int decorated = chips
        .where((AnimatedContainer c) =>
            (c.decoration as BoxDecoration?)?.gradient != null)
        .length;
    expect(decorated, 1, reason: 'exactly one selected chip');

    // And it belongs to the selected destination.
    final Finder toolsChip = find.ancestor(
      of: find.text('Tools'),
      matching: find.byType(AnimatedContainer),
    );
    final BoxDecoration? d =
        tester.widget<AnimatedContainer>(toolsChip).decoration as BoxDecoration?;
    expect(d?.gradient, isNotNull, reason: 'Tools must be the selected chip');
  });
}
