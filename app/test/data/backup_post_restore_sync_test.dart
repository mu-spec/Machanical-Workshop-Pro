/// After a restore, every surface that reads the database reflects the restored
/// data — without a restart.
///
/// This is the "post-restore sync" requirement, tested against a real database
/// and the real providers: the Projects dashboard list, Home's recent projects,
/// global search, the Units preference and the onboarding answer are all
/// derived from the same streams, so a restore that replaced rows correctly
/// should update all of them. A restore that wrote rows but left a provider
/// showing stale data would fail here.
library;

import 'dart:async' show StreamSubscription;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/database/tables.dart' show kAppSettingsRowId;
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/backup_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';

class _Gateway implements BackupFileGateway {
  Uint8List? importBytes;
  final Map<String, Uint8List> files = <String, Uint8List>{};

  @override
  Future<String> exportBackup({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    files[suggestedName] = bytes;
    return suggestedName;
  }

  @override
  Future<PickedBackupFile?> importBackup() async {
    final Uint8List? b = importBytes;
    return b == null ? null : PickedBackupFile(bytes: b, name: 'backup.mwp');
  }

  @override
  Future<void> writeRecoverySnapshot({
    required Uint8List bytes,
    required String filename,
  }) async {
    files[filename] = bytes;
  }

  @override
  Future<Uint8List> readRecoverySnapshot(String filename) async =>
      files[filename]!;

  @override
  Future<bool> hasRecoverySnapshot(String filename) async =>
      files.containsKey(filename);

  @override
  Future<void> pruneRecoverySnapshots({required String keepFilename}) async {}
}

/// Drains microtasks and a few event-loop turns so Drift's stream queries and
/// Riverpod's dependents settle. A `StreamProvider` re-emits asynchronously
/// after the write, so a single await is not enough.
/// Keeps an autoDispose provider alive for the duration of the test, exactly as
/// a mounted widget would. Without this a bare `read` disposes the provider and
/// returns AsyncLoading forever — the stream is never kept.
final List<ProviderSubscription<Object?>> _pins = <ProviderSubscription<Object?>>[];

void _pin(ProviderContainer c, ProviderListenable<Object?> p) {
  _pins.add(c.listen(p, (Object? previous, Object? next) {}));
}

Future<T> _settle<T>(ProviderContainer c, ProviderListenable<T> p) async {
  // Drift's stream queries resolve on a later event-loop turn, and the derived
  // providers recompute after that. Poll until the value has landed rather than
  // assuming one delay is enough.
  for (int i = 0; i < 200; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final T v = c.read(p);
    if (v is AsyncValue && v.isLoading) continue;
    if (v is AsyncValue && v.hasError) return v;
    if (i < 3) continue;
    // One extra turn so a re-emit caused by the write has also landed.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return c.read(p);
  }
  return c.read(p);
}

void main() {
  late AppDatabase db;
  late _Gateway files;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customSelect('SELECT 1').get();
    files = _Gateway();
    container = ProviderContainer(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
        backupFileGatewayProvider.overrideWithValue(files),
      ],
    );
  });

  tearDown(() async {
    for (final ProviderSubscription<Object?> sub in _pins) {
      sub.close();
    }
    _pins.clear();
    container.dispose();
    await db.close();
  });

  Future<void> seed({
    required String id,
    required String name,
  }) {
    return db.into(db.projects).insert(
          ProjectsCompanion.insert(
            id: id,
            name: name,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ),
        );
  }

  test('a restore updates the dashboard, Home, search, units and onboarding',
      () async {
    // Before: an imperial, onboarded user with one old project.
    await seed(id: 'old', name: 'Old project');
    await db.into(db.appSettings).insert(
          AppSettingsCompanion.insert(
            id: kAppSettingsRowId,
            unitSystem: 'imperial',
            onboardingCompleted: const Value<bool>(true),
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ),
        );

    // Warm the providers so their streams are live before the restore. The
    // autoDispose ones are pinned first: reading one without a listener
    // disposes it at the end of the frame and it would never emit.
    _pin(container, projectListProvider);
    _pin(container, recentProjectsProvider);
    _pin(container, allProjectsForSearchProvider);
    await _settle(container, projectListProvider);
    await _settle(container, recentProjectsProvider);
    await _settle(container, allProjectsForSearchProvider);
    await _settle(container, appSettingsProvider);

    expect(container.read(unitSystemProvider), UnitSystem.imperial);
    expect(container.read(onboardingCompletedProvider), isTrue);

    // The backup being restored holds a different project set (two live, one
    // deleted), metric units, and onboarding *not* completed.
    files.importBytes = Uint8List.fromList(
      BackupFormat.encode(
        BackupFormat.build(
          projects: <BackupProject>[
            BackupProject(
              id: 'new-1',
              name: 'Restored bracket',
              createdAt: DateTime.utc(2026, 4, 1),
              updatedAt: DateTime.utc(2026, 4, 2),
            ),
            BackupProject(
              id: 'new-2',
              name: 'Restored housing',
              createdAt: DateTime.utc(2026, 4, 1),
              updatedAt: DateTime.utc(2026, 4, 3),
            ),
            BackupProject(
              id: 'new-3',
              name: 'Restored deleted',
              createdAt: DateTime.utc(2026, 4, 1),
              updatedAt: DateTime.utc(2026, 4, 4),
              deletedAt: DateTime.utc(2026, 4, 5),
            ),
          ],
          settings: BackupSettings(
            unitSystem: 'metric',
            onboardingCompleted: false,
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 2),
          ),
          createdAt: DateTime.utc(2026, 6, 1),
        ),
      ).codeUnits,
    );

    final BackupRepository repo = container.read(backupRepositoryProvider);
    final ValidatedBackup? backup = await repo.pickAndValidateBackup();
    await repo.restore(backup!);

    // ── Projects dashboard list ──────────────────────────────────────────────
    final AsyncValue<List<Project>> list =
        await _settle(container, projectListProvider);
    expect(
      list.valueOrNull!.map((Project p) => p.name).toSet(),
      <String>{'Restored bracket', 'Restored housing'},
    );

    // ── Home recent projects ────────────────────────────────────────────────
    final AsyncValue<List<Project>> recent =
        await _settle(container, recentProjectsProvider);
    expect(recent.valueOrNull, hasLength(2));
    expect(
      recent.valueOrNull!.map((Project p) => p.id).toSet(),
      <String>{'new-1', 'new-2'},
    );

    // ── Global search index ─────────────────────────────────────────────────
    final AsyncValue<List<Project>> forSearch =
        await _settle(container, allProjectsForSearchProvider);
    expect(
      forSearch.valueOrNull!.map((Project p) => p.name).toSet(),
      <String>{'Restored bracket', 'Restored housing'},
    );

    // ── Settings / measurement preference ───────────────────────────────────
    final AsyncValue<AppSettingsSnapshot> settings =
        await _settle(container, appSettingsProvider);
    expect(settings.valueOrNull!.unitSystem, UnitSystem.metric);
    expect(container.read(unitSystemProvider), UnitSystem.metric);

    // ── Onboarding answer ───────────────────────────────────────────────────
    expect(settings.valueOrNull!.onboardingCompleted, isFalse);
    expect(container.read(onboardingCompletedProvider), isFalse);
  });

  test('a restore that removes the settings row falls back to defaults',
      () async {
    await db.into(db.appSettings).insert(
          AppSettingsCompanion.insert(
            id: kAppSettingsRowId,
            unitSystem: 'imperial',
            onboardingCompleted: const Value<bool>(true),
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ),
        );
    await _settle(container, appSettingsProvider);
    expect(container.read(unitSystemProvider), UnitSystem.imperial);

    files.importBytes = Uint8List.fromList(
      BackupFormat.encode(
        BackupFormat.build(
          projects: const <BackupProject>[],
          settings: null,
          createdAt: DateTime.utc(2026, 6, 1),
        ),
      ).codeUnits,
    );
    final BackupRepository repo = container.read(backupRepositoryProvider);
    final ValidatedBackup? backup = await repo.pickAndValidateBackup();
    await repo.restore(backup!);

    final AsyncValue<AppSettingsSnapshot> settings =
        await _settle(container, appSettingsProvider);
    // A missing row reads as the documented initial snapshot: fallback units
    // and onboarding not completed — never a fabricated "completed".
    expect(settings.valueOrNull!.unitSystem, UnitSystem.fallback);
    expect(container.read(unitSystemProvider), UnitSystem.fallback);
    expect(container.read(onboardingCompletedProvider), isFalse);
  });

  test('a restore is visible to a SettingsRepository watching the same data',
      () async {
    final SettingsRepository settingsRepo =
        container.read(settingsRepositoryProvider);
    final List<AppSettingsSnapshot> seen = <AppSettingsSnapshot>[];
    final StreamSubscription<AppSettingsSnapshot> sub =
        settingsRepo.watch().listen(seen.add);
    addTearDown(sub.cancel);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(seen.last.unitSystem, UnitSystem.fallback);

    files.importBytes = Uint8List.fromList(
      BackupFormat.encode(
        BackupFormat.build(
          projects: const <BackupProject>[],
          settings: BackupSettings(
            unitSystem: 'metric',
            onboardingCompleted: true,
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 2),
          ),
          createdAt: DateTime.utc(2026, 6, 1),
        ),
      ).codeUnits,
    );
    final BackupRepository repo = container.read(backupRepositoryProvider);
    final ValidatedBackup? backup = await repo.pickAndValidateBackup();
    await repo.restore(backup!);

    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(seen.last.unitSystem, UnitSystem.metric);
    expect(seen.last.onboardingCompleted, isTrue);
  });
}
