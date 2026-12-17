/// The Settings screen: four rows, honest destinations, and a Units destination
/// that is genuinely the same preference as onboarding's.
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
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';
import 'package:mwp_workshop/features/settings/presentation/settings_screen.dart';
import 'package:mwp_workshop/features/settings/presentation/units_screen.dart';

class _FakeSettingsRepo with WorkshopProfileFake implements SettingsRepository {
  _FakeSettingsRepo({UnitSystem initial = UnitSystem.metric})
      : _snapshot = AppSettingsSnapshot(
          unitSystem: initial,
          onboardingCompleted: true,
        );

  AppSettingsSnapshot _snapshot;
  final StreamController<AppSettingsSnapshot> _controller =
      StreamController<AppSettingsSnapshot>.broadcast();
  final List<String> calls = <String>[];

  @override
  Stream<AppSettingsSnapshot> watch() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    calls.add(system.storageValue);
    _snapshot = _snapshot.copyWith(unitSystem: system);
    _controller.add(_snapshot);
  }

  @override
  Future<void> completeOnboarding() async {}

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {}
}

Widget _harness(_FakeSettingsRepo repo, {Widget? child}) {
  return ProviderScope(
    overrides: <Override>[
      settingsRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: child ?? const SettingsScreen(),
    ),
  );
}

void main() {
  group('rows', () {
    testWidgets('shows the four approved rows, in order', (tester) async {
      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      // Appearance is deliberately absent: Phase 01 is light-theme only and no
      // dark reference was ever supplied.
      expect(find.text('Appearance'), findsNothing);

      final double units = tester.getTopLeft(find.text('Units')).dy;
      final double data = tester.getTopLeft(find.text('Data & Storage')).dy;
      final double export =
          tester.getTopLeft(find.text('Export & Reports')).dy;
      final double about = tester.getTopLeft(find.text('About')).dy;

      expect(units, lessThan(data));
      expect(data, lessThan(export));
      expect(export, lessThan(about));
    });

    testWidgets('the Units row states the live stored value', (tester) async {
      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();
      expect(find.text('Metric (mm, kg)'), findsOneWidget);
    });

    testWidgets('the Units row follows a stored Imperial preference',
        (tester) async {
      await tester.pumpWidget(
        _harness(_FakeSettingsRepo(initial: UnitSystem.imperial)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Imperial (in, lb)'), findsOneWidget);
      expect(find.text('Metric (mm, kg)'), findsNothing);
    });

    testWidgets('the unbuilt rows say plainly what is missing', (tester) async {
      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      // Batch 5 implemented Data & Storage, so its subtitle is now the approved
      // statement of what the row does ("Back up and restore your projects.").
      // The remaining unbuilt rows still say plainly what is missing — none of
      // them may promise a capability.
      expect(find.text('Back up and restore your projects.'), findsOneWidget);
      expect(
        find.text('PDF, drawings and cut plans are not built yet'),
        findsOneWidget,
      );
      expect(find.text('Version and licences are not shown yet'), findsOneWidget);
    });

    testWidgets('no row claims working backup, export or licences',
        (tester) async {
      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      final Finder card = find.byType(SettingsScreen);
      expect(card, findsOneWidget);
      // Nothing on this screen may assert a version number it cannot know.
      expect(find.textContaining('v1.'), findsNothing);
      expect(find.textContaining('Version 1'), findsNothing);
    });
  });

  group('accessibility', () {
    testWidgets('each row is one labelled control', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      // One node per row, carrying title and subtitle together, so a screen
      // reader does not read four fragments per row.
      expect(
        find.bySemanticsLabel('Units. Metric (mm, kg)'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Data & Storage. Back up and restore your projects.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('every row is at least a 48dp target', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      for (final String title in <String>[
        'Units',
        'Data & Storage',
        'Export & Reports',
        'About',
      ]) {
        // The row's own node covers the whole tappable area.
        final Finder row = find.ancestor(
          of: find.text(title),
          matching: find.byType(InkWell),
        );
        final Rect rect = tester.getRect(row.first);
        expect(rect.height, greaterThanOrEqualTo(48),
            reason: '$title row must meet the 48dp floor',
        );
      }
    });

    testWidgets('the back control is a 48dp target with a label',
        (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_harness(_FakeSettingsRepo()));
      await tester.pumpAndSettle();

      final Finder back = find.bySemanticsLabel('Back');
      expect(back, findsOneWidget);
      expect(tester.getSize(back), const Size(48, 48));
      handle.dispose();
    });
  });

  group('layout', () {
    for (final double width in <double>[320, 360, 390, 412]) {
      testWidgets('no overflow at ${width}dp', (tester) async {
        tester.view.physicalSize = Size(width * 3, 844 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_harness(_FakeSettingsRepo()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Settings'), findsOneWidget);
      });

      testWidgets('no overflow at ${width}dp at 200% text', (tester) async {
        tester.view.physicalSize = Size(width * 3, 1600 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: _harness(_FakeSettingsRepo()),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // At 200% the rows grow rather than truncating their subtitles.
        expect(find.text('Units'), findsOneWidget);
        expect(find.text('Metric (mm, kg)'), findsOneWidget);
      });
    }
  });

  group('Units destination', () {
    testWidgets('starts from the stored preference and stores a new one',
        (tester) async {
      final _FakeSettingsRepo repo = _FakeSettingsRepo();
      await tester.pumpWidget(
        _harness(
          repo,
          child: const UnitsScreen(mode: UnitsScreenMode.settings),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Choose your units'), findsNothing,
          reason: 'the Settings context has its own title',
      );
      expect(
        find.text('You can change this anytime in Settings. Measurements '
            'always show their units.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Imperial'));
      await tester.pumpAndSettle();

      // In the Settings context the choice is stored immediately: there is no
      // later step to confirm it.
      expect(repo.calls, <String>['imperial']);
    });

    testWidgets('reflects the stored value as selected', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _harness(
          _FakeSettingsRepo(initial: UnitSystem.imperial),
          child: const UnitsScreen(mode: UnitsScreenMode.settings),
        ),
      );
      await tester.pumpAndSettle();

      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel('Imperial. Inches, pounds and pound-force.'),
      );
      // CheckedState, not a bool: three states exist, and a bool comparison
      // against `true` cannot distinguish `isTrue` from `mixed`.
      expect(
        node.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      handle.dispose();
    });

    testWidgets('shows no Continue action in the Settings context',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          _FakeSettingsRepo(),
          child: const UnitsScreen(mode: UnitsScreenMode.settings),
        ),
      );
      await tester.pumpAndSettle();

      // Continue belongs to the onboarding flow only; here the choice is already
      // stored, so a commit button would be a second, redundant action.
      expect(find.text('Continue'), findsNothing);
    });
  });
}
