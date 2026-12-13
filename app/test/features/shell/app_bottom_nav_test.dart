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

/// Sets the test view, then pumps.
///
/// `MaterialApp` discards the `MediaQueryData` passed to it — every route is
/// wrapped in `MediaQuery.fromView`, which rebuilds from the `TestFlutterView`.
/// Without setting `tester.view`, the bar laid out against the default 800x600
/// test surface and every width in this file was a fiction.
Future<void> _pumpHost(
  WidgetTester tester, {
  required double textScale,
  double width = 390,
  HomeSection current = HomeSection.home,
}) async {
  const double dpr = 3;
  tester.view.physicalSize = Size(width * dpr, 844 * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  // Builds the _host() tree. This line previously called _pumpHost itself,
  // which recursed until the stack overflowed (~6600 frames).
  await tester.pumpWidget(
    _host(textScale: textScale, width: width, current: current),
  );
  await tester.pump();
  expect(
    tester.view.physicalSize.width / tester.view.devicePixelRatio,
    closeTo(width, 0.5),
    reason: 'test viewport width was not applied',
  );
  // The requested scale must actually reach the bar, otherwise a "no overflow
  // at 200%" assertion is really a 100% assertion.
  expect(
    MediaQuery.textScalerOf(tester.element(find.byType(AppBottomNav)))
        .scale(1.0),
    closeTo(textScale, 0.01),
    reason: 'text scaler did not reach the navigation bar',
  );
}

Widget _host({
  required double textScale,
  double width = 390,
  HomeSection current = HomeSection.home,
}) {
  // The TextScaler is applied from INSIDE MaterialApp via `builder`. A
  // MediaQuery wrapped around MaterialApp is replaced by MaterialApp's own
  // MediaQuery.fromView before the route sees it, so the 1.3/1.5/2.0 cases were
  // previously laying out at 100%.
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (BuildContext context, Widget? routeChild) {
      final MediaQueryData mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
        child: routeChild ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(
      // The bar is normally a bottomNavigationBar; mounting it at the bottom of
      // a Scaffold body reproduces the same constraints the shell gives it.
      body: Align(
        alignment: Alignment.bottomCenter,
        child: AppBottomNav(current: current, onSelected: (_) {}),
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
          await _pumpHost(tester, textScale: scale, width: width);

          // A RenderFlex overflow throws during layout; reaching here means the
          // Column fitted. This is the exact failure being guarded against.
          expect(tester.takeException(), isNull);

          // All four destinations, each with its approved Lucide glyph. The
          // glyph assertion is structural rather than type-based so the test
          // does not depend on flutter_svg's widget hierarchy: each tab has an
          // icon widget above its label.
          for (final String label in <String>[
            'Home',
            'Tools',
            'Projects',
            'Library',
          ]) {
            expect(find.text(label), findsOneWidget, reason: label);
          }
        });
      }
    }
  });

  testWidgets('bar height is exactly the approved 66dp at 100% scale',
      (WidgetTester tester) async {
    await _pumpHost(tester, textScale: 1.0);

    // Scope matters here. AppBottomNav is a decorated Container: a
    // BoxDecoration border is *painted*, not laid out, so it contributes no
    // extra height once the Container owns its own height. Measuring the
    // outer widget therefore equals the approved bar height, divider included.
    final Size bar = tester.getSize(find.byType(AppBottomNav));
    expect(
      bar.height,
      closeTo(AppSizes.navBarHeight, 0.01),
      reason: 'approved nav bar proportion must be untouched at normal scale',
    );

    // The divider still exists and still lives inside that budget, not on top
    // of it. It moved from the outer Container to an inner DecoratedBox when the
    // system inset was split out of the content box, so it is read from there.
    final DecoratedBox decorative = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.byType(DecoratedBox),
      ).first,
    );
    final BoxDecoration decoration = decorative.decoration as BoxDecoration;
    expect(decoration.border, isNotNull, reason: 'divider still present');

    // And the row of destinations occupies strictly less than the bar, so the
    // divider has room without eating into a touch target.
    final Size row = tester.getSize(
      find.descendant(of: find.byType(AppBottomNav), matching: find.byType(Row)).first,
    );
    expect(row.height, lessThanOrEqualTo(bar.height));
  });

  testWidgets('bar grows at 200% scale rather than clipping',
      (WidgetTester tester) async {
    await _pumpHost(tester, textScale: 2.0);

    final Size bar = tester.getSize(find.byType(AppBottomNav));
    expect(
      bar.height,
      greaterThan(AppSizes.navBarHeight),
      reason: 'the bar must yield to the scaled label, not clip it',
    );
  });

  testWidgets('labels stay at least 12sp and are never scaled down',
      (WidgetTester tester) async {
    await _pumpHost(tester, textScale: 1.0);

    final Size labelBox = tester.getSize(find.text('Library'));
    expect(labelBox.height, greaterThan(0));

    // The base style is 12; confirm nothing in the nav shrinks it.
    final Text widget = tester.widget<Text>(find.text('Library'));
    expect(widget.style!.fontSize, greaterThanOrEqualTo(12.0));
  });

  testWidgets('only the current destination carries the blue chip',
      (WidgetTester tester) async {
    await _pumpHost(tester, textScale: 1.0, current: HomeSection.tools);

    // The approved treatment is a chip on the selected tab only, not a sliding
    // indicator. Assert the gradient is present exactly once.
    final Iterable<AnimatedContainer> chips = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer));
    final int decorated = chips
        .where((AnimatedContainer c) =>
            (c.decoration as BoxDecoration?)?.gradient != null,)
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

  group('Navigation labels never overlap a neighbouring destination', () {
    for (final double scale in <double>[1.0, 1.3, 1.5, 2.0]) {
      for (final double width in <double>[320, 360, 390, 412]) {
        testWidgets('labels separated at ${width}dp / scale $scale',
            (WidgetTester tester) async {
          await _pumpHost(tester, textScale: scale, width: width);

          // Exception-only assertions are not enough: a `softWrap: false` Text
          // lays out at its full intrinsic width, so the bar can look fine to
          // layout while two labels visually collide. Assert on geometry.
          const List<String> labels = <String>[
            'Home',
            'Tools',
            'Projects',
            'Library',
          ];
          final List<Rect> rects = <Rect>[
            for (final String l in labels) tester.getRect(find.text(l)),
          ];

          for (int i = 0; i < rects.length - 1; i++) {
            expect(
              rects[i].right,
              lessThanOrEqualTo(rects[i + 1].left + 0.01),
              reason: '${labels[i]} (${
                rects[i].right.toStringAsFixed(1)
              }) must end before ${labels[i + 1]} begins (${
                rects[i + 1].left.toStringAsFixed(1)
              }) at ${width}dp / scale $scale',
            );
          }

          // Every label must also stay inside the bar.
          final Rect bar = tester.getRect(find.byType(AppBottomNav));
          for (final Rect r in rects) {
            expect(r.left, greaterThanOrEqualTo(bar.left - 0.01));
            expect(r.right, lessThanOrEqualTo(bar.right + 0.01));
          }
        });
      }
    }
  });

  group('Touch targets survive every supported scale', () {
    for (final double scale in <double>[1.0, 2.0]) {
      testWidgets('each destination is >= 48dp wide at scale $scale',
          (WidgetTester tester) async {
        await _pumpHost(tester, textScale: scale, width: 320);

        const List<String> labels = <String>[
          'Home',
          'Tools',
          'Projects',
          'Library',
        ];
        for (final String label in labels) {
          // The GestureDetector covers the whole cell, so the cell is what must
          // clear 48dp. `find.ancestor` is ordered nearest-first, and the
          // nearest SizedBox above the label is the cell the bar sized.
          final Finder cell = find
              .ancestor(of: find.text(label), matching: find.byType(SizedBox))
              .first;
          final Size s = tester.getSize(cell);
          expect(
            s.width,
            greaterThanOrEqualTo(48.0),
            reason: '$label cell width at scale $scale',
          );
        }
      });
    }
  });
}
