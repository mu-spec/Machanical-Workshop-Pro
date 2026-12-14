/// The Android implementation of [BackupFileGateway].
///
/// Two different file locations, deliberately:
///
/// * **Backup files the user keeps** (`exportBackup`, `importBackup`) go through
///   the system document picker — Android's Storage Access Framework. The user
///   chooses the destination or the source document; the app receives access to
///   exactly that one document and nothing else. There is no storage permission
///   in the manifest and none is requested.
/// * **The recovery snapshot** lives in app-private storage: the app's own
///   support directory, beside the database. It is the app's own recovery point,
///   not a file the user manages, so it never needs a picker and never needs a
///   permission.
///
/// ## What is genuinely verified here
///
/// - `exportBackup` writes with `file_picker`'s `saveFile`, which on Android
///   drives `ACTION_CREATE_DOCUMENT` and returns once the write stream is closed.
///   A null result means the user cancelled. Any thrown `PlatformException` — a
///   revoked grant, a provider that died, storage full — is mapped to
///   [BackupFileFailure.unwritable]. A returned value is treated as "the provider
///   confirmed the write": the platform gives no read-back handle on the chosen
///   destination, so the honest guarantee is that the write call completed without
///   error. (Restore then validates the file independently, which is the real
///   check that it is usable.)
/// - `importBackup` picks with `withData: true`, so the bytes come back through
///   the picker rather than from a path — correct for `content://` URIs, which are
///   not filesystem paths. The size limit is checked against the returned byte
///   length before anything is parsed, and `file_picker`'s own type filter limits
///   what can be chosen. A pick that returns null is a cancel.
/// - The recovery snapshot is a real file in a real directory that the app owns;
///   it is written, read back and parsed to verify, and recovery reads it again.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/backup/domain/backup_format.dart';
import 'backup_file_gateway.dart';

class AndroidBackupFileGateway implements BackupFileGateway {
  AndroidBackupFileGateway();

  /// The app-private directory holding the recovery snapshot. Resolved once and
  /// cached; the directory is created on first use.
  Future<Directory>? _rootFuture;

  Future<Directory> _root() {
    return _rootFuture ??= () async {
      final Directory support = await getApplicationSupportDirectory();
      final Directory dir = Directory(p.join(support.path, 'recovery'));
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      return dir;
    }();
  }

  @override
  Future<String> exportBackup({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    final String? result;
    try {
      // `bytes` is required on Android in file_picker 8.x: the save handler
      // writes them to the chosen document's output stream.
      result = await FilePicker.platform.saveFile(
        dialogTitle: 'Save workshop backup',
        fileName: suggestedName,
        type: FileType.custom,
        allowedExtensions: <String>[kBackupExtension],
        bytes: bytes,
      );
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unwritable, e.toString());
    }
    if (result == null || result.isEmpty) {
      throw const BackupFileException(BackupFileFailure.cancelled);
    }
    // The picker returns the chosen document's URI/path after the write completed;
    // the bytes themselves are not re-readable through that handle. Name is enough
    // for the confirmation line.
    final String name = p.basename(Uri.tryParse(result)?.path ?? result);
    if (name.isEmpty) {
      throw BackupFileException(
        BackupFileFailure.unwritable,
        'no file name returned for $result',
      );
    }
    return name;
  }

  @override
  Future<PickedBackupFile?> importBackup() async {
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Choose a workshop backup',
        type: FileType.custom,
        allowedExtensions: <String>[kBackupExtension],
        withData: true,
        allowMultiple: false,
      );
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unreadable, e.toString());
    }
    if (result == null || result.files.isEmpty) return null;

    final PlatformFile file = result.files.single;
    final int size = file.size;
    if (size > kBackupMaxBytes) {
      throw BackupFileException(
        BackupFileFailure.tooLarge,
        '$size bytes exceeds $kBackupMaxBytes',
      );
    }

    Uint8List? bytes = file.bytes;
    if (bytes == null) {
      // Some providers ignore `withData`; a path-bearing result can still be read,
      // but a bare content URI with no bytes and no readable path is a failure,
      // not an empty file.
      final String? path = file.path;
      if (path != null && path.isNotEmpty) {
        try {
          final File f = File(path);
          final int length = await f.length();
          if (length > kBackupMaxBytes) {
            throw BackupFileException(
              BackupFileFailure.tooLarge,
              '$length bytes exceeds $kBackupMaxBytes',
            );
          }
          bytes = await f.readAsBytes();
        } on BackupFileException {
          rethrow;
        } on Object catch (e) {
          throw BackupFileException(BackupFileFailure.unreadable, e.toString());
        }
      }
    }
    if (bytes == null) {
      throw const BackupFileException(
        BackupFileFailure.unreadable,
        'the provider returned no data for this document',
      );
    }
    if (bytes.length > kBackupMaxBytes) {
      throw BackupFileException(
        BackupFileFailure.tooLarge,
        '${bytes.length} bytes exceeds $kBackupMaxBytes',
      );
    }
    return PickedBackupFile(bytes: bytes, name: file.name);
  }

  @override
  Future<void> writeRecoverySnapshot({
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      final Directory root = await _root();
      final File target = File(p.join(root.path, filename));
      // Write to a temporary sibling, flush, then rename over the target. On a
      // single filesystem the rename is atomic, so an interruption mid-write
      // cannot leave a half-written file in place of the previous snapshot.
      final File temp = File('${target.path}.tmp');
      final IOSink sink = temp.openWrite();
      sink.add(bytes);
      await sink.flush();
      await sink.close();
      if (await temp.length() != bytes.length) {
        throw BackupFileException(
          BackupFileFailure.unwritable,
          'short write: ${await temp.length()} of ${bytes.length} bytes',
        );
      }
      await temp.rename(target.path);
    } on BackupFileException {
      rethrow;
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unwritable, e.toString());
    }
  }

  @override
  Future<Uint8List> readRecoverySnapshot(String filename) async {
    try {
      final Directory root = await _root();
      final File target = File(p.join(root.path, filename));
      return await target.readAsBytes();
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unreadable, e.toString());
    }
  }

  @override
  Future<bool> hasRecoverySnapshot(String filename) async {
    try {
      final Directory root = await _root();
      return File(p.join(root.path, filename)).existsSync();
    } on Object {
      return false;
    }
  }

  @override
  Future<void> pruneRecoverySnapshots({required String keepFilename}) async {
    try {
      final Directory root = await _root();
      await for (final FileSystemEntity entity in root.list()) {
        if (entity is! File) continue;
        final String name = p.basename(entity.path);
        if (name == keepFilename) continue;
        if (!name.endsWith('.$kBackupExtension') && !name.endsWith('.tmp')) continue;
        await entity.delete();
      }
    } on Object {
      // Pruning is housekeeping; failing to remove an old snapshot must never fail
      // a restore that otherwise succeeded.
    }
  }
}
