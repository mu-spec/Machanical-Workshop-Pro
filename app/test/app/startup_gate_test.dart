/// The startup gate: nothing routed is painted until the stored onboarding
/// preference has been read, and each outcome is honest about what happened.
///
/// **This file exists because the physical-device recording caught the exact
/// defect it covers.** On a fresh install the router's first frame was Home
/// (its `initialLocation`) and the redirect to Welcome only ran once the
/// settings stream answered — so Home flashed before Welcome. The gate in
/// `MwpApp`'s builder removes that window entirely: while the read is in
/// flight only the branded startup state exists, and the first painted
/// destination is decided by the answer, not raced against it.
///
/// The settings read is deliberately *slow* in these tests, standing in for
/// SQLite opening behind a cold start; a synchronous fake would hide the
/// defect completely. Nothing here runs `pumpAndSettle`: the startup state
/// carries a real progress indicator, and Home's loading strip animates
/// indefinitely, so bounded pumping is the only honest way to advance.
library;

import '../support/workshop_profile_fake.dart';

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/app.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/home/presentation/home_screen.dart';
import 'package:mwp_workshop/features/onboarding/presentation/welcome_screen.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';
import 'package:mwp_workshop/features/startup/presentation/startup_screen.dart';

/// A repository whose first read is slow, failing, or silent — the three
/// shapes a cold-start SQLite read can take.
class _FakeSettingsRepository with WorkshopProfileFake implements SettingsRepository {
  _FakeSettingsRepository({
    this.delay,
    this.completed = false,
    this.fail = false,
    this.failFirst = false,
    this.neverAnswers = false,
  });

  /// How long each read takes. Null means immediate.
  final Duration? delay;

  final bool completed;

  /// Every read fails.
  final bool fail;

  /// The first read fails and later reads succeed — the retry path.
  final bool failFirst;

  /// Never emits at all, standing in for a read that has not completed and
  /// may not. Not a long `Duration`: a pending timer outlives the widget tree
  /// and the test binding fails the test for it, masking the assertion.
  final bool neverAnswers;

  final List<String> calls = <String>[];

  final Completer<void> _never = Completer<void>();

  bool _failedOnce = false;

  @override
  Stream<AppSettingsSnapshot> watch() async* {
    if (neverAnswers) {
      await _never.future;
      return;
    }
    if (delay != null) await Future<void>.delayed(delay!);
    if (fail || (failFirst && !_failedOnce)) {
      _failedOnce = true;
      throw const SettingsWriteFailure('settings unreadable');
    }
    yield AppSettingsSnapshot(
      unitSystem: UnitSystem.metric,
      onboardingCompleted: completed,
    );
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    calls.add('setUnitSystem');
  }

  @override
  Future<void> completeOnboarding() async {
    calls.add('completeOnboarding');
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    calls.add('completeOnboardingWithUnit');
  }
}

/// Pumps a bounded number of frames. See the library doc: `pumpAndSettle`
/// would hang on the startup spinner and on Home's loading indicators.
Future<void> _pumpFor(
  WidgetTester tester, {
  int frames = 10,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

/// Boots the real app — `MwpApp`, router and all — against a fake settings
/// read, exactly as `main()` would, only with the repository substituted.
Future<void> _boot(WidgetTester tester, {required SettingsRepository repo}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        settingsRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MwpApp(),
    ),
  );
}

void main() {
  group('delayed database initialisation', () {
    testWidgets(
        'a fresh install sees only the startup state until the read lands, '
        'then Welcome — Home is never shown', (tester) async {
      final _FakeSettingsRepository repo = _FakeSettingsRepository(
        delay: const Duration(milliseconds: 200),
      );
      await _boot(tester, repo: repo);

      // Well before the read answers: the branded state is up, and neither
      // destination exists yet — this is the frame that used to be Home.
      await _pumpFor(tester, frames: 3);
      expect(find.byType(StartupScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing,
          reason: 'Home must not flash on a fresh install');
      expect(find.byType(WelcomeScreen), findsNothing,
          reason: 'Welcome must wait for the answer, not race it');

      // Cross the delay, then let the answer propagate.
      await tester.pump(const Duration(milliseconds: 300));
      await _pumpFor(tester);

      expect(find.byType(WelcomeScreen), findsOneWidget,
          reason: 'a fresh install opens Welcome directly after initialisation');
      expect(find.byType(HomeScreen), findsNothing,
          reason: 'Home must not appear before, during or after the wait');
      expect(find.byType(StartupScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a returning user sees only the startup state until the read lands, '
        'then Home — Welcome is never shown', (tester) async {
      final _FakeSettingsRepository repo = _FakeSettingsRepository(
        delay: const Duration(milliseconds: 200),
        completed: true,
      );
      await _boot(tester, repo: repo);

      await _pumpFor(tester, frames: 3);
      expect(find.byType(StartupScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsNothing,
          reason: 'a returning user must never see Welcome');

      await tester.pump(const Duration(milliseconds: 300));
      await _pumpFor(tester);

      expect(find.byType(HomeScreen), findsOneWidget,
          reason: 'a returning user opens Home after initialisation');
      expect(find.byType(WelcomeScreen), findsNothing,
          reason: 'Welcome must not appear once onboarding is completed');
      expect(find.byType(StartupScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a read that never answers keeps the startup state up and '
        'shows no destination', (tester) async {
      final _FakeSettingsRepository repo = _FakeSettingsRepository(
        neverAnswers: true,
      );
      await _boot(tester, repo: repo);

      await _pumpFor(tester, frames: 20);

      expect(find.byType(StartupScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(tester.takeException(), isNull,
          reason: 'an unanswered read is a wait, not a crash');
    });

    testWidgets('a failed read is shown honestly, with neither destination',
        (tester) async {
      final _FakeSettingsRepository repo = _FakeSettingsRepository(
        delay: const Duration(milliseconds: 20),
        fail: true,
      );
      await _boot(tester, repo: repo);

      await tester.pump(const Duration(milliseconds: 100));
      await _pumpFor(tester);

      expect(find.byType(StartupScreen), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget,
          reason: 'the failure must be visible and recoverable, not guessed '
              'past');
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(tester.takeException(), isNull,
          reason: 'an unreadable settings row must not crash the app');
    });

    testWidgets('retry after a failed read re-runs it and reaches the right '
        'destination', (tester) async {
      final _FakeSettingsRepository repo = _FakeSettingsRepository(
        delay: const Duration(milliseconds: 20),
        failFirst: true,
      );
      await _boot(tester, repo: repo);

      await tester.pump(const Duration(milliseconds: 100));
      await _pumpFor(tester);
      expect(find.text('Try again'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pump(const Duration(milliseconds: 100));
      await _pumpFor(tester);

      expect(find.byType(WelcomeScreen), findsOneWidget,
          reason: 'the retried read succeeds and a fresh install lands on '
              'Welcome');
      expect(find.byType(StartupScreen), findsNothing);
      expect(find.text('Try again'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the gate never writes', () {
    testWidgets('no settings write occurs on any launch path',
        (tester) async {
      for (final bool completed in <bool>[true, false]) {
        final _FakeSettingsRepository repo = _FakeSettingsRepository(
          delay: const Duration(milliseconds: 20),
          completed: completed,
        );
        await _boot(tester, repo: repo);
        await tester.pump(const Duration(milliseconds: 100));
        await _pumpFor(tester);

        expect(repo.calls, isEmpty,
            reason: 'launching the app must never modify a preference');
        expect(
          find.byType(completed ? HomeScreen : WelcomeScreen),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
}
