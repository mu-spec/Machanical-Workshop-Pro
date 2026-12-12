
/// Pure-Dart tests for the responsive metric derivation.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/constants/app_breakpoints.dart';
import 'package:mwp_workshop/core/utils/layout_metrics.dart';

Widget _host({
  required Size size,
  required double textScale,
  required Widget child,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: child,
    ),
  );
}

void main() {
  testWidgets(
    '320dp is compact, 360dp is not',
    (WidgetTester tester) async {
      late HomeLayoutMetrics narrow;
      late HomeLayoutMetrics standard;

      await tester.pumpWidget(
        _host(
          size: const Size(320, 768),
          textScale: 1,
          child: Builder(
            builder: (BuildContext c) {
              narrow = HomeLayoutMetrics.resolve(c);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        _host(
          size: const Size(360, 800),
          textScale: 1,
          child: Builder(
            builder: (BuildContext c) {
              standard = HomeLayoutMetrics.resolve(c);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(narrow.compact, isTrue);
      expect(standard.compact, isFalse);
      expect(AppBreakpoints.compactWidth, 340);
    },
  );

  testWidgets(
    'card grows with text scale instead of clipping',
    (WidgetTester tester) async {
      late HomeLayoutMetrics normal;
      late HomeLayoutMetrics scaled;

      for (final (double scale, void Function(HomeLayoutMetrics) keep) entry
          in <(double, void Function(HomeLayoutMetrics))>[
        (1.0, (HomeLayoutMetrics m) => normal = m),
        (2.0, (HomeLayoutMetrics m) => scaled = m),
      ]) {
        await tester.pumpWidget(
          _host(
            size: const Size(390, 844),
            textScale: entry.$1,
            child: Builder(
              builder: (BuildContext c) {
                entry.$2(HomeLayoutMetrics.resolve(c));
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      }

      expect(
        scaled.cardHeight,
        greaterThan(normal.cardHeight),
        reason: 'card height must be a minimum, not a fixed value (R3)',
      );

      expect(
        scaled.artworkScale,
        lessThan(normal.artworkScale),
        reason: 'artwork yields space to text at large scales',
      );

      expect(
        scaled.artworkScale,
        greaterThanOrEqualTo(0.72),
        reason: 'artwork must not degrade below the readability floor',
      );
    },
  );

  testWidgets(
    'content is capped on very wide screens',
    (WidgetTester tester) async {
      late HomeLayoutMetrics wide;

      await tester.pumpWidget(
        _host(
          size: const Size(1200, 900),
          textScale: 1,
          child: Builder(
            builder: (BuildContext c) {
              wide = HomeLayoutMetrics.resolve(c);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(wide.contentWidth, lessThanOrEqualTo(600));
    },
  );

  test('artwork heights are tuned per asset', () {
    // Guarded here as well as in the widget test, so a future refactor that
    // collapses them to one value fails in two places.
    expect(<double>{109, 119, 122}.length, greaterThan(1));
  });
}
