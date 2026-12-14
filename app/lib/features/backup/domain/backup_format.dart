/// The `.mwp` backup format: what a backup is, what it may contain, and what can
/// go wrong with one.
///
/// **This file is pure validation and serialisation — it touches no database and
/// no file.** Every rejection path is decided before any data is written, which
/// is what makes "a bad file cannot change your data" a property of the design
/// rather than a promise. The restore service cannot be reached with anything
/// this file has not accepted.
///
/// ## What a backup contains
///
/// Exactly the two things the app stores, and nothing else:
///
///  * **Projects** — every row, including soft-deleted ones. A deleted project is
///    still the user's record; dropping it during a backup would be data loss.
///  * **Settings** — the single `app_settings` row, or an explicit `null` when the
///    row does not exist. A backup taken before the user ever changed anything
///    has **no settings row**, and the file says so via `"settings": null` rather
///    than inventing a default to make a count line up.
///
/// Deliberately absent: attachments, engineering artefacts, catalogue records,
/// calculations. None of them exist in the database, so a format that listed them
/// would be describing data the app cannot produce. The `contents` object is
/// keyed so a future version can add a real category without changing the shape
/// of this one.
///
/// ## What a checksum does and does not prove
///
/// The SHA-256 covers the whole payload (metadata, counts and contents) so an
/// accidental corruption — a truncated download, a bad SD card write, a text
/// editor that "fixed" a character — is detected. It does **not** make the file
/// authentic: anyone editing the file can recompute the hash. It does not encrypt
/// it, and it is not a password. The UI must not say "verified safe" or imply
/// otherwise.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The format identifier written into every backup.
const String kBackupFormat = 'mwp-backup';

/// The format version this build writes and the only one it accepts.
///
/// One value, not a range: no other version has ever been released, so accepting
/// "≤ 1" and "anything from the future" would both be untested claims. Widening
/// this later is a deliberate act with its own migration and tests.
const int kBackupFormatVersion = 1;

/// The database schema a version-1 backup was written from.
const int kBackupSchemaVersion = 2;

/// The application identifier recorded in the file.
const String kBackupAppId = 'com.mwp.workshop';

/// The extension and MIME type the file is created with.
const String kBackupExtension = 'mwp';

/// Upper bound on the size of a backup that will be read, in bytes.
///
/// Conservative on purpose: the readable content today is a handful of project
/// rows, so 8 MB is far more than any genuine backup from this app, and small
/// enough that a wrongly-selected 2 GB video is rejected by a `stat` rather than
/// by running out of memory. The limit is checked **before** the file is read.
const int kBackupMaxBytes = 8 * 1024 * 1024;

/// Why a file was refused. Every variant maps to one honest sentence in the UI;
/// none of them may say the existing data was touched, because it never is.
enum BackupRejection {
  /// Not a readable file at all — the picker returned nothing, or the read failed.
  unreadable,

  /// Larger than [kBackupMaxBytes]. Checked before reading the file.
  tooLarge,

  /// Empty, or not valid UTF-8.
  notText,

  /// Not JSON.
  malformedJson,

  /// JSON, but not a `mwp-backup` — someone else's file, or the wrong one.
  notABackup,

  /// A format version this build does not write or read.
  unsupportedFormatVersion,

  /// Written from a database schema this build does not have.
  unsupportedSchemaVersion,

  /// A required field is missing, or has the wrong type.
  invalidStructure,

  /// Two projects with the same id. A backup cannot be a source of ambiguity
  /// about which record is which.
  duplicateProjectId,

  /// A project id is empty or otherwise unusable.
  invalidProjectId,

  /// A project name is empty or longer than the column allows.
  invalidProjectName,

  /// A timestamp is missing, unparseable, or not a plausible date.
  invalidTimestamp,

  /// Settings do not satisfy the single-row rule, or carry an unknown unit system.
  invalidSettings,

  /// The record counts disagree with the manifest.
  countMismatch,

  /// The SHA-256 does not match the payload.
  checksumMismatch,
}

/// A rejected file, with the enum for the UI to switch on and a developer-facing
/// detail for logs and test output.
class BackupFormatException implements Exception {
  const BackupFormatException(this.reason, [this.detail]);

  final BackupRejection reason;
  final String? detail;

  @override
  String toString() =>
      'BackupFormatException(${reason.name}${detail == null ? '' : ': $detail'})';
}

/// One project record as it exists in the backup.
///
/// Timestamps are `DateTime` and are compared at the precision drift stores —
/// whole seconds. See `technical-debt.md` TD-010: an integer date column is
/// written as epoch seconds, so a sub-second component never existed to lose.
class BackupProject {
  const BackupProject({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };
}

/// The settings row as it exists in the backup.
///
/// [onboardingCompleted] and [unitSystem] are required; the timestamps are kept
/// because the record has them and a restore should put back what was stored.
class BackupSettings {
  const BackupSettings({
    required this.unitSystem,
    required this.onboardingCompleted,
    required this.createdAt,
    required this.updatedAt,
  });

  final String unitSystem;
  final bool onboardingCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'unitSystem': unitSystem,
        'onboardingCompleted': onboardingCompleted,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// A fully validated backup. Constructing one is only possible through
/// [BackupFormat.parse], so holding one means the file passed every check.
class ParsedBackup {
  const ParsedBackup({
    required this.createdAt,
    required this.projects,
    required this.settings,
  });

  final DateTime createdAt;
  final List<BackupProject> projects;

  /// Null when the backup contains no settings row — which is a real and
  /// common state: a fresh install that never changed a preference has none.
  final BackupSettings? settings;

  int get liveProjectCount =>
      projects.where((BackupProject p) => p.deletedAt == null).length;

  int get deletedProjectCount =>
      projects.where((BackupProject p) => p.deletedAt != null).length;
}

/// Canonical JSON, hashing and parsing for `.mwp` files.
abstract final class BackupFormat {
  // ── writing ───────────────────────────────────────────────────────────────

  /// Builds the complete backup document for [projects] and [settings].
  ///
  /// The returned map is what gets encoded to a file. Its key order is fixed by
  /// [canonicalJson] at encode time, so the map's own literal order is not what
  /// makes the checksum stable.
  static Map<String, Object?> build({
    required List<BackupProject> projects,
    required BackupSettings? settings,
    required DateTime createdAt,
    String appVersion = kBackupAppId,
  }) {
    final Map<String, Object?> contents = <String, Object?>{
      // Sorted by id so the file and therefore the checksum are deterministic
      // regardless of the order rows came back from SQLite.
      'projects': (projects.toList()
            ..sort((BackupProject a, BackupProject b) => a.id.compareTo(b.id)))
          .map((BackupProject p) => p.toJson())
          .toList(),
      'settings': settings?.toJson(),
    };

    final Map<String, Object?> unsigned = <String, Object?>{
      'format': kBackupFormat,
      'formatVersion': kBackupFormatVersion,
      'schemaVersion': kBackupSchemaVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'appId': appVersion,
      'manifest': <String, Object?>{
        'projectCount': projects.length,
        'liveProjectCount':
            projects.where((BackupProject p) => p.deletedAt == null).length,
        'deletedProjectCount':
            projects.where((BackupProject p) => p.deletedAt != null).length,
        // 1 or 0, never guessed: an absent settings row is recorded as absent.
        'settingsRecords': settings == null ? 0 : 1,
      },
      'contents': contents,
    };

    return <String, Object?>{
      ...unsigned,
      'checksum': _checksumFor(unsigned),
    };
  }

  /// Encodes [build]'s result to the canonical UTF-8 text written to the file.
  static String encode(Map<String, Object?> document) =>
      canonicalJson(document);

  // ── canonical serialisation ───────────────────────────────────────────────

  /// Deterministic JSON: object keys sorted lexicographically, no whitespace.
  ///
  /// Both the checksum and the file bytes go through this. If it were not
  /// deterministic, the same data could produce two different checksums and
  /// every verification would be a coin toss — which is the classic way a
  /// home-grown integrity check silently stops checking anything.
  static String canonicalJson(Object? value) {
    final StringBuffer out = StringBuffer();
    _writeCanonical(value, out);
    return out.toString();
  }

  static void _writeCanonical(Object? value, StringBuffer out) {
    if (value == null) {
      out.write('null');
    } else if (value is bool || value is num) {
      out.write(value);
    } else if (value is String) {
      // jsonEncode handles escaping exactly as the decoder expects.
      out.write(jsonEncode(value));
    } else if (value is List) {
      out.write('[');
      for (int i = 0; i < value.length; i++) {
        if (i > 0) out.write(',');
        _writeCanonical(value[i], out);
      }
      out.write(']');
    } else if (value is Map) {
      final List<String> keys =
          value.keys.map((Object? k) => k.toString()).toList()..sort();
      out.write('{');
      for (int i = 0; i < keys.length; i++) {
        if (i > 0) out.write(',');
        out.write(jsonEncode(keys[i]));
        out.write(':');
        _writeCanonical(value[keys[i]], out);
      }
      out.write('}');
    } else {
      throw ArgumentError.value(value, 'value', 'not JSON-encodable');
    }
  }

  /// SHA-256 of the canonical form of [document] with `checksum` removed.
  ///
  /// Everything else is covered, including the format metadata and the counts:
  /// changing a recorded `schemaVersion` is as much a corruption as changing a
  /// project name.
  static String _checksumFor(Map<String, Object?> document) {
    final Map<String, Object?> unsigned = Map<String, Object?>.from(document)
      ..remove('checksum');
    final List<int> bytes = utf8.encode(canonicalJson(unsigned));
    return sha256.convert(bytes).toString();
  }

  // ── reading ───────────────────────────────────────────────────────────────

  /// Reads and fully validates a backup file's bytes.
  ///
  /// Order matters and is deliberate: cheap rejections first, anything that
  /// could allocate on untrusted input last. [bytes] is checked for size before
  /// anything else, so this is safe to call on a wrongly-picked file.
  static ParsedBackup parse(Uint8List bytes) {
    if (bytes.length > kBackupMaxBytes) {
      throw const BackupFormatException(BackupRejection.tooLarge);
    }
    if (bytes.isEmpty) {
      throw const BackupFormatException(BackupRejection.notText, 'empty file');
    }

    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupRejection.notText, e.message);
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupRejection.malformedJson, e.message);
    }

    if (decoded is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.notABackup,
        'top level is not an object',
      );
    }
    return parseDocument(decoded);
  }

  /// Validates an already-decoded document. Used by [parse] and by tests that
  /// want to perturb one field without re-encoding.
  static ParsedBackup parseDocument(Map<String, Object?> doc) {
    // ── identity and version, before trusting any shape ──────────────────────
    if (doc['format'] != kBackupFormat) {
      throw BackupFormatException(
        BackupRejection.notABackup,
        'format is ${doc['format']}',
      );
    }

    final Object? formatVersion = doc['formatVersion'];
    if (formatVersion is! int) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'formatVersion is not an integer',
      );
    }
    if (formatVersion != kBackupFormatVersion) {
      throw BackupFormatException(
        BackupRejection.unsupportedFormatVersion,
        'formatVersion $formatVersion',
      );
    }

    final Object? schemaVersion = doc['schemaVersion'];
    if (schemaVersion is! int) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'schemaVersion is not an integer',
      );
    }
    if (schemaVersion != kBackupSchemaVersion) {
      throw BackupFormatException(
        BackupRejection.unsupportedSchemaVersion,
        'schemaVersion $schemaVersion',
      );
    }

    final String? appId = _optionalString(doc, 'appId');
    if (appId != kBackupAppId) {
      throw BackupFormatException(
        BackupRejection.notABackup,
        'appId is $appId',
      );
    }

    final DateTime createdAt = _requireTimestamp(doc['createdAt'], 'createdAt');

    // ── the checksum, before the contents are interpreted ────────────────────
    // A file whose hash is wrong is not parsed further: there is no value in
    // reporting "your project name looks odd" about bytes that are corrupt.
    final Object? checksum = doc['checksum'];
    if (checksum is! String || checksum.length != 64) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'checksum is missing or malformed',
      );
    }
    final String expected = _checksumFor(doc);
    if (checksum.toLowerCase() != expected) {
      throw const BackupFormatException(BackupRejection.checksumMismatch);
    }

    // ── manifest ─────────────────────────────────────────────────────────────
    final Object? manifestRaw = doc['manifest'];
    if (manifestRaw is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'manifest is missing',
      );
    }
    final int? projectCount = _optionalInt(manifestRaw, 'projectCount');
    final int? settingsRecords = _optionalInt(manifestRaw, 'settingsRecords');
    if (projectCount == null || settingsRecords == null) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'manifest counts missing',
      );
    }

    // ── contents ─────────────────────────────────────────────────────────────
    final Object? contentsRaw = doc['contents'];
    if (contentsRaw is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'contents is missing',
      );
    }

    final Object? projectsRaw = contentsRaw['projects'];
    if (projectsRaw is! List) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'contents.projects is not a list',
      );
    }

    final List<BackupProject> projects = <BackupProject>[];
    final Set<String> seenIds = <String>{};
    for (final Object? entry in projectsRaw) {
      if (entry is! Map<String, Object?>) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'a project entry is not an object',
        );
      }
      final BackupProject project = _parseProject(entry);
      // A duplicate id would make the restore ambiguous about which record wins.
      if (!seenIds.add(project.id)) {
        throw BackupFormatException(
          BackupRejection.duplicateProjectId,
          project.id,
        );
      }
      projects.add(project);
    }

    final Object? settingsRaw = contentsRaw['settings'];
    BackupSettings? settings;
    if (settingsRaw != null) {
      if (settingsRaw is! Map<String, Object?>) {
        throw const BackupFormatException(
          BackupRejection.invalidSettings,
          'contents.settings is not an object or null',
        );
      }
      settings = _parseSettings(settingsRaw);
    }

    // ── the manifest must describe what is actually there ────────────────────
    if (projects.length != projectCount) {
      throw BackupFormatException(
        BackupRejection.countMismatch,
        'manifest says $projectCount projects, found ${projects.length}',
      );
    }
    final int actualSettings = settings == null ? 0 : 1;
    if (actualSettings != settingsRecords) {
      throw BackupFormatException(
        BackupRejection.countMismatch,
        'manifest says $settingsRecords settings records, found $actualSettings',
      );
    }

    return ParsedBackup(
      createdAt: createdAt,
      projects: projects,
      settings: settings,
    );
  }

  // ── field-level validation ────────────────────────────────────────────────

  static BackupProject _parseProject(Map<String, Object?> entry) {
    final Object? id = entry['id'];
    if (id is! String || id.isEmpty) {
      throw const BackupFormatException(BackupRejection.invalidProjectId);
    }
    // The column is a UUID in practice; the schema only requires non-empty. An
    // id with whitespace or control characters is not something this app wrote.
    if (id.trim() != id || id.length > 64) {
      throw BackupFormatException(BackupRejection.invalidProjectId, id);
    }

    final Object? name = entry['name'];
    if (name is! String) {
      throw BackupFormatException(BackupRejection.invalidProjectName, id);
    }
    // `Projects.name` is text().withLength(min: 1, max: 120) and the form trims.
    // Validating here means a bad name is rejected by the importer, not by
    // SQLite halfway through a restore.
    if (name.trim().isEmpty || name.length > 120) {
      throw BackupFormatException(BackupRejection.invalidProjectName, id);
    }

    final DateTime createdAt =
        _requireTimestamp(entry['createdAt'], 'createdAt');
    final DateTime updatedAt =
        _requireTimestamp(entry['updatedAt'], 'updatedAt');
    final Object? deletedRaw = entry['deletedAt'];
    final DateTime? deletedAt =
        deletedRaw == null ? null : _requireTimestamp(deletedRaw, 'deletedAt');

    return BackupProject(
      id: id,
      name: name,
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
    );
  }

  static BackupSettings _parseSettings(Map<String, Object?> entry) {
    final Object? unitSystem = entry['unitSystem'];
    // The schema's CHECK is the authority on the two legal values; this mirrors
    // it so an unknown unit is refused here rather than mid-transaction.
    if (unitSystem is! String ||
        (unitSystem != 'metric' && unitSystem != 'imperial')) {
      throw BackupFormatException(
        BackupRejection.invalidSettings,
        'unitSystem is $unitSystem',
      );
    }

    final Object? completed = entry['onboardingCompleted'];
    if (completed is! bool) {
      throw const BackupFormatException(
        BackupRejection.invalidSettings,
        'onboardingCompleted is not a bool',
      );
    }

    return BackupSettings(
      unitSystem: unitSystem,
      onboardingCompleted: completed,
      createdAt: _requireTimestamp(entry['createdAt'], 'settings.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'settings.updatedAt'),
    );
  }

  /// Parses a timestamp and refuses anything that is not a plausible date.
  ///
  /// The lower bound is 2000: a project cannot predate the app. The upper bound
  /// is 100 years out, which catches a millisecond value handed in where a date
  /// was expected without waiting for a year-50000 crash later.
  static DateTime _requireTimestamp(Object? value, String field) {
    if (value is! String) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field is not a string',
      );
    }
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field is not a date',
      );
    }
    final int year = parsed.toUtc().year;
    if (year < 2000 || year > 2126) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field year $year',
      );
    }
    return parsed;
  }

  static String? _optionalString(Map<String, Object?> map, String key) {
    final Object? v = map[key];
    return v is String ? v : null;
  }

  static int? _optionalInt(Map<String, Object?> map, String key) {
    final Object? v = map[key];
    return v is int ? v : null;
  }
}
