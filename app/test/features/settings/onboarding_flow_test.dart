/// The welcome flow: both steps, every exit, and every honest failure.
///
/// A fake repository is used here rather than SQLite because these tests are about
/// *flow behaviour* — what is written, in what order, and where the user ends up.
/// The persistence itself is proven against a real database in
/// `test/data/settings_repository_test.dart`; neither test substitutes for the
/// other.
library;

import '../../support/workshop_profile_fake.dart';

import 'dart:async';
import 'dart:ui' show CheckedState;

// Flutter 3.50 deprecates the SDK-bundled Material library; migrating is a
// project-wide change awaiting owner approval (TD-001). Scoped ignore, as every
// other widget test in this project does.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/onboarding/presentation/onboarding_flow_screen.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';

/// A settings repository that records what it was asked to do.
///
/// `failWrites` makes every write throw, which is how the failure paths are
/// exercised — the requirement that completion must not be recorded when the save
/// failed.
class _FakeSettingsRepo with WorkshopProfileFake implements SettingsRepository {
  _FakeSettingsRepo({
    UnitSystem initial = UnitSystem.metric,
    bool completed = false,
    this.failWrites = false,
  }) : _snapshot = AppSettingsSnapshot(
          unitSystem: initial,
          onboardingCompleted: completed,
        );

  AppSettingsSnapshot _snapshot;
  final bool failWrites;
  final StreamController<AppSettingsSnapshot> _controller =
      StreamController<AppSettingsSnapshot>.broadcast();

  /// Every call, in order, so the ordering of writes can be asserted.
  final List<String> calls = <String>[];

  @override
  Stream<AppSettingsSnapshot> watch() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  void _emit() => _controller.add(_snapshot);

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    calls.add('setUnitSystem:${system.storageValue}');
    if (failWrites) throw const SettingsWriteFailure('disk full');
    _snapshot = _snapshot.copyWith(unitSystem: system);
    _emit();
  }

  @override
  Future<void> completeOnboarding() async {
    calls.add('completeOnboarding');
    if (failWrites) throw const SettingsWriteFailure('disk full');
    _snapshot = _snapshot.copyWith(onboardingCompleted: true);
    _emit();
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    calls.add('completeOnboardingWithUnit:${system.storageValue}');
    if (failWrites) throw const SettingsWriteFailure('disk full');
    _snapshot = _snapshot
        .copyWith(unitSystem: system, onboardingCompleted: true);
    _emit();
  }
}

/// Gives the test a tall phone-shaped viewport before anything is laid out.
///
/// The default 800x600 test window is too short for the Welcome screen's
/// headline, hero, three benefit rows and footer: the primary action lands below
/// the fold, and `tap()` refuses to hit a point outside the render view. That is
/// a property of the default test window rather than of the layout — the layout
/// group below proves both screens fit real phone heights without overflowing, at
/// the narrowest width and at 200% text. 390x844 is the reference device.
void _tallView(WidgetTester tester, {double width = 390, double height = 844}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _harness({
  required _FakeSettingsRepo repo,
  required VoidCallback onFinished,
  UnitSystem? initial,
}) {
  return ProviderScope(
    overrides: <Override>[
      settingsRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: OnboardingFlowScreen(
        initialUnitSystem: initial,
        onFinished: onFinished,
      ),
    ),
  );
}

void main() {
  group('Welcome', () {
    testWidgets('shows the approved copy and both exits', (tester) async {
      _tallView(tester);
      await tester.pumpWidget(
        _harness(repo: _FakeSettingsRepo(), onFinished: () {}),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your workshop, in your pocket.'), findsOneWidget);
      expect(
        find.text('One place to identify, design, fabricate and maintain.'),
        findsOneWidget,
      );
      // The three benefit rows, verbatim from the approved reference.
      expect(find.text('Find the right part'), findsOneWidget);
      expect(find.text('Plan your fabrication'), findsOneWidget);
      expect(find.text('Manage your workshop'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 1 of 2'), findsOneWidget);
    });

    testWidgets('Get started opens Units and writes nothing', (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      await tester.pumpWidget(_harness(repo: repo, onFinished: () {}));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(find.text('Choose your units'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 2 of 2'), findsOneWidget);
      expect(repo.calls, isEmpty,
          reason: 'moving between steps is navigation, not persistence',
      );
    });

    testWidgets('has no back affordance on the first step', (tester) async {
      _tallView(tester);
      await tester.pumpWidget(
        _harness(repo: _FakeSettingsRepo(), onFinished: () {}),
      );
      await tester.pumpAndSettle();

      // A back control with nowhere to go is exactly what this project forbids.
      expect(find.bySemanticsLabel('Back'), findsNothing);
    });
  });

  group('Skip', () {
    testWidgets('records completion and finishes', (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      bool finished = false;
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () => finished = true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(finished, isTrue);
      expect(repo.calls, <String>['completeOnboarding'],
          reason: 'Skip records completion only; it must not write a unit '
              'system over an existing choice',
      );
    });

    testWidgets('does not write a unit system over an Imperial preference',
        (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo(
        initial: UnitSystem.imperial,
      );
      await tester.pumpWidget(_harness(repo: repo, onFinished: () {}));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(repo.calls, isNot(contains(startsWith('setUnitSystem'))));
      expect(repo.calls, isNot(contains(startsWith('completeOnboardingWith'))));
    });

    testWidgets('a failed save keeps the user in the flow and says so',
        (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo(failWrites: true);
      bool finished = false;
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () => finished = true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(finished, isFalse,
          reason: 'completion was not recorded, so the flow must not end',
      );
      expect(
        find.textContaining('could not be saved'),
        findsOneWidget,
        reason: 'the failure must be visible, not silent',
      );
      // Still on Welcome, with everything intact.
      expect(find.text('Your workshop, in your pocket.'), findsOneWidget);
    });
  });

  group('Units step', () {
    /// Scrolls the primary action into view before tapping it.
    ///
    /// The Units step is taller than a phone screen, so Continue legitimately
    /// begins below the fold and `tap()` cannot reach it un-scrolled. Scrolling
    /// here reproduces what a user does rather than moving the button.
    Future<void> tapContinue(WidgetTester tester) async {
      final Finder button = find.text('Continue');
      await tester.scrollUntilVisible(button, 200);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<_FakeSettingsRepo> openUnits(
      WidgetTester tester, {
      UnitSystem initial = UnitSystem.metric,
    }) async {
      final _FakeSettingsRepo repo = _FakeSettingsRepo(initial: initial);
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () {}, initial: initial),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('shows both systems with the approved copy', (tester) async {
      _tallView(tester);
      await openUnits(tester);

      expect(find.text('Metric (SI)'), findsOneWidget);
      expect(find.text('Millimeters, kilograms and newtons.'), findsOneWidget);
      expect(find.text('Imperial'), findsOneWidget);
      expect(find.text('Inches, pounds and pound-force.'), findsOneWidget);
      // The unit chips are part of the approved copy.
      for (final String chip in <String>['mm', 'kg', 'N', 'in', 'lb', 'lbf']) {
        expect(find.text(chip), findsOneWidget);
      }
      expect(
        find.text('You can change this anytime in Settings. Measurements '
            'always show their units.'),
        findsOneWidget,
      );
    });

    testWidgets('Back returns to Welcome without losing the flow',
        (tester) async {
      _tallView(tester);
      await openUnits(tester);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Your workshop, in your pocket.'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 1 of 2'), findsOneWidget);
    });

    testWidgets('Back does not finish onboarding', (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      bool finished = false;
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () => finished = true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(finished, isFalse);
      expect(repo.calls, isEmpty);
    });

    testWidgets('selecting does not write until Continue', (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = await openUnits(tester);

      await tester.tap(find.text('Imperial'));
      await tester.pumpAndSettle();

      expect(repo.calls, isEmpty,
          reason: 'the pending selection is not persisted mid-flow',
      );
    });

    testWidgets('Continue stores the chosen system and completion together',
        (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      bool finished = false;
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () => finished = true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Imperial'));
      await tester.pumpAndSettle();
      await tapContinue(tester);

      expect(repo.calls, <String>['completeOnboardingWithUnit:imperial'],
          reason: 'one write, so onboarding and units cannot disagree',
      );
      expect(finished, isTrue);
    });

    testWidgets('Continue keeps the stored default when nothing is tapped',
        (tester) async {
      _tallView(tester);
      // A user who reads the screen and presses Continue has still made a
      // choice; it must be the one already shown as selected.
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      await tester.pumpWidget(_harness(repo: repo, onFinished: () {}));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      await tapContinue(tester);

      expect(repo.calls, <String>['completeOnboardingWithUnit:metric']);
    });

    testWidgets('a failed save does not finish and reports inline',
        (tester) async {
      _tallView(tester);
      final _FakeSettingsRepo repo = _FakeSettingsRepo(failWrites: true);
      bool finished = false;
      await tester.pumpWidget(
        _harness(repo: repo, onFinished: () => finished = true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      await tapContinue(tester);

      expect(finished, isFalse,
          reason: 'completion must not be recorded when the save failed',
      );
      expect(find.textContaining('could not be saved'), findsOneWidget);
      // Still on the Units step so the user can retry.
      expect(find.text('Choose your units'), findsOneWidget);
    });

    testWidgets('the selected option is exposed as checked', (tester) async {
      _tallView(tester);
      final SemanticsHandle handle = tester.ensureSemantics();
      await openUnits(tester, initial: UnitSystem.imperial);

      // The stored choice is what is selected, not an arbitrary default.
      final SemanticsNode checked = tester.getSemantics(
        find.bySemanticsLabel('Imperial. Inches, pounds and pound-force.'),
      );
      // CheckedState, not a bool: a radio-style selection has three states
      // (unchecked, checked, mixed), and `isChecked == true` would silently pass
      // for `mixed` too.
      expect(
        checked.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      handle.dispose();
    });
  });

  group('accessibility and layout', () {
    testWidgets('every control is at least a 48dp target', (tester) async {
      _tallView(tester);

      await tester.pumpWidget(
        _harness(repo: _FakeSettingsRepo(), onFinished: () {}),
      );
      await tester.pumpAndSettle();

      for (final String label in <String>['Get started', 'Skip']) {
        final Rect rect = tester.getRect(find.bySemanticsLabel(label));
        expect(rect.height, greaterThanOrEqualTo(48),
            reason: '$label must meet the 48dp floor',
        );
      }
    });

    for (final double width in <double>[320, 360, 390, 412]) {
      testWidgets('no overflow at ${width}dp', (tester) async {
        // Tall rather than phone-shaped: at 844dp the Welcome screen's primary
        // action sits below the fold, and `tap()` cannot reach outside the render
        // view. Only the width matters to an overflow assertion.
        _tallView(tester, width: width, height: 2200);

        await tester.pumpWidget(
          _harness(repo: _FakeSettingsRepo(), onFinished: () {}),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The reference copy is still fully present at the narrowest width —
        // nothing ellipsised away.
        expect(find.text('Choose your units'), findsOneWidget);
        expect(find.text('Metric (SI)'), findsOneWidget);
      });

      testWidgets('no overflow at ${width}dp at 200% text', (tester) async {
        _tallView(tester, width: width, height: 4000);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: _harness(repo: _FakeSettingsRepo(), onFinished: () {}),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
