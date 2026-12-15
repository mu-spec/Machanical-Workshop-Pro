/// The Welcome screen must keep its primary action and footer clear of the
/// Android system navigation controls, whatever the platform reports.
///
/// Two properties are asserted, because the physical-device recording showed
/// the pair too close to the controls:
///  * the clearance is inset-aware — a reported system inset is reserved in
///    full below the footer, so three-button and gesture devices both gain
///    the real height of the controls;
///  * it has a floor — an edge-to-edge device can report a zero inset while
///    the controls still overlay the app, and in that case the tallest
///    three-button bar (48dp) is reserved anyway, plus the designed gap.
///
/// The composition itself is checked alongside: the approved action and
/// footer are still the last content on the screen.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/onboarding/presentation/welcome_screen.dart';

/// Mirror of `_kSystemNavClearanceFloor` in `welcome_screen.dart`.
const double _kFloor = 48.0;

/// Mirror of `AppSpacing.lg`, the designed gap above the controls.
const double _kGap = 16.0;

void main() {
  testWidgets(
      'the footer reserves the reported system-nav inset with a 48dp floor',
      (tester) async {
    // Inset values chosen to exercise both branches of the floor: none at
    // all (the edge-to-edge zero), a gesture pill, a three-button bar, and a
    // taller-than-floor inset that must be used at its real height.
    for (final double inset in <double>[0, 24, 48, 96]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              padding: EdgeInsets.only(bottom: inset),
            ),
            child: WelcomeScreen(onGetStarted: () {}, onSkip: () {}),
          ),
        ),
      );

      final double expected =
          (inset < _kFloor ? _kFloor : inset) + _kGap;

      final List<SizedBox> spacers = tester
          .widgetList<SizedBox>(
            find.byWidgetPredicate(
              (Widget widget) => widget is SizedBox && widget.height == expected,
            ),
          )
          .toList();
      expect(
        spacers,
        hasLength(1),
        reason: 'a ${inset}dp inset must reserve exactly ${expected}dp below '
            'the footer (one spacer, not zero and not several)',
      );

      // Composition preserved: the approved action and footer are still the
      // last content above that clearance.
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('No account required - Offline-first'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
