/// Settings persistence against a real SQLite database.
///
/// These cover the authorisation's explicit requirements: fresh-install defaults,
/// settings initialisation, persistent Metric and Imperial selection, onboarding
/// completion persistence, and "repeated launches do not overwrite saved
/// preferences". Each test reopens the database through a new connection to
/// simulate a restart, because an assertion made against the same live connection
/// proves nothing about what survived.
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';

/// Polls until [predicate] holds for the last value seen, or fails after a bound.
///
/// Drift emits query results asynchronously, so "did the stream re-emit?" has to
/// be observed rather than assumed. A bounded wait keeps a genuine failure a
/// failure instead of a hang.
Future<void> _until(
  List<AppSettingsSnapshot> seen,
  bool Function(AppSettingsSnapshot) predicate, {
  Duration limit = const Duration(seconds: 5),
}) async {
  final DateTime deadline = DateTime.now().add(limit);
  while (DateTime.now().isBefore(deadline)) {
    if (seen.isNotEmpty && predicate(seen.last)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('stream never emitted a snapshot matching the expectation');
}

AppDatabase _open(String path) =>
    AppDatabase.forTesting(NativeDatabase(File(path)));

void main() {
  late Directory temp;
  late String path;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('mwp_settings_');
    path = '${temp.path}/mwp_workshop.sqlite';
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  group('fresh install', () {
    test('reads the documented defaults before anything is written', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      final AppSettingsSnapshot snapshot = await repo.watch().first;
      expect(
        snapshot.unitSystem,
        UnitSystem.metric,
        reason: 'metric is the documented default',
      );
      expect(snapshot.onboardingCompleted, isFalse);
    });

    test('no row exists until the user changes something', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);

      await DriftSettingsRepository(db).watch().first;
      expect(
        await db.watchSettingsRow().first,
        isNull,
        reason: 'a read must never write',
      );
    });
  });

  group('persistence across a restart', () {
    test('an Imperial choice survives reopening the database', () async {
      final AppDatabase first = _open(path);
      await DriftSettingsRepository(first).setUnitSystem(UnitSystem.imperial);
      await first.close();

      final AppDatabase second = _open(path);
      addTearDown(second.close);
      final AppSettingsSnapshot snapshot =
          await DriftSettingsRepository(second).watch().first;
      expect(snapshot.unitSystem, UnitSystem.imperial);
    });

    test('a Metric choice survives reopening the database', () async {
      final AppDatabase first = _open(path);
      final DriftSettingsRepository repo = DriftSettingsRepository(first);
      await repo.setUnitSystem(UnitSystem.imperial);
      await repo.setUnitSystem(UnitSystem.metric);
      await first.close();

      final AppDatabase second = _open(path);
      addTearDown(second.close);
      expect(
        (await DriftSettingsRepository(second).watch().first).unitSystem,
        UnitSystem.metric,
      );
    });

    test('several launches do not overwrite a saved preference', () async {
      final AppDatabase first = _open(path);
      await DriftSettingsRepository(first).setUnitSystem(UnitSystem.imperial);
      await first.close();

      // Five open/read/close cycles, the way a user relaunches an app. If any
      // read path wrote a default, this is where it would show.
      for (int launch = 0; launch < 5; launch++) {
        final AppDatabase db = _open(path);
        final SettingsRepository repo = DriftSettingsRepository(db);
        expect(
          (await repo.watch().first).unitSystem,
          UnitSystem.imperial,
          reason: 'launch ${launch + 1} must not reset the preference',
        );
        await db.close();
      }
    });

    test('onboarding completion survives a restart', () async {
      final AppDatabase first = _open(path);
      await DriftSettingsRepository(first).completeOnboarding();
      await first.close();

      final AppDatabase second = _open(path);
      addTearDown(second.close);
      expect(
        (await DriftSettingsRepository(second).watch().first)
            .onboardingCompleted,
        isTrue,
      );
    });
  });

  group('interaction between the two preferences', () {
    test('skipping onboarding preserves an existing Imperial choice', () async {
      // The stated requirement: Skip preserves any already stored unit
      // preference. This is the case that a careless "write defaults on
      // completion" would break.
      final AppDatabase first = _open(path);
      final DriftSettingsRepository repo = DriftSettingsRepository(first);
      await repo.setUnitSystem(UnitSystem.imperial);
      await repo.completeOnboarding();
      await first.close();

      final AppDatabase second = _open(path);
      addTearDown(second.close);
      final AppSettingsSnapshot snapshot =
          await DriftSettingsRepository(second).watch().first;
      expect(snapshot.unitSystem, UnitSystem.imperial);
      expect(snapshot.onboardingCompleted, isTrue);
    });

    test('completing with a unit sets both at once', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      await repo.completeOnboardingWithUnit(UnitSystem.imperial);
      final AppSettingsSnapshot snapshot = await repo.watch().first;
      expect(snapshot.unitSystem, UnitSystem.imperial);
      expect(
        snapshot.onboardingCompleted,
        isTrue,
        reason: 'one statement, so the two can never disagree',
      );
    });

    test('completing with a unit after completion updates the unit', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      await repo.completeOnboardingWithUnit(UnitSystem.metric);
      await repo.completeOnboardingWithUnit(UnitSystem.imperial);
      final AppSettingsSnapshot snapshot = await repo.watch().first;
      expect(snapshot.unitSystem, UnitSystem.imperial);
      expect(snapshot.onboardingCompleted, isTrue);
    });

    test('setting a unit after completion keeps completion', () async {
      // The Settings path: the user already finished onboarding and changes their
      // mind later. Completion must not be cleared, or onboarding would reappear.
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      await repo.completeOnboardingWithUnit(UnitSystem.metric);
      await repo.setUnitSystem(UnitSystem.imperial);
      final AppSettingsSnapshot snapshot = await repo.watch().first;
      expect(snapshot.unitSystem, UnitSystem.imperial);
      expect(
        snapshot.onboardingCompleted,
        isTrue,
        reason: 'changing units in Settings must not re-trigger onboarding',
      );
    });

    test('exactly one settings row is ever created', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      await repo.setUnitSystem(UnitSystem.imperial);
      await repo.completeOnboarding();
      await repo.setUnitSystem(UnitSystem.metric);
      await repo.completeOnboardingWithUnit(UnitSystem.imperial);

      final List<QueryRow> rows =
          await db.customSelect('SELECT * FROM app_settings').get();
      expect(rows, hasLength(1));
    });
  });

  group('the live stream', () {
    test('emits again when the preference changes', () async {
      final AppDatabase db = _open(path);
      addTearDown(db.close);
      final DriftSettingsRepository repo = DriftSettingsRepository(db);

      final List<AppSettingsSnapshot> seen = <AppSettingsSnapshot>[];
      final sub = repo.watch().listen(seen.add);

      // Wait for each value rather than sleeping: this is a real database stream,
      // and a fixed delay is a race that passes on a fast machine and fails on a
      // loaded CI runner.
      await _until(seen, (AppSettingsSnapshot s) => s.unitSystem == UnitSystem.metric);
      // The pre-change value must have arrived before the write, so `seen.first`
      // below really is the state the user had before touching anything.
      expect(
        seen.map((AppSettingsSnapshot s) => s.unitSystem).toList(),
        isNotEmpty,
      );

      await repo.setUnitSystem(UnitSystem.imperial);
      await _until(
        seen,
        (AppSettingsSnapshot s) => s.unitSystem == UnitSystem.imperial,
      );
      await repo.completeOnboarding();
      await _until(seen, (AppSettingsSnapshot s) => s.onboardingCompleted);

      await sub.cancel();
      expect(seen.first.unitSystem, UnitSystem.metric);
      expect(seen.last.unitSystem, UnitSystem.imperial);
      expect(seen.last.onboardingCompleted, isTrue);
      expect(
        seen.length,
        greaterThan(1),
        reason: 'two screens watch this; it must not be a one-shot value',
      );
    });
  });

  group('UnitSystem', () {
    test('round-trips through its storage value', () {
      for (final UnitSystem system in UnitSystem.values) {
        expect(UnitSystem.fromStorage(system.storageValue), system);
      }
    });

    test('an unknown stored value falls back rather than throwing', () {
      // A row written by a future version must not crash the app on launch.
      expect(UnitSystem.fromStorage('furlongs'), UnitSystem.fallback);
      expect(UnitSystem.fromStorage(null), UnitSystem.fallback);
      expect(UnitSystem.fromStorage(''), UnitSystem.fallback);
    });

    test('the default is metric, stated explicitly', () {
      expect(UnitSystem.fallback, UnitSystem.metric);
      expect(UnitSystem.metric.storageValue, 'metric');
      expect(UnitSystem.imperial.storageValue, 'imperial');
    });

    test('each system carries the approved copy', () {
      expect(UnitSystem.metric.label, 'Metric (SI)');
      expect(UnitSystem.metric.chips, <String>['mm', 'kg', 'N']);
      expect(UnitSystem.imperial.label, 'Imperial');
      expect(UnitSystem.imperial.chips, <String>['in', 'lb', 'lbf']);
    });
  });
}
