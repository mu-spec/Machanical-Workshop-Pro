/// Catalogue bundle parsing and validation — the gate no record passes by
/// accident.
///
/// Pure Dart (`dart:convert` only): the importer can be tested against JSON
/// fixtures without a database, a widget or an asset bundle. The production
/// path (`CatalogRepository`) calls [parseCatalogueBundle] first and only
/// writes to storage what this file accepted — so "reject malformed records"
/// is a property of one function, not a convention spread across callers.
///
/// What is refused, and why:
///
///  * wrong format/version — not our file, or a future format we cannot read;
///  * missing provenance (no source id, unknown source id, empty licence
///    note) — an untraceable record is exactly the thing the task forbids;
///  * duplicate ids — ids are how favourites survive catalogue updates;
///  * duplicate designations within a family/subtype — two rows the finder
///    could not distinguish;
///  * missing, non-finite, negative or physically impossible dimensions —
///    a catalogue is a source of *truth*, so `OD <= bore` is an error, not a
///    curiosity;
///  * `fixture` status in a production bundle — test data must never seed the
///    shipped catalogue (fixtures live under `test/fixtures/`);
///  * empty bundle — zero records means the import silently "succeeded" with
///    nothing to search, which would render the finder dishonestly empty
///    without explanation.
library;

import 'dart:convert';

import 'catalog_record.dart';

/// Bundle format marker (`"format": "mwp-catalogue"`).
const String kCatalogueFormat = 'mwp-catalogue';

/// One reason a bundle or record was refused. [path] is JSON-pointer-ish
/// (`records[12].designation`) so tests and logs point at the exact offender.
class CatalogIssue {
  const CatalogIssue({required this.path, required this.message});

  final String path;
  final String message;

  @override
  String toString() => '$path: $message';
}

/// The accepted bundle: version, sources, records — plus per-family counts
/// for the progress report and the source register.
class CatalogBundle {
  const CatalogBundle({
    required this.version,
    required this.sources,
    required this.records,
  });

  final int version;
  final List<CatalogSource> sources;
  final List<CatalogRecord> records;

  /// Real record counts by family — reported, never targeted.
  Map<PartFamily, int> get countsByFamily {
    final Map<PartFamily, int> counts = <PartFamily, int>{
      for (final PartFamily family in PartFamily.values) family: 0,
    };
    for (final CatalogRecord record in records) {
      counts[record.family] = (counts[record.family] ?? 0) + 1;
    }
    return counts;
  }
}

/// Either an accepted bundle or the exact list of refusals.
sealed class CatalogParseResult {
  const CatalogParseResult();
}

final class CatalogParseOk extends CatalogParseResult {
  const CatalogParseOk(this.bundle);
  final CatalogBundle bundle;
}

final class CatalogParseFailed extends CatalogParseResult {
  const CatalogParseFailed(this.issues);
  final List<CatalogIssue> issues;
}

/// Parses and validates a bundled catalogue JSON document.
///
/// [allowFixtures] is false on the production path. Tests pass true (or, more
/// commonly, write fixtures with `source-reviewed` status but under
/// `test/fixtures/` where production code never looks).
CatalogParseResult parseCatalogueBundle(String jsonText,
    {bool allowFixtures = false}) {
  final List<CatalogIssue> issues = <CatalogIssue>[];

  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const CatalogParseFailed(<CatalogIssue>[
      CatalogIssue(path: r'$', message: 'not valid JSON'),
    ]);
  }

  if (decoded is! Map<String, Object?>) {
    return const CatalogParseFailed(<CatalogIssue>[
      CatalogIssue(path: r'$', message: 'bundle must be a JSON object'),
    ]);
  }
  final Map<String, Object?> root = decoded;

  if (root['format'] != kCatalogueFormat) {
    issues.add(CatalogIssue(
      path: r'$.format',
      message: 'expected "$kCatalogueFormat", got "${root['format']}"',
    ));
  }

  final Object? versionRaw = root['version'];
  if (versionRaw is! int || versionRaw < 1) {
    issues.add(const CatalogIssue(
      path: r'$.version',
      message: 'version must be a positive integer',
    ));
  }

  // ── Sources ───────────────────────────────────────────────────────────────
  final List<CatalogSource> sources = <CatalogSource>[];
  final Object? sourcesRaw = root['sources'];
  if (sourcesRaw is! List<Object?> || sourcesRaw.isEmpty) {
    issues.add(const CatalogIssue(
      path: r'$.sources',
      message: 'at least one source is required — records cannot be proven '
          'without it',
    ));
  } else {
    final Set<String> sourceIds = <String>{};
    for (int i = 0; i < sourcesRaw.length; i++) {
      final Object? entry = sourcesRaw[i];
      final String path = 'sources[$i]';
      if (entry is! Map<String, Object?>) {
        issues.add(CatalogIssue(path: path, message: 'must be an object'));
        continue;
      }
      final CatalogSource? source = _parseSource(entry, path, issues);
      if (source == null) continue;
      if (!sourceIds.add(source.id)) {
        issues.add(CatalogIssue(
          path: path,
          message: 'duplicate source id "${source.id}"',
        ));
        continue;
      }
      sources.add(source);
    }
  }

  // ── Records ───────────────────────────────────────────────────────────────
  final List<CatalogRecord> records = <CatalogRecord>[];
  final Object? recordsRaw = root['records'];
  if (recordsRaw is! List<Object?> || recordsRaw.isEmpty) {
    issues.add(const CatalogIssue(
      path: r'$.records',
      message: 'bundle must contain at least one record',
    ));
  } else {
    final Set<String> recordIds = <String>{};
    final Set<String> designationKeys = <String>{};
    final Set<String> sourceIdSet =
        sources.map((CatalogSource s) => s.id).toSet();

    for (int i = 0; i < recordsRaw.length; i++) {
      final Object? entry = recordsRaw[i];
      final String path = 'records[$i]';
      if (entry is! Map<String, Object?>) {
        issues.add(CatalogIssue(path: path, message: 'must be an object'));
        continue;
      }
      final CatalogRecord? record = _parseRecord(
        entry,
        path,
        sourceIdSet,
        allowFixtures,
        issues,
      );
      if (record == null) continue;

      if (!recordIds.add(record.id)) {
        issues.add(CatalogIssue(
          path: path,
          message: 'duplicate record id "${record.id}"',
        ));
        continue;
      }
      // Two records the finder could not tell apart are a catalogue defect:
      // the user would see identical rows with no honest way to choose.
      final String distinct =
          '${record.family.storageValue}/${record.subtype}/${record.designationKey}';
      if (!designationKeys.add(distinct)) {
        issues.add(CatalogIssue(
          path: path,
          message: 'duplicate designation "${record.designationKey}"',
        ));
        continue;
      }
      records.add(record);
    }
  }

  if (issues.isNotEmpty) {
    return CatalogParseFailed(issues);
  }
  return CatalogParseOk(CatalogBundle(
    version: versionRaw as int,
    sources: sources,
    records: records,
  ));
}

CatalogSource? _parseSource(
  Map<String, Object?> entry,
  String path,
  List<CatalogIssue> issues,
) {
  String? require(String key, {int max = 500}) {
    final Object? value = entry[key];
    if (value is! String || value.trim().isEmpty) {
      issues.add(CatalogIssue(path: '$path.$key', message: 'required non-empty string'));
      return null;
    }
    if (value.length > max) {
      issues.add(CatalogIssue(
        path: '$path.$key',
        message: 'longer than $max characters',
      ));
      return null;
    }
    return value;
  }

  final String? id = require('id', max: 80);
  final String? title = require('title', max: 200);
  final String? publisher = require('publisher', max: 160);
  final String? documentRef = require('documentRef', max: 120);
  final String? licenseNote = require('licenseNote', max: 500);
  final String? statusRaw = require('verificationStatus', max: 40);

  VerificationStatus? status;
  if (statusRaw != null) {
    status = VerificationStatus.tryParse(statusRaw);
    if (status == null || status == VerificationStatus.fixture) {
      issues.add(CatalogIssue(
        path: '$path.verificationStatus',
        message: 'unknown or non-production status "$statusRaw"',
      ));
      status = null;
    }
  }

  final String? edition = entry['edition'] is String
      ? (entry['edition'] as String)
      : null;
  final String? url = entry['url'] is String ? (entry['url'] as String) : null;
  final String? notes =
      entry['notes'] is String ? (entry['notes'] as String) : null;

  if (id == null || title == null || publisher == null ||
      documentRef == null || licenseNote == null || status == null) {
    return null;
  }
  return CatalogSource(
    id: id,
    title: title,
    publisher: publisher,
    edition: edition,
    documentRef: documentRef,
    url: url,
    licenseNote: licenseNote,
    verificationStatus: status,
    notes: notes,
  );
}

CatalogRecord? _parseRecord(
  Map<String, Object?> entry,
  String path,
  Set<String> sourceIds,
  bool allowFixtures,
  List<CatalogIssue> issues,
) {
  String? require(String key, {int max = 200}) {
    final Object? value = entry[key];
    if (value is! String || value.trim().isEmpty) {
      issues.add(CatalogIssue(path: '$path.$key', message: 'required non-empty string'));
      return null;
    }
    if (value.length > max) {
      issues.add(CatalogIssue(
        path: '$path.$key',
        message: 'longer than $max characters',
      ));
      return null;
    }
    return value;
  }

  final String? id = require('id', max: 80);
  final String? subtype = require('subtype', max: 60);
  final String? designation = require('designation', max: 80);
  final String? description = require('description', max: 200);
  final String? sourceId = require('sourceId', max: 80);

  PartFamily? family;
  final Object? familyRaw = entry['family'];
  if (familyRaw is String) {
    family = PartFamily.tryParse(familyRaw);
    if (family == null) {
      issues.add(CatalogIssue(
        path: '$path.family',
        message: 'unknown family "$familyRaw"',
      ));
    }
  } else {
    issues.add(const CatalogIssue(
        path: '$path.family', message: 'required string'));
  }

  VerificationStatus? status;
  final Object? statusRaw = entry['verificationStatus'];
  if (statusRaw is String) {
    status = VerificationStatus.tryParse(statusRaw);
    if (status == null) {
      issues.add(CatalogIssue(
        path: '$path.verificationStatus',
        message: 'unknown status "$statusRaw"',
      ));
    } else if (status == VerificationStatus.fixture && !allowFixtures) {
      issues.add(const CatalogIssue(
        path: '$path.verificationStatus',
        message: 'fixture records may not enter the production catalogue',
      ));
      status = null;
    }
  } else {
    issues.add(const CatalogIssue(
        path: '$path.verificationStatus', message: 'required string'));
  }

  if (sourceId != null && !sourceIds.contains(sourceId)) {
    issues.add(CatalogIssue(
      path: '$path.sourceId',
      message: 'references unknown source "$sourceId"',
    ));
    return null;
  }

  final CatalogDimensions dimensions = _parseDimensions(
    entry['dimensions'],
    '$path.dimensions',
    family,
    issues,
  );

  if (id == null || subtype == null || designation == null ||
      description == null || sourceId == null || family == null ||
      status == null) {
    return null;
  }

  final String? manufacturer = entry['manufacturer'] is String
      ? (entry['manufacturer'] as String)
      : null;
  final String? material =
      entry['material'] is String ? (entry['material'] as String) : null;
  final String? variantSuffix = entry['variantSuffix'] is String
      ? (entry['variantSuffix'] as String)
      : null;
  final String? baseDesignation = entry['baseDesignation'] is String
      ? (entry['baseDesignation'] as String)
      : null;
  final String? sourceLocator = entry['sourceLocator'] is String
      ? (entry['sourceLocator'] as String)
      : null;
  final String? reviewNote = entry['reviewNote'] is String
      ? (entry['reviewNote'] as String)
      : null;

  return CatalogRecord(
    id: id,
    family: family,
    subtype: subtype,
    designation: designation,
    designationKey: designationKeyFor(designation),
    description: description,
    dimensions: dimensions,
    sourceId: sourceId,
    sourceLocator: sourceLocator,
    verificationStatus: status,
    manufacturer: manufacturer,
    material: material,
    variantSuffix: variantSuffix,
    baseDesignation: baseDesignation,
    reviewNote: reviewNote,
  );
}

/// Parses the `dimensions` object. The bundle is authored in **millimetres**
/// (readable, matches every published source); this is the single conversion
/// point into canonical metres — one `× 0.001`, tested, nowhere else.
///
/// Family-required dimensions are enforced here: a bearing without a bore, a
/// thread without a pitch/TPI, an O-ring without a cross-section are all
/// refused rather than stored as null and quietly unmatchable.
CatalogDimensions _parseDimensions(
  Object? raw,
  String path,
  PartFamily? family,
  List<CatalogIssue> issues,
) {
  if (raw is! Map<String, Object?>) {
    issues.add(CatalogIssue(path: path, message: 'required object'));
    return const CatalogDimensions();
  }
  final Map<String, Object?> map = raw;

  double? length(String key) {
    final Object? value = map[key];
    if (value == null) return null;
    if (value is! num) {
      issues.add(CatalogIssue(path: '$path.$key', message: 'must be a number'));
      return null;
    }
    final double mm = value.toDouble();
    if (!mm.isFinite) {
      issues.add(CatalogIssue(
          path: '$path.$key', message: 'must be a finite number'));
      return null;
    }
    if (mm <= 0) {
      issues.add(CatalogIssue(
          path: '$path.$key', message: 'must be greater than zero'));
      return null;
    }
    // Plausible band in millimetres: 1 µm … 10 m (same band as entry
    // validation) — catches a metres-in-a-millimetres-field authoring error.
    if (mm < 0.001 || mm > 10000) {
      issues.add(CatalogIssue(
        path: '$path.$key',
        message: 'value $mm mm is outside the plausible range',
      ));
      return null;
    }
    return mm * 0.001; // mm → m, the bundle's single conversion point.
  }

  double? plain(String key, {double? min, double? max}) {
    final Object? value = map[key];
    if (value == null) return null;
    if (value is! num || !value.isFinite) {
      issues.add(CatalogIssue(
          path: '$path.$key', message: 'must be a finite number'));
      return null;
    }
    final double d = value.toDouble();
    if (min != null && d < min) {
      issues.add(CatalogIssue(path: '$path.$key', message: 'must be ≥ $min'));
      return null;
    }
    if (max != null && d > max) {
      issues.add(CatalogIssue(path: '$path.$key', message: 'must be ≤ $max'));
      return null;
    }
    return d;
  }

  final double? boreM = length('boreMm');
  final double? outerM = length('outerMm');
  final double? widthM = length('widthMm');
  final double? crossSectionM = length('crossSectionMm');
  final double? majorDiaM = length('majorDiaMm');
  final double? pitchM = length('pitchMm');
  final double? tappingDrillM = length('tappingDrillMm');
  final double? topWidthM = length('topWidthMm');
  final double? profileHeightM = length('profileHeightMm');
  final double? lengthM = length('lengthMm');
  final double? tpi = plain('tpi', min: 1, max: 500);
  final double? threadAngleDeg = plain('threadAngleDeg', min: 1, max: 180);
  final double? grooveAngleDeg = plain('grooveAngleDeg', min: 1, max: 180);

  final Object? conventionRaw = map['lengthConvention'];
  final String? lengthConvention =
      conventionRaw is String && conventionRaw.trim().isNotEmpty
          ? conventionRaw.trim()
          : null;
  if (lengthM != null && lengthConvention == null) {
    issues.add(const CatalogIssue(
      path: '$path.lengthConvention',
      message: 'required whenever lengthMm is present — a length with no '
          'published convention cannot be compared honestly',
    ));
  }
  if (lengthConvention != null &&
      !const <String>{'inside', 'outside', 'effective', 'pitch'}
          .contains(lengthConvention)) {
    issues.add(CatalogIssue(
      path: '$path.lengthConvention',
      message: 'unknown convention "$lengthConvention"',
    ));
  }

  if (outerM != null && boreM != null && outerM <= boreM) {
    issues.add(const CatalogIssue(
      path: '$path.outerMm',
      message: 'outer diameter must exceed the bore',
    ));
  }

  // Family-specific required geometry — a record the matcher could never
  // evaluate is refused at the door.
  void requireDim(bool present, String key) {
    if (!present) {
      issues.add(CatalogIssue(
        path: '$path.$key',
        message: 'required for family "${family?.storageValue ?? '?'}"',
      ));
    }
  }

  switch (family) {
    case PartFamily.bearing:
      requireDim(boreM != null, 'boreMm');
      requireDim(outerM != null, 'outerMm');
      requireDim(widthM != null, 'widthMm');
    case PartFamily.fastener:
      requireDim(majorDiaM != null, 'majorDiaMm');
      requireDim(pitchM != null || tpi != null, 'pitchMm or tpi');
      requireDim(threadAngleDeg != null, 'threadAngleDeg');
    case PartFamily.seal:
      // Both seal subtypes need an inside diameter; O-rings additionally a
      // cross-section, oil seals OD + width. Subtype is checked by the caller
      // through the required presence of the fields the matcher uses:
      requireDim(boreM != null, 'boreMm');
      requireDim(crossSectionM != null || (outerM != null && widthM != null),
          'crossSectionMm or outerMm+widthMm');
    case PartFamily.belt:
      requireDim(topWidthM != null, 'topWidthMm');
    case PartFamily.fitting:
      requireDim(majorDiaM != null, 'majorDiaMm');
      requireDim(pitchM != null || tpi != null, 'pitchMm or tpi');
      requireDim(threadAngleDeg != null, 'threadAngleDeg');
    case null:
      break;
  }

  return CatalogDimensions(
    boreM: boreM,
    outerM: outerM,
    widthM: widthM,
    crossSectionM: crossSectionM,
    majorDiaM: majorDiaM,
    pitchM: pitchM,
    tpi: tpi,
    threadAngleDeg: threadAngleDeg,
    tappingDrillM: tappingDrillM,
    topWidthM: topWidthM,
    profileHeightM: profileHeightM,
    grooveAngleDeg: grooveAngleDeg,
    lengthM: lengthM,
    lengthConvention: lengthConvention,
  );
}
