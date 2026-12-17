// Batch 5 preview capture — real widget renders of the new screens and states.
//
// Lives outside `test/` on purpose (same as the Batch 4 harness): `flutter test`
// only walks `test/`, so this never runs in CI. Run it to regenerate the images
// in the Batch 5 completion report:
//
//   flutter test tool/preview/batch5_previews.dart --update-goldens
//
// It uses the real fonts, real icons, real artwork, a real in-memory SQLite
// database and a fake file gateway, so the captures are the screens as built —
// not mockups.
import '../../test/support/project_metadata_fake.dart';

import '../../test/support/workshop_profile_fake.dart';

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
// ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/data/repositories/settings_repository.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/library/presentation/library_screen.dart';
import 'package:mwp_workshop/features/search/presentation/global_search_screen.dart';
import 'package:mwp_workshop/features/settings/domain/unit_system.dart';
import 'package:mwp_workshop/features/settings/presentation/data_storage_screen.dart';

class _ProjectRepo with ProjectMetadataFake, ListProjectMetadataFake implements ProjectRepository {
  _ProjectRepo(List<Project> projects) : _projects = List<Project>.of(projects);
  final List<Project> _projects;

  @override
  List<Project> get fakeProjectList => _projects;

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) =>
      fakeProjectStream();
  @override
  Stream<List<Project>> watchRecent({int limit = 5}) =>
      fakeProjectStream().map((rows) => rows.take(limit).toList());
  @override
  Stream<int> watchCount() => fakeProjectStream().map((rows) => rows.length);
  @override
  Stream<Project?> watchById(String id) => fakeProjectStream().map(
        (rows) => rows.where((Project p) => p.id == id).firstOrNull,
      );
  @override
  Future<Project> create(String name) => throw UnimplementedError();
  @override
  Future<void> rename(String id, String name) => throw UnimplementedError();
  @override
  Future<void> softDelete(String id) => throw UnimplementedError();
}

class _SettingsRepo with WorkshopProfileFake implements SettingsRepository {
  _SettingsRepo(this._s);
  AppSettingsSnapshot _s;
  @override
  Stream<AppSettingsSnapshot> watch() async* {
    yield _s;
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    _s = _s.copyWith(unitSystem: system);
  }

  @override
  Future<void> completeOnboarding() async {
    _s = _s.copyWith(onboardingCompleted: true);
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    _s = _s.copyWith(unitSystem: system, onboardingCompleted: true);
  }
}

/// A gateway that always cancels, so the preview walk never writes a file.
class _PreviewGateway implements BackupFileGateway {
  final Map<String, Uint8List> files = <String, Uint8List>{};
  Uint8List? importBytes;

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
    return b == null
        ? null
        : PickedBackupFile(bytes: b, name: 'workshop-backup.mwp');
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

final GlobalKey _key = GlobalKey();

Future<void> _shot(WidgetTester tester, String path) async {
  await tester.pumpAndSettle();
  await expectLater(find.byKey(_key), matchesGoldenFile(path));
}

Widget _app(Widget child, {double textScale = 1}) {
  return RepaintBoundary(
    key: _key,
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: child,
      ),
    ),
  );
}

Future<void> _loadFonts() async {
  final FontLoader loader = FontLoader('Manrope');
  for (final String weight in <String>['400', '500', '600', '700', '800']) {
    loader.addFont(
      File('assets/fonts/Manrope-$weight.ttf')
          .readAsBytes()
          .then((Uint8List b) => ByteData.view(b.buffer)),
    );
  }
  await loader.load();

  final FontLoader icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes().then((Uint8List b) => ByteData.view(b.buffer)),
    );
  await icons.load();
}

Future<void> _precache(WidgetTester tester, List<String> assets) async {
  final BuildContext element = tester.element(find.byType(MaterialApp).first);
  await tester.runAsync(() async {
    for (final String name in assets) {
      await precacheImage(AssetImage(name), element);
    }
  });
  await tester.pumpAndSettle();
}

const String _out = '/home/user/docs/phase-01/batch-5-previews';

void main() {
  setUpAll(_loadFonts);

  testWidgets('batch 5 previews', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final List<Project> projects = <Project>[
      Project(
        id: 'a',
        name: 'Reducer plate',
        createdAt: DateTime.utc(2026, 3, 1),
        updatedAt: DateTime.utc(2026, 3, 9),
      ),
      Project(
        id: 'b',
        name: 'Reducer housing',
        createdAt: DateTime.utc(2026, 3, 2),
        updatedAt: DateTime.utc(2026, 3, 8),
      ),
      Project(
        id: 'c',
        name: 'Bracket jig',
        createdAt: DateTime.utc(2026, 3, 3),
        updatedAt: DateTime.utc(2026, 3, 7),
      ),
    ];

    final _PreviewGateway gateway = _PreviewGateway();

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        projectRepositoryProvider.overrideWithValue(_ProjectRepo(projects)),
        settingsRepositoryProvider.overrideWithValue(
          _SettingsRepo(
            const AppSettingsSnapshot(
              unitSystem: UnitSystem.metric,
              onboardingCompleted: true,
            ),
          ),
        ),
        backupFileGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(container.dispose);

    // ── 1. Search: grouped results for a real query ─────────────────────────
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(
          const GlobalSearchScreen(
            key: ValueKey<String>('s1'),
            initialQuery: 'reducer',
          ),
        ),
      ),
    );
    await _shot(tester, '$_out/01-search-results.png');

    // ── 2. Search: the honest Parts state ──────────────────────────────────
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const GlobalSearchScreen(key: ValueKey<String>('s2'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parts'));
    await _shot(tester, '$_out/02-search-parts-honest.png');

    // ── 3. Search: empty-query state ───────────────────────────────────────
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const GlobalSearchScreen(key: ValueKey<String>('s3'))),
      ),
    );
    await _shot(tester, '$_out/03-search-empty-query.png');

    // ── 4. Library: the foundation ─────────────────────────────────────────
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const LibraryScreen(key: ValueKey<String>('lib1'))),
      ),
    );
    await _precache(tester, <String>[
      'assets/images/tools/part-identifier.webp',
      'assets/images/tools/materials-library.webp',
      'assets/images/tools/exploded-assembly.webp',
      'assets/images/tools/engineering-calculator.webp',
    ]);
    await _shot(tester, '$_out/04-library.png');

    // ── 5. Library: a category destination ────────────────────────────────
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(
          const LibraryCategoryScreen(
            key: ValueKey<String>('lib2'),
            categoryId: 'parts',
          ),
        ),
      ),
    );
    await _precache(
      tester,
      <String>['assets/images/tools/part-identifier.webp'],
    );
    await _shot(tester, '$_out/05-library-category.png');

    // ── 6–9. Data & Storage: real database, real flow ──────────────────────
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customSelect('SELECT 1').get();
    addTearDown(db.close);
    await db.into(db.projects).insert(
          ProjectsCompanion.insert(
            id: 'old',
            name: 'Existing project',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ),
        );

    // A second container with the database overridden, so the screen talks to a
    // real store (the first container has no database and would throw).
    final ProviderContainer dataContainer = ProviderContainer(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
        backupFileGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(dataContainer.dispose);

    final Uint8List valid = Uint8List.fromList(
      BackupFormat.encode(
        BackupFormat.build(
          projects: <BackupProject>[
            BackupProject(
              id: 'r1',
              name: 'Restored bracket',
              createdAt: DateTime.utc(2026, 3, 1),
              updatedAt: DateTime.utc(2026, 3, 2),
            ),
            BackupProject(
              id: 'r2',
              name: 'Restored housing',
              createdAt: DateTime.utc(2026, 3, 1),
              updatedAt: DateTime.utc(2026, 3, 2),
            ),
          ],
          settings: BackupSettings(
            unitSystem: 'metric',
            onboardingCompleted: true,
            createdAt: DateTime.utc(2026, 3, 1),
            updatedAt: DateTime.utc(2026, 3, 2),
          ),
          createdAt: DateTime.utc(2026, 6, 1),
        ),
      ).codeUnits,
    );

    // 6. Overview.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: dataContainer,
        child: _app(const DataStorageScreen(key: ValueKey<String>('ds1'))),
      ),
    );
    await tester.pumpAndSettle();
    await _shot(tester, '$_out/06-data-storage-overview.png');

    // 7. Restore preview — the real screen after a real validated file.
    gateway.importBytes = valid;
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await _shot(tester, '$_out/07-restore-preview.png');

    // 8. The destructive confirmation dialog.
    await tester.tap(find.text('Replace my data'));
    await tester.pumpAndSettle();
    await _shot(tester, '$_out/08-restore-confirm.png');
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // 9. Restore done — confirm for real against the in-memory database.
    await tester.tap(find.text('Replace my data'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
    await tester.pumpAndSettle();
    await _shot(tester, '$_out/09-restore-done.png');

    // 10. A rejected file — tampered checksum. A fresh container, so the
    // controller starts at the overview rather than on the previous flow's
    // completed state (autoDispose disposal is deferred past this frame).
    final ProviderContainer rejectContainer = ProviderContainer(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
        backupFileGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(rejectContainer.dispose);
    gateway.importBytes = Uint8List.fromList(
      String.fromCharCodes(valid)
          .replaceFirst('Restored', 'Tampered')
          .codeUnits,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: rejectContainer,
        child: _app(const DataStorageScreen(key: ValueKey<String>('ds2'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await _shot(tester, '$_out/10-restore-rejected.png');

    // Tear the tree down and drain, so the binding's pending-timer invariant is
    // satisfied at the end of the capture run. This harness never runs in CI.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
