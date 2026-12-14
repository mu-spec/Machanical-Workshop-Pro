/// The Android implementation of [BackupFileGateway].
///
/// Two different file locations, deliberately:
///
/// * **Backup files the user keeps** (`exportBackup`, `importBackup`) go through
///   the system document picker — Android's Storage Access Framework, reached
///   via `file_picker`. The user chooses the destination or the source document;
///   the app receives access to exactly that one document and nothing else.
///   There is no storage permission in the manifest and none is requested.
/// * **The recovery snapshot** lives in app-private storage: the app's own
///   support directory, beside the database. It is the app's own recovery point,
///   not a file the user manages, so it never needs a picker and never needs a
///   permission.
///
/// ## What is genuinely verified here
///
/// - `exportBackup` writes with `file_picker`'s `saveFile`, which on Android
///   drives `ACTION_CREATE_DOCUMENT` and returns once the write stream is
///   closed. A null result means the user cancelled. Any thrown error — a
///   revoked grant, a provider that died, storage full — is mapped to
///   [BackupFileFailure.unwritable]. A returned URI is treated as "the provider
///   confirmed the write": the platform gives no read-back handle on the chosen
///   destination, so the honest guarantee is that the write call completed
///   without error. (Restore then validates the file independently, which is
///   the real check that it is usable.)
///   The result is a document URI, not a filesystem path: only its last path
///   segment is used — already percent-decoded — as a display name, and
///   nothing ever opens it.
/// - `importBackup` picks a single document with `FilePicker.pickFile` (null is
///   a cancel) and reads it as a **bounded stream**: if the picker reported a
///   size above [kBackupMaxBytes] nothing is opened at all, and while reading,
///   no more than [kBackupMaxBytes] bytes are ever buffered — a provider that
///   lies about its size, or a document that grows, aborts as
///   [BackupFileFailure.tooLarge] mid-read, before any parsing. The extension
///   filter (`FileType.custom`, `['mwp']`) is a hint only on Android:
///   `MimeTypeMap` has no entry for `.mwp`, and the plugin falls back to `*/*`
///   when an extension is unknown, so the chooser may offer any file.
///   `BackupFormat.parse` is what actually decides whether a picked file is a
///   backup — see [BackupRepository.pickAndValidateBackup].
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
    final Uri? saved;
    try {
      // `bytes` is required on Android: the save handler writes them to the
      // chosen document's output stream. The default `mimeType`
      // (application/octet-stream) is what every document provider accepts for
      // an extension like `.mwp` that the system does not know.
      saved = await FilePicker.saveFile(
        dialogTitle: 'Save workshop backup',
        fileName: suggestedName,
        bytes: bytes,
      );
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unwritable, e.toString());
    }
    if (saved == null) {
      throw const BackupFileException(BackupFileFailure.cancelled);
    }
    // The result is a document URI, not a filesystem path. Its last path
    // segment is already percent-decoded by the Dart `Uri` parser — a `#`, `%`
    // or space in a user-chosen name survives intact — and for the common
    // `document:` provider form it still carries the provider's prefix, so the
    // display name is what follows the last `/`. It is never used as a path;
    // nothing here opens it.
    String name = _displayNameFromUri(saved);
    if (name.isEmpty) {
      // The provider gave a URI we cannot read a name out of. The write itself
      // succeeded, so fall back to the name we asked for rather than failing.
      name = _cleanName(p.basename(suggestedName));
    }
    if (name.isEmpty) {
      throw const BackupFileException(
        BackupFileFailure.unwritable,
        'the provider returned no file name for the saved document',
      );
    }
    return name;
  }

  @override
  Future<PickedBackupFile?> importBackup() async {
    final PlatformFile? file;
    try {
      // Single selection. `pickFile` returns null when the user cancels. The
      // extension filter is only a chooser hint — see the library comment.
      file = await FilePicker.pickFile(
        dialogTitle: 'Choose a workshop backup',
        type: FileType.custom,
        allowedExtensions: <String>[kBackupExtension],
      );
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unreadable, e.toString());
    }
    if (file == null) return null;

    // Fail before opening anything at all when the picker already reported a
    // size over the limit.
    final int? reported = file.lengthSync();
    if (reported != null && reported > kBackupMaxBytes) {
      throw BackupFileException(
        BackupFileFailure.tooLarge,
        '$reported bytes exceeds $kBackupMaxBytes',
      );
    }

    final Uint8List bytes;
    try {
      bytes = await _readBounded(file);
    } on BackupFileException {
      rethrow;
    } on Object catch (e) {
      throw BackupFileException(BackupFileFailure.unreadable, e.toString());
    }

    String name = _cleanName(file.name);
    if (name.isEmpty) {
      name = 'backup.$kBackupExtension';
    }
    return PickedBackupFile(bytes: bytes, name: name);
  }

  /// Reads [file] as a stream, buffering at most [kBackupMaxBytes] bytes.
  ///
  /// The limit is enforced as the bytes arrive, not after: a document larger
  /// than the limit — whether the picker reported it or not — aborts the read
  /// as [BackupFileFailure.tooLarge] before [BackupFormat.parse] ever sees a
  /// byte.
  Future<Uint8List> _readBounded(PlatformFile file) async {
    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final Uint8List chunk in file.readAsByteStream()) {
      total += chunk.length;
      if (total > kBackupMaxBytes) {
        throw BackupFileException(
          BackupFileFailure.tooLarge,
          '$total bytes exceeds $kBackupMaxBytes while reading',
        );
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  /// The display name carried by a saved-document [uri]: its last path segment
  /// (already decoded), reduced to what follows the last separator.
  static String _displayNameFromUri(Uri uri) {
    if (uri.pathSegments.isEmpty) return '';
    return _cleanName(uri.pathSegments.last);
  }

  /// A provider-supplied name made safe to *display*: control characters and
  /// directory separators stripped, the `.` and `..` sentinels rejected. The
  /// result is never used as a path — recovery-snapshot file names come from
  /// this app's own constants, not from a picker.
  static String _cleanName(String raw) {
    final String noControls =
        raw.replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), '');
    final String base = noControls.replaceAll(r'\', '/').split('/').last.trim();
    if (base.isEmpty || base == '.' || base == '..') return '';
    return base;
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
        if (!name.endsWith('.$kBackupExtension') && !name.endsWith('.tmp'))
          continue;
        await entity.delete();
      }
    } on Object {
      // Pruning is housekeeping; failing to remove an old snapshot must never fail
      // a restore that otherwise succeeded.
    }
  }
}
