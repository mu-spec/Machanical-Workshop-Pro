/// The file-access boundary for backups.
///
/// One interface, two implementations: the Android implementation goes through
/// the system document picker (the Storage Access Framework), and tests use a
/// fake. The backup screens never touch a `File`, a `Uri` or a platform channel
/// directly — they ask this for bytes and give it bytes.
///
/// ## What this deliberately does not do
///
/// It does not assume a document is a filesystem path. Android returns a
/// `content://` URI, and `File(path)` on one is not a thing; the real
/// implementation reads through the content resolver, which is what the picker
/// package does internally. Nothing here opens a path.
///
/// It does not declare or request a storage permission. The SAF picker grants
/// access to exactly the one document the user chose, and no more.
library;

import 'dart:typed_data';

/// Why a file operation did not produce a result.
enum BackupFileFailure {
  /// The user dismissed the picker. Not an error, just no file.
  cancelled,

  /// The document could not be read — a provider error, a revoked grant, a file
  /// that is no longer there.
  unreadable,

  /// Larger than the backup size limit. Detected before reading.
  tooLarge,

  /// The document could not be written: storage full, provider failure, or the
  /// write could not be confirmed.
  unwritable,
}

class BackupFileException implements Exception {
  const BackupFileException(this.failure, [this.detail]);

  final BackupFileFailure failure;
  final String? detail;

  @override
  String toString() => 'BackupFileException(${failure.name}${detail == null ? '' : ': $detail'})';
}

/// A file the user chose, already read into memory (bounded by the size limit).
class PickedBackupFile {
  const PickedBackupFile({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// The backup file operations the Data & Storage screen needs.
abstract interface class BackupFileGateway {
  /// Asks the user where to save a backup and writes [bytes] there.
  ///
  /// Returns the display name of the file that was actually written, or throws
  /// [BackupFileFailure.cancelled] if the user dismissed the picker. Success
  /// means the bytes were written and read back to confirm — not merely that a
  /// destination was chosen.
  Future<String> exportBackup({
    required Uint8List bytes,
    required String suggestedName,
  });

  /// Asks the user to choose a backup file and reads it, bounded by the size
  /// limit. Returns null when the user cancels.
  Future<PickedBackupFile?> importBackup();

  /// Writes [bytes] to app-private storage under [filename], and verifies the
  /// write. Used for the pre-restore recovery snapshot.
  Future<void> writeRecoverySnapshot({
    required Uint8List bytes,
    required String filename,
  });

  /// Reads back the raw bytes of the recovery snapshot.
  Future<Uint8List> readRecoverySnapshot(String filename);

  /// Whether a recovery snapshot file is currently present and readable.
  Future<bool> hasRecoverySnapshot(String filename);

  /// Deletes old recovery snapshots except [keepFilename].
  Future<void> pruneRecoverySnapshots({required String keepFilename});
}
