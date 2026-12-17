/// The first-launch gate, the asynchronous initialisation behind it, and
/// cold-start deep links.
///
/// **This file exists because the gate had no coverage at all.** The two existing
/// router tests call `createAppRouter` without a container, so the redirect
/// returned "no opinion" in every one of them, and the suite was green while the
/// gate was broken for any fresh install whose settings read completed after the
/// first route was processed. Most of what follows fails without the fix in
/// `app_router.dart`.
library;

import '../../support/workshop_profile_fake.dart';

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/router/app_router.dart';
import 'package:mwp_workshop/core/router/app_routes.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';

/// A repository whose first read is *slow*, which is the whole point.
///
/// On a real device the settings row is a SQLite query behind a stream, and the
/// first route is processed before it answers. A fake that answers synchronously
/// hides the defect completely, so [delay] is required rather than defaulted.
class _SlowSettingsRepo with WorkshopProfileFake implements SettingsRepository {
  _SlowSettingsRepo({
    this.delay,
    this.neverAnswers = false,
    this.completed = false,
    this.fail = false,
  });

  /// How long the first read takes. Null means immediate.
  final Duration? delay;

  /// Never emits at all, standing in for a read that has not completed and may
  /// not. Not `Duration(days: 1)`: a pending timer outlives the widget tree and
  /// the test binding fails the test for it, which would mask the assertion.
  final bool neverAnswers;
  final bool completed;

  /// Emits an error instead of a value, which is what an unreadable settings row
  /// looks like.
  final bool fail;

  final List<String> calls = <String>[];

  final Completer<void> _never = Completer<void>();

  @override
  Stream<AppSettingsSnapshot> watch() async* {
    if (neverAnswers) {
      await _never.future;
      return;
    }
    if (delay != null) await Future<void>.delayed(delay!);
    if (fail) throw const SettingsWriteFailure('settings unreadable');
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

/// Pumps a bounded number of frames.
///
/// `pumpAndSettle` cannot be used for the "gate does not fire" cases: Home's
/// loading indicators animate indefinitely, so it times out and reports nothing
/// useful about the thing under test.
Future<void> _pumpFor(WidgetTester tester, {int frames = 40}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Boots the real router against a real container with a slow settings read.
Future<GoRouter> _boot(
  WidgetTester tester, {
  required SettingsRepository repo,
  String initialLocation = AppRoutes.home,
}) async {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      settingsRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);

  final GoRouter router = createAppRouter(
    container: container,
    initialLocation: initialLocation,
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  return router;
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  group('asynchronous initialisation', () {
    testWidgets('a fresh install reaches onboarding when the read lands late',
        (tester) async {
      // The read takes 50ms; the first route is processed at ~0ms. That is the
      // exact sequence that was broken.
      final _SlowSettingsRepo repo = _SlowSettingsRepo(
        delay: const Duration(milliseconds: 50),
      );
      final GoRouter router = await _boot(tester, repo: repo);

      await _pumpFor(tester);

      expect(
        _location(router),
        AppRoutes.onboarding,
        reason: 'the gate must be re-evaluated when the preference arrives, not '
            'only when the router itself navigates',
      );
    });

    testWidgets('a returning user is not sent to onboarding', (tester) async {
      final _SlowSettingsRepo repo = _SlowSettingsRepo(
        delay: const Duration(milliseconds: 50),
        completed: true,
      );
      final GoRouter router = await _boot(tester, repo: repo);

      await _pumpFor(tester);

      expect(_location(router), AppRoutes.home);
    });

    testWidgets('no navigation happens while the preference is unknown',
        (tester) async {
      final _SlowSettingsRepo repo = _SlowSettingsRepo(neverAnswers: true);
      final GoRouter router = await _boot(tester, repo: repo);

      await _pumpFor(tester, frames: 10);

      // `null` means "no opinion". Guessing false here is what produces the
      // welcome-screen flash on every cold start for a returning user.
      expect(
        _location(router),
        AppRoutes.home,
        reason: 'an unknown preference must not be resolved by guessing',
      );
      expect(
        repo.calls,
        isEmpty,
        reason: 'the gate reads; it never writes',
      );
    });

    testWidgets('an unreadable settings row does not trap the user',
        (tester) async {
      final _SlowSettingsRepo repo = _SlowSettingsRepo(
        delay: const Duration(milliseconds: 20),
        fail: true,
      );
      final GoRouter router = await _boot(tester, repo: repo);

      await _pumpFor(tester);

      expect(_location(router), AppRoutes.home);
      expect(
        tester.takeException(),
        isNull,
        reason: 'a preference that cannot be read must not crash the app',
      );
    });

    testWidgets('converges and stays put — no flicker once resolved',
        (tester) async {
      final _SlowSettingsRepo repo = _SlowSettingsRepo(
        delay: const Duration(milliseconds: 50),
      );
      final GoRouter router = await _boot(tester, repo: repo);

      await _pumpFor(tester);
      expect(_location(router), AppRoutes.onboarding);

      // The destination must be stable, not oscillating between Home and
      // onboarding on subsequent frames.
      for (int i = 0; i < 5; i++) {
        await _pumpFor(tester, frames: 5);
        expect(
          _location(router),
          AppRoutes.onboarding,
          reason: 'the gate must converge, not flicker',
        );
      }
    });
  });

  group('cold-start deep links', () {
    for (final String target in <String>[
      AppRoutes.projects,
      AppRoutes.tools,
      AppRoutes.library,
      AppRoutes.settings,
    ]) {
      testWidgets('an un-onboarded install cannot deep-link to $target',
          (tester) async {
        final _SlowSettingsRepo repo = _SlowSettingsRepo(
          delay: const Duration(milliseconds: 50),
        );
        final GoRouter router = await _boot(
          tester,
          repo: repo,
          initialLocation: target,
        );

        await _pumpFor(tester);

        expect(
          _location(router),
          AppRoutes.onboarding,
          reason: 'a shortcut, notification or OS-restored route must not skip '
              'the welcome flow on a fresh install',
        );
      });

      testWidgets('an onboarded install still deep-links to $target',
          (tester) async {
        final _SlowSettingsRepo repo = _SlowSettingsRepo(
          delay: const Duration(milliseconds: 50),
          completed: true,
        );
        final GoRouter router = await _boot(
          tester,
          repo: repo,
          initialLocation: target,
        );

        await _pumpFor(tester);

        expect(
          _location(router),
          target,
          reason: 'once onboarded, the gate must not touch ordinary navigation',
        );
      });
    }

    testWidgets('an onboarded install cannot return to the welcome flow',
        (tester) async {
      final _SlowSettingsRepo repo = _SlowSettingsRepo(
        delay: const Duration(milliseconds: 50),
        completed: true,
      );
      final GoRouter router = await _boot(
        tester,
        repo: repo,
        initialLocation: AppRoutes.onboarding,
      );

      await _pumpFor(tester);

      expect(_location(router), AppRoutes.home);
    });
  });

  group('the gate never writes', () {
    testWidgets('no settings write occurs on any launch path', (tester) async {
      for (final bool completed in <bool>[true, false]) {
        final _SlowSettingsRepo repo = _SlowSettingsRepo(
          delay: const Duration(milliseconds: 20),
          completed: completed,
        );
        final GoRouter router = await _boot(tester, repo: repo);
        await _pumpFor(tester);
        expect(
          _location(router),
          completed ? AppRoutes.home : AppRoutes.onboarding,
        );
        expect(
          repo.calls,
          isEmpty,
          reason: 'launching the app must never modify a preference',
        );
      }
    });
  });
}
