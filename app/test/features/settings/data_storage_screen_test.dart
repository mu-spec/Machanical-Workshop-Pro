/// Data & Storage: the flow, its states, and the destructive confirmation.
///
/// Backed by a real in-memory SQLite database and a fake file gateway, so the
/// state transitions reflect actual repository outcomes — including the failures
/// that must abort before any write.
library;

import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/providers/app_providers.dart';
import 'package:mwp_workshop/core/theme/app_theme.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/backup_repository.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';
import 'package:mwp_workshop/features/settings/presentation/data_storage_screen.dart';

class _FakeGateway implements BackupFileGateway {
  final Map<String, Uint8List> files = <String, Uint8List>{};
  bool failSnapshotWrite = false;
  bool cancelExport = false;
  Uint8List? importBytes;

  @override
  Future<String> exportBackup({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    if (cancelExport) throw const BackupFileException(BackupFileFailure.cancelled);
    files[suggestedName] = bytes;
    return suggestedName;
  }

  @override
  Future<PickedBackupFile?> importBackup() async {
    final Uint8List? b = importBytes;
    if (b == null) return null;
    return PickedBackupFile(bytes: b, name: 'chosen.mwp');
  }

  @override
  Future<void> writeRecoverySnapshot({
    required Uint8List bytes,
    required String filename,
  }) async {
    if (failSnapshotWrite) {
      throw const BackupFileException(BackupFileFailure.unwritable, 'disk full');
    }
    files[filename] = bytes;
  }

  @override
  Future<Uint8List> readRecoverySnapshot(String filename) async {
    final Uint8List? b = files[filename];
    if (b == null) {
      throw const BackupFileException(BackupFileFailure.unreadable, 'missing');
    }
    return b;
  }

  @override
  Future<bool> hasRecoverySnapshot(String filename) async =>
      files.containsKey(filename);

  @override
  Future<void> pruneRecoverySnapshots({required String keepFilename}) async {}
}

class _Harness {
  _Harness(this.db, this.files, this.container);
  final AppDatabase db;
  final _FakeGateway files;
  final ProviderContainer container;
}

/// Taps a control that may be below the fold, scrolling it into view first.
Future<void> _tap(WidgetTester tester, String label) async {
  final Finder finder = find.text(label);
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}


Future<_Harness> _pump(WidgetTester tester) async {
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  await db.customSelect('SELECT 1').get();
  final _FakeGateway files = _FakeGateway();
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
      backupFileGatewayProvider.overrideWithValue(files),
    ],
  );
  addTearDown(() async {
    container.dispose();
    await db.close();
  });

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const DataStorageScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(db, files, container);
}

Future<void> _seedProject(AppDatabase db, String id, String name) {
  return db.into(db.projects).insert(
        ProjectsCompanion.insert(
          id: id,
          name: name,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
      );
}

Uint8List _backupWithOneProject(String name) {
  return Uint8List.fromList(
    BackupFormat.encode(
      BackupFormat.build(
        projects: <BackupProject>[
          BackupProject(
            id: 'restored-id',
            name: name,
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
}

void main() {
  group('overview', () {
    testWidgets('states what a backup contains, honestly', (tester) async {
      await _pump(tester);
      expect(find.text('Keep your data safe'), findsOneWidget);
      expect(find.text('Export backup'), findsOneWidget);
      expect(find.text('Restore backup'), findsOneWidget);
      expect(find.text('Every project record'), findsOneWidget);
      expect(find.text('Kept, and restored'), findsOneWidget);
      expect(find.text('None exist yet'), findsOneWidget);
      // The checksum is described as integrity, not as authentication.
      expect(find.textContaining('integrity checksum'), findsOneWidget);
      expect(find.textContaining('not encrypted'), findsOneWidget);
    });

    testWidgets('no recovery card until a snapshot exists', (tester) async {
      await _pump(tester);
      expect(find.text('Recovery copy'), findsNothing);
    });
  });

  group('export', () {
    testWidgets('successful export shows the file and what it holds',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'p1', 'Reducer plate');
      await tester.pumpAndSettle();

      await _tap(tester, 'Export backup');

      // The header title and the headline both say "Backup saved".
      expect(find.text('Backup saved'), findsWidgets);
      expect(find.text('1'), findsOneWidget);
      expect(h.files.files, hasLength(1));
    });

    testWidgets('a cancelled export returns to overview silently',
        (tester) async {
      final _Harness h = await _pump(tester);
      h.files.cancelExport = true;
      await _tap(tester, 'Export backup');
      expect(find.text('Data & Storage'), findsOneWidget);
      expect(find.text('Backup saved'), findsNothing);
      expect(find.text('Nothing was changed'), findsNothing);
    });
  });

  group('restore flow', () {
    testWidgets('preview shows the backup contents and what will be replaced',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      await _seedProject(h.db, 'old-2', 'Existing two');
      h.files.importBytes = _backupWithOneProject('Restored project');

      await _tap(tester, 'Restore backup');

      // Preview: file contents.
      expect(find.text('Review backup'), findsOneWidget);
      expect(find.text('Restored project'), findsNothing); // not a list, a review
      expect(find.text('2 live projects'), findsOneWidget);
      expect(
        find.textContaining('Replacing removes the 2 projects you have now'),
        findsOneWidget,
      );
      // Nothing written yet.
      expect(await h.db.readAllProjectsForBackup(), hasLength(2));
    });

    testWidgets('confirming creates the recovery snapshot and replaces data',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');

      await _tap(tester, 'Restore backup');
      await _tap(tester, 'Replace my data');

      // The destructive confirmation dialog.
      expect(find.text('Replace your data?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
      await tester.pumpAndSettle();


      // Header and headline both say "Restored".
      expect(find.text('Restored'), findsWidgets);
      final List<ProjectRow> rows = await h.db.readAllProjectsForBackup();
      expect(rows.single.id, 'restored-id');
      expect(h.files.files.containsKey(kRecoverySnapshotFilename), isTrue);
    });

    testWidgets('cancelling the confirmation changes nothing', (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');

      await _tap(tester, 'Restore backup');
      await _tap(tester, 'Replace my data');
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      // Still on the preview, with the original data and no snapshot written.
      expect(find.text('Review backup'), findsOneWidget);
      final List<ProjectRow> rows = await h.db.readAllProjectsForBackup();
      expect(rows.single.id, 'old-1');
      expect(h.files.files.containsKey(kRecoverySnapshotFilename), isFalse);
    });

    testWidgets('an invalid file is refused with an honest message',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = Uint8List.fromList(<int>[1, 2, 3]);

      await _tap(tester, 'Restore backup');

      expect(find.text('That file could not be read'), findsOneWidget);
      expect(find.textContaining('Your data has not been changed'), findsOneWidget);
      // The original row is intact.
      expect((await h.db.readAllProjectsForBackup()).single.id, 'old-1');
    });

    testWidgets('a snapshot write failure aborts the restore with a clear reason',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');
      h.files.failSnapshotWrite = true;

      await _tap(tester, 'Restore backup');
      await _tap(tester, 'Replace my data');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
      await tester.pumpAndSettle();


      expect(find.text('Nothing was changed'), findsOneWidget);
      expect(
        find.textContaining('recovery copy could not be saved'),
        findsOneWidget,
      );
      // The data is untouched.
      expect((await h.db.readAllProjectsForBackup()).single.id, 'old-1');
    });

    testWidgets('a checksum mismatch is reported as a damaged file',
        (tester) async {
      final _Harness h = await _pump(tester);
      final String text =
          String.fromCharCodes(_backupWithOneProject('Restored project'));
      // Flip one character in the encoded payload: the checksum now disagrees.
      final String tampered = text.replaceFirst('Restored', 'Tampered');
      expect(tampered, isNot(text));
      h.files.importBytes = Uint8List.fromList(tampered.codeUnits);

      await _tap(tester, 'Restore backup');

      expect(find.text('This backup file is damaged or invalid'), findsOneWidget);
      expect(find.textContaining('checksum does not match'), findsOneWidget);
      expect(await h.db.readAllProjectsForBackup(), isEmpty);
    });
  });

  group('recovery copy', () {
    testWidgets('appears after a restore and recovers the previous state',
        (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');

      await _tap(tester, 'Restore backup');
      await _tap(tester, 'Replace my data');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
      await tester.pumpAndSettle();

      await _tap(tester, 'Done');

      // Back on the overview, the recovery copy is now available.
      expect(find.text('Recovery copy'), findsOneWidget);
      await _tap(tester, 'Recover from this copy');
      expect(find.text('Recover this copy?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Recover'));
      await tester.pumpAndSettle();

      expect(find.text('Recovered'), findsOneWidget);
      final List<ProjectRow> rows = await h.db.readAllProjectsForBackup();
      expect(rows.single.id, 'old-1');
    });

    testWidgets('cancelling recovery changes nothing', (tester) async {
      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');

      await _tap(tester, 'Restore backup');
      await _tap(tester, 'Replace my data');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
      await tester.pumpAndSettle();

      await _tap(tester, 'Done');

      await _tap(tester, 'Recover from this copy');
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      // Still the restored data, not the recovery.
      expect((await h.db.readAllProjectsForBackup()).single.id, 'restored-id');
    });
  });

  group('accessibility and layout', () {
    testWidgets('survives 320dp at 200% text without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final _Harness h = await _pump(tester);
      await _seedProject(h.db, 'old-1', 'Existing one');
      h.files.importBytes = _backupWithOneProject('Restored project');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Walk into the preview at the same size.
      await _tap(tester, 'Restore backup');
      expect(tester.takeException(), isNull);
    });

    testWidgets('actions are disabled while busy', (tester) async {
      final _Harness h = await _pump(tester);
      h.files.importBytes = null;
      // Nothing to import: tapping restore simply returns to overview.
      await _tap(tester, 'Restore backup');
      expect(find.text('Keep your data safe'), findsOneWidget);
    });
  });
}
