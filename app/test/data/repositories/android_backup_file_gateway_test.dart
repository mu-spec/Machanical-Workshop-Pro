/// The Android file gateway's platform boundary, against a fake
/// `FilePickerPlatform`.
///
/// What is real here: the gateway's own logic — how a saved-document URI
/// becomes a display name, how a cancel becomes `null` /
/// [BackupFileFailure.cancelled], how platform errors map to failures, and the
/// bounded read that must stop at [kBackupMaxBytes] before anything is parsed.
/// What is fake: the picker. The SAF activity flow and the plugin's native read
/// path are device territory, as the repository tests already say.
library;

import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/repositories/android_backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

/// A [PlatformFile] whose reported size and byte stream the test dictates.
final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile({
    required this.name,
    required this.uri,
    this.reportedLength,
    this.chunks = const <Uint8List>[],
    this.readError,
  });

  @override
  final String name;

  @override
  final Uri uri;

  /// What the picker reported as the file's size, or null for "not reported".
  final int? reportedLength;

  /// Chunks handed out by [readAsByteStream].
  final List<Uint8List> chunks;

  /// When set, the stream fails with this instead of emitting [chunks].
  final Object? readError;

  /// Whether the gateway actually opened the document.
  bool readStarted = false;

  @override
  XFile get xFile =>
      throw UnimplementedError('the fake never exposes an XFile');

  @override
  int? lengthSync() => reportedLength;

  @override
  Future<int?> length() async => reportedLength;

  @override
  Future<Uint8List> readAsBytes() async {
    final BytesBuilder builder = BytesBuilder(copy: false);
    for (final Uint8List chunk in chunks) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  @override
  Stream<Uint8List> readAsByteStream() async* {
    readStarted = true;
    final Object? error = readError;
    if (error != null) throw error;
    yield* Stream<Uint8List>.fromIterable(chunks);
  }
}

/// A [FilePickerPlatform] that returns what the test configured and records
/// what the gateway asked for.
final class _FakeFilePickerPlatform extends FilePickerPlatform {
  _FakeFilePickerPlatform();

  // Configuration, set per test before the gateway is called.
  PlatformFile? pickResult;
  Uri? saveResult;
  Object? pickError;
  Object? saveError;

  // What the gateway sent, for assertions.
  String? lastPickDialogTitle;
  FileType? lastPickType;
  List<String>? lastPickExtensions;
  String? lastSaveDialogTitle;
  String? lastSaveFileName;
  Uint8List? lastSaveBytes;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastPickDialogTitle = dialogTitle;
    lastPickType = type;
    lastPickExtensions = allowedExtensions;
    final Object? error = pickError;
    if (error != null) throw error;
    return pickResult;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastSaveDialogTitle = dialogTitle;
    lastSaveFileName = fileName;
    lastSaveBytes = bytes;
    final Object? error = saveError;
    if (error != null) throw error;
    return saveResult;
  }
}

void main() {
  late _FakeFilePickerPlatform fake;
  late FilePickerPlatform originalPlatform;

  setUp(() {
    originalPlatform = FilePickerPlatform.instance;
    fake = _FakeFilePickerPlatform();
    FilePickerPlatform.instance = fake;
  });

  tearDown(() {
    FilePickerPlatform.instance = originalPlatform;
  });

  final AndroidBackupFileGateway gateway = AndroidBackupFileGateway();

  Matcher throwsFailure(BackupFileFailure failure) => throwsA(
        isA<BackupFileException>().having(
          (BackupFileException e) => e.failure,
          'failure',
          failure,
        ),
      );

  group('exportBackup', () {
    test('returns the display name decoded from the saved document URI',
        () async {
      fake.saveResult = Uri.parse(
        'content://com.example.docs/document/primary%3ABackups%2Fworkshop%231.mwp',
      );
      final String name = await gateway.exportBackup(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        suggestedName: 'workshop-backup.mwp',
      );
      // Decoded, prefix stripped, `#` intact: parsing the URI as a raw path
      // would have truncated this name at the `#`.
      expect(name, 'workshop#1.mwp');
    });

    test('passes the bytes, file name and dialog title to the platform',
        () async {
      final Uint8List bytes = Uint8List.fromList(<int>[7, 7, 7]);
      fake.saveResult = Uri.parse(
        'content://com.example.docs/document/primary%3ADownload%2Fbackup.mwp',
      );
      final String name = await gateway.exportBackup(
        bytes: bytes,
        suggestedName: 'backup.mwp',
      );
      expect(name, 'backup.mwp');
      expect(fake.lastSaveFileName, 'backup.mwp');
      expect(fake.lastSaveBytes, same(bytes));
      expect(fake.lastSaveDialogTitle, 'Save workshop backup');
    });

    test('maps a null result (user cancel) to BackupFileFailure.cancelled',
        () async {
      fake.saveResult = null;
      await expectLater(
        gateway.exportBackup(
          bytes: Uint8List.fromList(<int>[1]),
          suggestedName: 'backup.mwp',
        ),
        throwsFailure(BackupFileFailure.cancelled),
      );
    });

    test('maps a platform error to BackupFileFailure.unwritable', () async {
      fake.saveError =
          PlatformException(code: 'save', message: 'provider died');
      await expectLater(
        gateway.exportBackup(
          bytes: Uint8List.fromList(<int>[1]),
          suggestedName: 'backup.mwp',
        ),
        throwsFailure(BackupFileFailure.unwritable),
      );
    });

    test('falls back to the suggested name when the URI carries no name',
        () async {
      fake.saveResult = Uri.parse('content://com.example.docs');
      final String name = await gateway.exportBackup(
        bytes: Uint8List.fromList(<int>[1]),
        suggestedName: 'workshop-backup.mwp',
      );
      expect(name, 'workshop-backup.mwp');
    });

    test('rejects a nameless URI with an empty suggestion as unwritable',
        () async {
      fake.saveResult = Uri.parse('content://com.example.docs');
      await expectLater(
        gateway.exportBackup(
          bytes: Uint8List.fromList(<int>[1]),
          suggestedName: '',
        ),
        throwsFailure(BackupFileFailure.unwritable),
      );
    });
  });

  group('importBackup', () {
    test('returns null on cancel and sends the single-file extension filter',
        () async {
      fake.pickResult = null;
      final PickedBackupFile? picked = await gateway.importBackup();
      expect(picked, isNull);
      expect(fake.lastPickDialogTitle, 'Choose a workshop backup');
      expect(fake.lastPickType, FileType.custom);
      expect(fake.lastPickExtensions, <String>[kBackupExtension]);
    });

    test('returns the read bytes with a sanitized display name', () async {
      fake.pickResult = _FakePlatformFile(
        name: 'sub/dir/backup#1.mwp',
        uri: Uri.parse(
            'content://com.example.docs/document/primary%3ADownload%2Fbackup.mwp'),
        chunks: <Uint8List>[
          Uint8List.fromList(<int>[123, 34]),
          Uint8List.fromList(<int>[97, 34, 125]),
        ],
      );
      final PickedBackupFile? picked = await gateway.importBackup();
      expect(picked, isNotNull);
      expect(picked!.bytes, orderedEquals(<int>[123, 34, 97, 34, 125]));
      // Separators stripped; a display name never carries a directory.
      expect(picked.name, 'backup#1.mwp');
    });

    test(
        'rejects a picker-reported size above the limit without opening the file',
        () async {
      fake.pickResult = _FakePlatformFile(
        name: 'huge.mwp',
        uri: Uri.parse('content://com.example.docs/document/huge'),
        reportedLength: kBackupMaxBytes + 1,
      );
      await expectLater(
          gateway.importBackup(), throwsFailure(BackupFileFailure.tooLarge));
      final _FakePlatformFile file = fake.pickResult! as _FakePlatformFile;
      expect(file.readStarted, isFalse);
    });

    test('stops a read that grows past the limit mid-stream', () async {
      fake.pickResult = _FakePlatformFile(
        name: 'growing.mwp',
        uri: Uri.parse('content://com.example.docs/document/growing'),
        chunks: <Uint8List>[
          Uint8List(kBackupMaxBytes),
          Uint8List(1),
        ],
      );
      await expectLater(
          gateway.importBackup(), throwsFailure(BackupFileFailure.tooLarge));
      final _FakePlatformFile file = fake.pickResult! as _FakePlatformFile;
      expect(file.readStarted, isTrue);
    });

    test('maps a stream failure to BackupFileFailure.unreadable', () async {
      fake.pickResult = _FakePlatformFile(
        name: 'broken.mwp',
        uri: Uri.parse('content://com.example.docs/document/broken'),
        readError: PlatformException(code: 'read', message: 'revoked'),
      );
      await expectLater(
          gateway.importBackup(), throwsFailure(BackupFileFailure.unreadable));
    });

    test('replaces a sentinel display name with the backup fallback', () async {
      fake.pickResult = _FakePlatformFile(
        name: '..',
        uri: Uri.parse('content://com.example.docs/document/sentinel'),
        chunks: <Uint8List>[
          Uint8List.fromList(<int>[123, 125])
        ],
      );
      final PickedBackupFile? picked = await gateway.importBackup();
      expect(picked, isNotNull);
      expect(picked!.name, 'backup.$kBackupExtension');
    });
  });
}
