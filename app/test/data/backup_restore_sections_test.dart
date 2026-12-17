/// Backup v2 sections end-to-end against real SQLite: favourites survive
/// export → restore, and a v1 file never wipes them.
///
/// What is real: the database (in-memory SQLite through the app's own
/// `AppDatabase`), the format writer/parser, the repository's serial queue,
/// snapshot verification and the single replacement transaction.
/// What is simulated: only the file gateway (in-memory bytes).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/backup_repository.dart';
import 'package:mwp_workshop/data/repositories/catalog_repository.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

class _FakeGateway implements BackupFileGateway {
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
  Future<PickedBackupFile?> importBackup() async => null;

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
  Future<void> pruneRecoverySnapshots({required String keepFilename}) async {
    // Nothing to prune in these tests — one snapshot at most.
  }
}

/// Strips the Phase 02 and Phase 03 sections and rewrites a document into
/// the exact Phase 01 shape (format 1 / schema 2 / neither era's counts),
/// re-signing it with the same canonical-JSON + SHA-256 rule the writer uses.
Uint8List _asV1File(Map<String, Object?> built) {
  final Map<String, Object?> contents =
      Map<String, Object?>.from(built['contents'] as Map<String, Object?>)
        ..remove('savedParts')
        ..remove('projectParts')
        ..remove('calculationHistory')
        ..remove('calcPresets')
        ..remove('customFormulas')
        ..remove('materialLinks')
        // …and every phase after v2 — a genuine v1 file never carried them
        // (Phase 04–07 sections and counts).
        ..remove('fabricationDesigns')
        ..remove('cutJobs')
        ..remove('cutPlans')
        ..remove('stockItems')
        ..remove('stockMovements')
        ..remove('customers')
        ..remove('quotations')
        ..remove('quoteLines')
        ..remove('invoices')
        ..remove('projectServiceLinks')
        ..remove('machines')
        ..remove('investigations')
        ..remove('inspections')
        ..remove('serviceRecords')
        ..remove('maintenanceSchedules')
        ..remove('modelDocuments')
        ..remove('drawingDocuments')
        ..remove('drawingAnnotations')
        ..remove('nestingJobs')
        ..remove('nestingPlans')
        ..remove('mechanicalAssemblies');
  final Map<String, Object?> manifest =
      Map<String, Object?>.from(built['manifest'] as Map<String, Object?>)
        ..remove('savedPartCount')
        ..remove('associationCount')
        ..remove('calculationCount')
        ..remove('presetCount')
        ..remove('formulaCount')
        ..remove('materialLinkCount')
        ..remove('fabricationDesignCount')
        ..remove('cutJobCount')
        ..remove('cutPlanCount')
        ..remove('stockItemCount')
        ..remove('stockMovementCount')
        ..remove('customerCount')
        ..remove('quotationCount')
        ..remove('quoteLineCount')
        ..remove('invoiceCount')
        ..remove('serviceLinkCount')
        ..remove('machineCount')
        ..remove('investigationCount')
        ..remove('inspectionCount')
        ..remove('serviceRecordCount')
        ..remove('scheduleCount')
        ..remove('modelDocumentCount')
        ..remove('drawingDocumentCount')
        ..remove('drawingAnnotationCount')
        ..remove('nestingJobCount')
        ..remove('nestingPlanCount')
        ..remove('mechanicalAssemblyCount');
  final Map<String, Object?> unsigned = Map<String, Object?>.from(built)
    ..remove('checksum')
    ..['formatVersion'] = 1
    ..['schemaVersion'] = kBackupLegacyV1SchemaVersion
    ..['manifest'] = manifest
    ..['contents'] = contents;
  final String canonical = BackupFormat.canonicalJson(unsigned);
  final String sum = sha256.convert(utf8.encode(canonical)).toString();
  return Uint8List.fromList(
    utf8.encode(
      BackupFormat.canonicalJson(
        <String, Object?>{...unsigned, 'checksum': sum},
      ),
    ),
  );
}

Future<void> _seedFavourite(AppDatabase db) async {
  final CatalogImportOutcome imported =
      await CatalogRepository(db).ensureImported();
  expect(imported.isSuccess, isTrue, reason: imported.error);

  await db.into(db.projects).insert(
        ProjectsCompanion.insert(
          id: 'p-1',
          name: 'Pump rebuild',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
  await db.insertSavedPart(
    SavedPartsCompanion.insert(
      id: 'sp-1',
      partId: 'brg-6204-2rs',
      designation: '6204-2RS',
      family: 'bearing',
      description: 'Deep groove ball bearing, contact seals',
      catalogueVersion: 1,
      specSnapshotJson: '{"designation":"6204-2RS","boreM":0.02}',
      createdAt: DateTime.utc(2026, 1, 2),
      updatedAt: DateTime.utc(2026, 1, 2),
    ),
  );
  await db.attachSavedPartToProject(
    projectId: 'p-1',
    savedPartId: 'sp-1',
    now: DateTime.utc(2026, 1, 2, 12),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late _FakeGateway files;
  late BackupRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    files = _FakeGateway();
    repo = BackupRepository(db, files);
  });

  tearDown(() async {
    await db.close();
  });

  test('export includes favourites with their snapshot; restore writes them back',
      () async {
    await _seedFavourite(db);

    final ({Uint8List bytes, BackupSummary summary}) built =
        await repo.buildBackup();
    expect(built.summary.savedPartCount, 1);
    expect(built.summary.savedPartsSectionPresent, isTrue);

    final ValidatedBackup validated = repo.validate(built.bytes);
    expect(validated.parsed.savedParts, hasLength(1));
    expect(validated.parsed.projectParts, hasLength(1));
    expect(
      validated.parsed.savedParts!.single.snapshotJson,
      '{"designation":"6204-2RS","boreM":0.02}',
      reason: 'the snapshot must round-trip byte-identical',
    );
    expect(validated.summary.savedPartCount, 1);

    // Wipe the favourite, then restore: it comes back, association intact.
    await db.deleteSavedPart('sp-1');
    expect(await db.readAllSavedPartsForBackup(), isEmpty);

    final RestoreOutcome outcome = await repo.restore(validated);
    expect(outcome.restoredSavedParts, 1);
    expect(outcome.restoredAssociations, 1);
    expect(outcome.savedPartsSectionPresent, isTrue);

    final List<SavedPartRow> rows = await db.readAllSavedPartsForBackup();
    expect(rows, hasLength(1));
    expect(rows.single.designation, '6204-2RS');
    expect(rows.single.note, isNull);
    expect(await db.readAllProjectPartsForBackup(), hasLength(1));
  });

  test('a v1 file restores projects but never touches favourites', () async {
    await _seedFavourite(db);

    final ({Uint8List bytes, BackupSummary summary}) built =
        await repo.buildBackup();
    final Uint8List v1Bytes = _asV1File(
      jsonDecode(utf8.decode(built.bytes)) as Map<String, Object?>,
    );

    final ValidatedBackup validated = repo.validate(v1Bytes);
    expect(validated.parsed.savedParts, isNull,
        reason: 'v1 has no section — null, not empty');
    expect(validated.summary.savedPartsSectionPresent, isFalse);

    final RestoreOutcome outcome = await repo.restore(validated);
    expect(outcome.savedPartsSectionPresent, isFalse);
    expect(outcome.restoredSavedParts, 0);

    final List<SavedPartRow> rows = await db.readAllSavedPartsForBackup();
    expect(rows, hasLength(1),
        reason: 'a Phase 01 backup must not silently discard favourites');
    expect(rows.single.designation, '6204-2RS');
    expect(await db.readAllProjectPartsForBackup(), hasLength(1),
        reason: 'associations survive too');
  });

  test('recovery snapshot round-trips the Phase 02 sections', () async {
    await _seedFavourite(db);
    final ({Uint8List bytes, BackupSummary summary}) built =
        await repo.buildBackup();
    await files.writeRecoverySnapshot(
      bytes: built.bytes,
      filename: kRecoverySnapshotFilename,
    );

    final RecoverySnapshotStatus status = await repo.recoveryStatus();
    expect(status.available, isTrue);
    expect(status.summary!.savedPartCount, 1);
  });

  test('a malformed saved-part section is refused before any write', () async {
    await _seedFavourite(db);
    final ({Uint8List bytes, BackupSummary summary}) built =
        await repo.buildBackup();
    final Map<String, Object?> doc =
        jsonDecode(utf8.decode(built.bytes)) as Map<String, Object?>;
    final Map<String, Object?> contents =
        Map<String, Object?>.from(doc['contents'] as Map<String, Object?>);
    final List<Object?> saved =
        List<Object?>.from(contents['savedParts'] as List<Object?>);
    (saved.first as Map<String, Object?>)['family'] = 'gearbox';
    contents['savedParts'] = saved;
    final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
      ..remove('checksum')
      ..['contents'] = contents;
    final String canonical = BackupFormat.canonicalJson(tampered);
    final String sum = sha256.convert(utf8.encode(canonical)).toString();
    final Uint8List badBytes = Uint8List.fromList(
      utf8.encode(
        BackupFormat.canonicalJson(
          <String, Object?>{...tampered, 'checksum': sum},
        ),
      ),
    );

    expect(
      () => repo.validate(badBytes),
      throwsA(isA<BackupFailure>().having(
        (BackupFailure f) => f.detail,
        'detail',
        'invalidSavedPart',
      )),
    );
    // The favourite is untouched — validation never writes.
    expect(await db.readAllSavedPartsForBackup(), hasLength(1));
  });
}
