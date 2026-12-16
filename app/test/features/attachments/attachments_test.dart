/// App-private attachments: name sanitisation, size/format bounds,
/// orphan-file pruning and the missing-file state — every failure the
/// picker or filesystem can produce, surfaced as a typed reason instead
/// of a crash. Backup never carries these files (by design); this file
/// proves the local side. Not executed in the authoring workspace
/// (analyze/test are owner-run).
library;

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/attachments/attachment_service.dart';

/// In-memory stand-in for the app-support directory: real bytes, real
/// "missing file" behaviour, no platform channels.
class _FakeFiles implements AttachmentFileAccess {
  final Map<String, Uint8List> store = <String, Uint8List>{};
  bool failWrites = false;

  @override
  Future<PickedAttachment?> pick() async => null;

  @override
  Future<void> write(String storedPath, Uint8List bytes) async {
    if (failWrites) {
      throw const AttachmentException(AttachmentFailure.io, 'disk full');
    }
    store[storedPath] = bytes;
  }

  @override
  Future<Uint8List> read(String storedPath) async {
    final Uint8List? bytes = store[storedPath];
    if (bytes == null) {
      throw const AttachmentException(AttachmentFailure.missingFile);
    }
    return bytes;
  }

  @override
  Future<void> deleteFile(String storedPath) async {
    store.remove(storedPath);
  }

  @override
  Future<List<String>> listStoredPaths() async => store.keys.toList();
}

void main() {
  late AppDatabase db;
  late _FakeFiles files;
  late AttachmentService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    files = _FakeFiles();
    service = AttachmentService(db, files: files);
  });

  tearDown(() => db.close());

  group('name sanitisation', () {
    test('path segments and unsafe characters never survive', () {
      expect(AttachmentService.sanitizeFileName(r'..\..\secrets.pdf'),
          'secrets.pdf');
      expect(AttachmentService.sanitizeFileName('/etc/passwd'), 'passwd');
      expect(AttachmentService.sanitizeFileName(r'C:\data\plan.dxf'),
          'plan.dxf');
      expect(AttachmentService.sanitizeFileName('a<b>c:d.txt'), 'abcd.txt');
      expect(AttachmentService.sanitizeFileName('.hidden'), 'hidden');
      expect(AttachmentService.sanitizeFileName('...'), '',
          reason: 'nothing safe remains → unsafeName');
      expect(AttachmentService.sanitizeFileName('   '), '');
    });

    test('extension and kind come from the whitelist', () {
      expect(AttachmentService.extensionOf('Photo.JPG'), 'jpg');
      expect(AttachmentService.extensionOf('noext'), '');
      expect(AttachmentService.extensionOf('trailing.'), '');
      expect(AttachmentService.kindOf('a.png'), 'image');
      expect(AttachmentService.kindOf('a.svg'), 'image');
      expect(AttachmentService.kindOf('a.pdf'), 'document');
      expect(AttachmentService.kindOf('a.csv'), 'document');
      expect(AttachmentService.kindOf('a.exe'), 'other');
    });
  });

  group('bounds', () {
    test('a file over 25 MB is refused before any write', () async {
      final Uint8List big =
          Uint8List(AttachmentService.maxBytes + 1);
      await expectLater(
        service.addBytes(projectId: 'p1', fileName: 'big.pdf', bytes: big),
        throwsA(isA<AttachmentException>().having(
            (AttachmentException e) => e.failure, 'failure',
            AttachmentFailure.tooLarge)),
      );
      expect(files.store, isEmpty, reason: 'nothing touched the disk');
    });

    test('a disallowed extension is refused', () async {
      await expectLater(
        service.addBytes(
            projectId: 'p1',
            fileName: 'payload.exe',
            bytes: Uint8List.fromList(<int>[1, 2, 3])),
        throwsA(isA<AttachmentException>().having(
            (AttachmentException e) => e.failure, 'failure',
            AttachmentFailure.unsupportedType)),
      );
      expect(files.store, isEmpty);
    });

    test('an unusable name is refused', () async {
      await expectLater(
        service.addBytes(
            projectId: 'p1', fileName: '...', bytes: Uint8List(4)),
        throwsA(isA<AttachmentException>().having(
            (AttachmentException e) => e.failure, 'failure',
            AttachmentFailure.unsafeName)),
      );
    });
  });

  group('round trip and deletion', () {
    test('add → watch → read → delete keeps row and file together',
        () async {
      final Uint8List payload = Uint8List.fromList(<int>[137, 80, 78, 71]);
      final AttachmentRow row = await service.addBytes(
        projectId: 'p1',
        fileName: 'drawing.png',
        bytes: payload,
        note: 'first pass',
      );

      expect(row.fileName, 'drawing.png');
      expect(row.kind, 'image');
      expect(row.sizeBytes, 4);
      expect(row.note, 'first pass');
      expect(row.storedPath, startsWith('att-'));
      expect(files.store.keys.single, row.storedPath,
          reason: 'the disk never sees the original name');

      final List<AttachmentRow> listed =
          await service.watchProject('p1').first;
      expect(listed.single.id, row.id);

      final Uint8List readBack = await service.readBytes(row);
      expect(readBack, payload);

      await service.delete(row);
      expect(await service.watchProject('p1').first, isEmpty);
      expect(files.store, isEmpty, reason: 'file removed with the row');
    });

    test('a row whose file vanished reports missingFile honestly',
        () async {
      final AttachmentRow row = await service.addBytes(
        projectId: 'p1',
        fileName: 'notes.txt',
        bytes: Uint8List.fromList(<int>[104, 105]),
      );
      files.store.remove(row.storedPath);

      await expectLater(
        service.readBytes(row),
        throwsA(isA<AttachmentException>().having(
            (AttachmentException e) => e.failure, 'failure',
            AttachmentFailure.missingFile)),
      );
      // The row still exists — the history is real, only the bytes are gone.
      expect(await service.watchProject('p1').first, hasLength(1));
    });
  });

  group('orphan pruning (restore drops rows, files stay behind)', () {
    test('prune removes only unreferenced files, never rows', () async {
      final AttachmentRow kept = await service.addBytes(
        projectId: 'p1',
        fileName: 'kept.pdf',
        bytes: Uint8List.fromList(<int>[1]),
      );
      // A file with no row — exactly what a restore that dropped a
      // project's rows would leave in the directory.
      files.store['att-orphan.png'] = Uint8List.fromList(<int>[9]);

      final int removed = await service.pruneOrphanFiles();
      expect(removed, 1);
      expect(files.store.keys, <String>[kept.storedPath]);
      expect(await service.watchProject('p1').first, hasLength(1),
          reason: 'pruning never touches rows');
    });

    test('prune is safe when the directory is empty', () async {
      expect(await service.pruneOrphanFiles(), 0);
    });
  });

  group('write failures roll back', () {
    test('a failed write leaves no row behind', () async {
      files.failWrites = true;
      await expectLater(
        service.addBytes(
            projectId: 'p1',
            fileName: 'x.pdf',
            bytes: Uint8List.fromList(<int>[1])),
        throwsA(isA<AttachmentException>()),
      );
      files.failWrites = false;
      expect(await service.watchProject('p1').first, isEmpty);
      expect(files.store, isEmpty);
    });
  });
}
