/// Project attachments (Phase 06): app-private files + `attachments` rows.
///
/// Safety rules enforced here:
///  * names are sanitised to a safe basename (no path segments, no control
///    characters, ≤120 chars) and stored under a generated unique stem, so a
///    hostile name can never escape the directory or overwrite a sibling;
///  * a whitelist of extensions decides image/document/other — anything else
///    is refused before a byte is written;
///  * a hard size cap is checked before writing;
///  * row and file move together: a failed row insert deletes the file, a
///    row delete removes the file (no orphans in either direction);
///  * backups never carry these files — `pruneOrphanFiles` and the restore
///    rules keep rows and files honest, and the ledger discloses the rest.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/id.dart';
import '../../data/database/app_database.dart';

enum AttachmentFailure {
  cancelled,
  tooLarge,
  unsupportedType,
  unsafeName,
  unreadable,
  missingFile,
  io,
}

class AttachmentException implements Exception {
  const AttachmentException(this.failure, [this.detail]);

  final AttachmentFailure failure;
  final String? detail;

  @override
  String toString() =>
      'AttachmentException(${failure.name}${detail == null ? '' : ': $detail'})';
}

/// One file the user picked, already read into memory under the size cap.
class PickedAttachment {
  const PickedAttachment({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// The file operations [AttachmentService] needs — the production
/// implementation uses the SAF picker and app-support storage; tests fake it.
abstract interface class AttachmentFileAccess {
  /// Asks the user for one file. Returns null on cancel.
  Future<PickedAttachment?> pick();

  /// Writes [bytes] under the attachments directory at [storedPath].
  Future<void> write(String storedPath, Uint8List bytes);

  Future<Uint8List> read(String storedPath);

  Future<void> deleteFile(String storedPath);

  /// Every stored path currently on disk (relative names).
  Future<List<String>> listStoredPaths();
}

class AttachmentService {
  AttachmentService(this._db, {AttachmentFileAccess? files})
      : _files = files ?? _PlatformAttachmentFileAccess();

  final AppDatabase _db;
  final AttachmentFileAccess _files;

  /// 25 MB per file — big enough for photos and PDFs, small enough that a
  /// mistaken video cannot fill the device's app storage.
  static const int maxBytes = 25 * 1024 * 1024;

  static const Set<String> allowedExtensions = <String>{
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'pdf',
    'csv',
    'txt',
    'json',
    'xlsx',
    'docx',
    'svg',
  };

  /// Strips every path segment and unsafe character. Returns '' when
  /// nothing safe remains — callers treat that as [AttachmentFailure.unsafeName].
  static String sanitizeFileName(String raw) {
    String name = raw.replaceAll('\\', '/');
    final int lastSlash = name.lastIndexOf('/');
    if (lastSlash >= 0) {
      name = name.substring(lastSlash + 1);
    }
    name = name.replaceAll(RegExp(r'[\x00-\x1f<>:"|?*]'), '');
    name = name.trim();
    // Leading dots hide files and can express ".." — never keep them.
    name = name.replaceFirst(RegExp(r'^\.+'), '');
    if (name.isEmpty) return '';
    if (name.length > 120) {
      final int dot = name.lastIndexOf('.');
      final String ext = dot > 0 && name.length - dot <= 12
          ? name.substring(dot)
          : '';
      name = name.substring(0, 120 - ext.length) + ext;
    }
    return name;
  }

  static String extensionOf(String fileName) {
    final int dot = fileName.lastIndexOf('.');
    if (dot <= 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }

  /// image | document | other, from the extension whitelist.
  static String kindOf(String fileName) {
    final String ext = extensionOf(fileName);
    if (const <String>{'png', 'jpg', 'jpeg', 'webp', 'gif', 'svg'}
        .contains(ext)) {
      return 'image';
    }
    if (const <String>{'pdf', 'csv', 'txt', 'json', 'xlsx', 'docx'}
        .contains(ext)) {
      return 'document';
    }
    return 'other';
  }

  Stream<List<AttachmentRow>> watchProject(String projectId) {
    return (_db.select(_db.attachments)
          ..where(($AttachmentsTable t) => t.projectId.equals(projectId))
          ..orderBy(<OrderingTerm>[
            ($AttachmentsTable t) => OrderingTerm(
                expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Picks a file, validates it, writes it and inserts the row — in that
  /// order, with rollback at each step so neither an orphan file nor an
  /// orphan row survives a failure.
  /// Opens the picker without writing anything — for flows that must save
  /// their primary record first (e.g. a service entry) and attach photos
  /// to it afterwards with [addBytes].
  Future<PickedAttachment?> pickPending() => _files.pick();

  Future<AttachmentRow> addFromPicker(
    String? projectId, {
    String subjectKind = 'project',
    String? subjectId,
  }) async {
    final PickedAttachment? picked = await _files.pick();
    if (picked == null) {
      throw const AttachmentException(AttachmentFailure.cancelled);
    }
    return addBytes(
      projectId: projectId,
      fileName: picked.name,
      bytes: picked.bytes,
      subjectKind: subjectKind,
      subjectId: subjectId,
    );
  }

  Future<AttachmentRow> addBytes({
    required String? projectId,
    required String fileName,
    required Uint8List bytes,
    String note = '',
    String subjectKind = 'project',
    String? subjectId,
  }) async {
    final String safeName = sanitizeFileName(fileName);
    if (safeName.isEmpty) {
      throw const AttachmentException(
          AttachmentFailure.unsafeName, 'File name is not usable.');
    }
    final String ext = extensionOf(safeName);
    if (!allowedExtensions.contains(ext)) {
      throw AttachmentException(
        AttachmentFailure.unsupportedType,
        '.$ext files are not supported.',
      );
    }
    if (bytes.lengthInBytes > maxBytes) {
      throw const AttachmentException(
          AttachmentFailure.tooLarge, 'The 25 MB limit was exceeded.');
    }

    // Unique stored stem: id prefix + extension. The original name lives in
    // `file_name` for display; the disk never sees it.
    final String id = newUuidV4();
    final String storedPath = 'att-$id.$ext';

    try {
      await _files.write(storedPath, bytes);
    } on Object catch (e) {
      throw AttachmentException(AttachmentFailure.io, e.toString());
    }

    final AttachmentRow row = AttachmentRow(
      id: id,
      projectId: projectId,
      subjectKind: subjectKind,
      subjectId: subjectId,
      fileName: safeName,
      storedPath: storedPath,
      mimeType: '',
      sizeBytes: bytes.lengthInBytes,
      kind: kindOf(safeName),
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    try {
      await _db.into(_db.attachments).insert(row);
    } on Object catch (e) {
      // Row failed → the file we just wrote must not linger.
      try {
        await _files.deleteFile(storedPath);
      } on Object {
        // Best effort: a leftover file is cleaned by pruneOrphanFiles.
      }
      throw AttachmentException(AttachmentFailure.io, e.toString());
    }
    return row;
  }

  Future<Uint8List> readBytes(AttachmentRow row) async {
    try {
      return await _files.read(row.storedPath);
    } on AttachmentException {
      rethrow;
    } on Object catch (e) {
      throw AttachmentException(AttachmentFailure.missingFile, e.toString());
    }
  }

  /// Removes the row and its file together.
  Future<void> delete(AttachmentRow row) async {
    await (_db.delete(_db.attachments)
          ..where(($AttachmentsTable t) => t.id.equals(row.id)))
        .go();
    try {
      await _files.deleteFile(row.storedPath);
    } on Object {
      // Row is gone; a leftover file is cleaned by pruneOrphanFiles.
    }
  }

  /// Deletes files on disk that no row references (the direction that can
  /// appear after a restore dropped rows for projects that were not in the
  /// backup). Rows are never touched here.
  Future<int> pruneOrphanFiles() async {
    final List<String> stored = await _files.listStoredPaths();
    if (stored.isEmpty) return 0;
    final List<AttachmentRow> rows = await _db.select(_db.attachments).get();
    final Set<String> referenced = rows
        .map((AttachmentRow r) => r.storedPath)
        .toSet();
    int removed = 0;
    for (final String path in stored) {
      if (!referenced.contains(path)) {
        try {
          await _files.deleteFile(path);
          removed += 1;
        } on Object {
          // Leave it; next prune retries.
        }
      }
    }
    return removed;
  }
}

/// Production file access: SAF picker for input, app-support directory for
/// storage. Never touches shared/external storage — nothing here requests a
/// storage permission; the picker grants access to exactly the one document
/// the user chose (same rule as the backup gateway).
class _PlatformAttachmentFileAccess implements AttachmentFileAccess {
  Future<Directory> _dir() async {
    final Directory base = await getApplicationSupportDirectory();
    final Directory dir = Directory('${base.path}/attachments');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  @override
  Future<PickedAttachment?> pick() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: AttachmentService.allowedExtensions.toList(),
        withData: true,
      );
      if (result == null || result.files.isEmpty) return null;
      final PlatformFile file = result.files.first;
      final Uint8List? bytes = file.bytes;
      if (bytes == null) {
        // withData: true should always deliver bytes; if the provider
        // refused, that is an unreadable document, not a cancel.
        throw const AttachmentException(AttachmentFailure.unreadable);
      }
      return PickedAttachment(bytes: bytes, name: file.name);
    } on AttachmentException {
      rethrow;
    } on Object catch (e) {
      throw AttachmentException(AttachmentFailure.unreadable, e.toString());
    }
  }

  @override
  Future<void> write(String storedPath, Uint8List bytes) async {
    final Directory dir = await _dir();
    final File file = File('${dir.path}/$storedPath');
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List> read(String storedPath) async {
    final Directory dir = await _dir();
    final File file = File('${dir.path}/$storedPath');
    if (!await file.exists()) {
      throw const AttachmentException(
          AttachmentFailure.missingFile, 'The file is not on this device.');
    }
    return file.readAsBytes();
  }

  @override
  Future<void> deleteFile(String storedPath) async {
    final Directory dir = await _dir();
    final File file = File('${dir.path}/$storedPath');
    if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<List<String>> listStoredPaths() async {
    final Directory dir = await _dir();
    final List<String> out = <String>[];
    await for (final FileSystemEntity e in dir.list()) {
      if (e is File) {
        out.add(e.uri.pathSegments.last);
      }
    }
    return out;
  }
}
