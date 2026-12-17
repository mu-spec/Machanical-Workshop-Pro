/// Catalogue import and read path — the only writer of `part_specs`.
///
/// Flow (`architecture.md`: DB is the source of truth; assets are the
/// reproducible master):
///
///   1. read the bundled JSON asset (bounded: the file is ~35 KB);
///   2. validate it with the pure importer — nothing unvalidated is ever
///      written (task §23: rejected records are reported, never partially
///      applied);
///   3. if the bundle's version is newer than `catalogue_state`, replace
///      sources + records + state in one transaction;
///   4. serve family-scoped, indexed reads to the matchers.
///
/// Failures are honest: a missing or invalid asset leaves the catalogue
/// empty *with a recorded error* rather than seeding partial data, and the UI
/// shows the real state (no candidates, explanation, retry).
library;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../features/catalog/domain/catalog_import.dart';
import '../../features/catalog/domain/catalog_record.dart';
import '../../features/identify/domain/candidate_source.dart';
import '../database/app_database.dart';

/// Asset path of the bundled bundle.
const String kCatalogueAssetPath = 'assets/catalogue/catalogue_v1.json';

/// Outcome of an import attempt — surfaced in logs, tests and the report.
class CatalogImportOutcome {
  const CatalogImportOutcome.ok({
    required this.bundle,
    required this.imported,
    required this.recordCounts,
  }) : error = null;

  const CatalogImportOutcome.failed(this.error)
      : bundle = null,
        imported = false,
        recordCounts = const <PartFamily, int>{};

  /// The validated bundle (null on failure).
  final CatalogBundle? bundle;

  /// True when this call actually wrote rows (false = already current).
  final bool imported;

  /// Real counts by family, from the bundle that was written (or would have
  /// been). Never a target — a report of what exists.
  final Map<PartFamily, int> recordCounts;

  /// Developer-facing failure detail; the UI shows its own honest sentence.
  final String? error;

  bool get isSuccess => error == null;
}

class CatalogRepository implements CandidateSource {
  CatalogRepository(this._db, {AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final AppDatabase _db;
  final AssetBundle _bundle;

  /// Ensures the bundled catalogue is loaded.
  ///
  /// Idempotent: with a current `catalogue_state` the asset is still parsed
  /// (cheap) but nothing is written. [force] re-imports regardless — used by
  /// tests and by a future "rescan catalogue" action. Never throws: a failure
  /// is a [CatalogImportOutcome.failed] the caller can render.
  Future<CatalogImportOutcome> ensureImported({bool force = false}) async {
    final CatalogueStateRow? state = await _db.readCatalogueState();

    final String jsonText;
    try {
      jsonText = await _bundle.loadString(kCatalogueAssetPath);
    } catch (error) {
      // No catalogue, honestly. The UI must not show fake candidates.
      return CatalogImportOutcome.failed(
        'bundled catalogue asset unreadable: $error',
      );
    }

    final CatalogParseResult parsed = parseCatalogueBundle(jsonText);
    if (parsed is CatalogParseFailed) {
      final String summary = parsed.issues
          .take(5)
          .map((CatalogIssue issue) => issue.toString())
          .join('; ');
      return CatalogImportOutcome.failed(
        'bundle rejected (${parsed.issues.length} issues): $summary',
      );
    }

    final CatalogBundle bundle = (parsed as CatalogParseOk).bundle;
    final Map<PartFamily, int> counts = bundle.countsByFamily;

    if (!force && state != null && state.version >= bundle.version) {
      // Already current — report what exists without touching the rows.
      return CatalogImportOutcome.ok(
        bundle: bundle,
        imported: false,
        recordCounts: counts,
      );
    }

    try {
      await _db.replaceCatalogueBundle(
        version: bundle.version,
        sourceRows: <CatalogSourcesCompanion>[
          for (final CatalogSource source in bundle.sources)
            CatalogSourcesCompanion.insert(
              id: source.id,
              title: source.title,
              publisher: source.publisher,
              documentRef: source.documentRef,
              licenseNote: source.licenseNote,
              verificationStatus: source.verificationStatus.storageValue,
              createdAt: DateTime.now(),
              edition: Value<String?>(source.edition),
              url: Value<String?>(source.url),
              notes: Value<String?>(source.notes),
            ),
        ],
        recordRows: <PartSpecsCompanion>[
          for (final CatalogRecord record in bundle.records)
            _recordCompanion(record),
        ],
        now: DateTime.now(),
      );
    } catch (error) {
      return CatalogImportOutcome.failed('database import failed: $error');
    }

    return CatalogImportOutcome.ok(
      bundle: bundle,
      imported: true,
      recordCounts: counts,
    );
  }

  PartSpecsCompanion _recordCompanion(CatalogRecord record) {
    final CatalogDimensions d = record.dimensions;
    return PartSpecsCompanion.insert(
      id: record.id,
      family: record.family.storageValue,
      subtype: record.subtype,
      designation: record.designation,
      designationKey: record.designationKey,
      description: record.description,
      sourceId: record.sourceId,
      verificationStatus: record.verificationStatus.storageValue,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      manufacturer: Value<String?>(record.manufacturer),
      material: Value<String?>(record.material),
      variantSuffix: Value<String?>(record.variantSuffix),
      baseDesignation: Value<String?>(record.baseDesignation),
      sourceLocator: Value<String?>(record.sourceLocator),
      reviewNote: Value<String?>(record.reviewNote),
      boreM: Value<double?>(d.boreM),
      outerM: Value<double?>(d.outerM),
      widthM: Value<double?>(d.widthM),
      crossSectionM: Value<double?>(d.crossSectionM),
      majorDiaM: Value<double?>(d.majorDiaM),
      pitchM: Value<double?>(d.pitchM),
      tpi: Value<double?>(d.tpi),
      threadAngleDeg: Value<double?>(d.threadAngleDeg),
      tappingDrillM: Value<double?>(d.tappingDrillM),
      topWidthM: Value<double?>(d.topWidthM),
      profileHeightM: Value<double?>(d.profileHeightM),
      grooveAngleDeg: Value<double?>(d.grooveAngleDeg),
      lengthM: Value<double?>(d.lengthM),
      lengthConvention: Value<String?>(d.lengthConvention),
    );
  }

  // ── Reads the app uses ────────────────────────────────────────────────────

  Future<CatalogueStateRow?> currentState() => _db.readCatalogueState();

  Future<PartSpecRow?> byId(String id) => _db.getPartById(id);

  /// The domain record for a stable id, or null when it is not in the loaded
  /// bundle (retired record). What the detail screen renders.
  Future<CatalogRecord?> recordById(String id) async {
    final PartSpecRow? row = await _db.getPartById(id);
    return row == null ? null : recordFromRow(row);
  }

  Future<PartSpecRow?> byDesignation(String designation) =>
      _db.getPartByKey(designationKeyFor(designation));

  Future<List<PartSpecRow>> search(String query, {String? family}) =>
      _db.searchParts(key: designationKeyFor(query), family: family);

  Future<List<CatalogSourceRow>> sources() => _db.getAllSources();

  Future<CatalogSourceRow?> source(String id) => _db.getSourceById(id);

  // ── CandidateSource (what the matchers call) ─────────────────────────────

  @override
  Future<List<CatalogRecord>> candidates({
    required String family,
    double? boreM,
    double? outerM,
    double? widthM,
    double? crossSectionM,
    double? majorDiaM,
    double? pitchM,
    double? topWidthM,
    double? toleranceM,
    int limit = 500,
  }) async {
    final List<PartSpecRow> rows = await _db.loadFamilyForMatching(
      family: family,
      boreM: boreM,
      outerM: outerM,
      widthM: widthM,
      crossSectionM: crossSectionM,
      majorDiaM: majorDiaM,
      pitchM: pitchM,
      topWidthM: topWidthM,
      toleranceM: toleranceM,
      limit: limit,
    );
    return rows.map(recordFromRow).toList();
  }

  @override
  Future<CatalogRecord?> byDesignationKey(String designationKey) async {
    final PartSpecRow? row = await _db.getPartByKey(designationKey);
    return row == null ? null : recordFromRow(row);
  }

  @override
  Future<List<CatalogRecord>> familyRecords(String family,
      {int limit = 500}) async {
    final List<PartSpecRow> rows = await _db.loadFamilyForMatching(
      family: family,
      limit: limit,
    );
    return rows.map(recordFromRow).toList();
  }

  /// Drift row → domain record. One mapping, lossless: every column the
  /// tables define appears here, so a schema addition without a mapping
  /// addition is visible at review.
  static CatalogRecord recordFromRow(PartSpecRow row) {
    return CatalogRecord(
      id: row.id,
      family: PartFamily.tryParse(row.family) ?? PartFamily.bearing,
      subtype: row.subtype,
      designation: row.designation,
      designationKey: row.designationKey,
      description: row.description,
      dimensions: CatalogDimensions(
        boreM: row.boreM,
        outerM: row.outerM,
        widthM: row.widthM,
        crossSectionM: row.crossSectionM,
        majorDiaM: row.majorDiaM,
        pitchM: row.pitchM,
        tpi: row.tpi,
        threadAngleDeg: row.threadAngleDeg,
        tappingDrillM: row.tappingDrillM,
        topWidthM: row.topWidthM,
        profileHeightM: row.profileHeightM,
        grooveAngleDeg: row.grooveAngleDeg,
        lengthM: row.lengthM,
        lengthConvention: row.lengthConvention,
      ),
      sourceId: row.sourceId,
      sourceLocator: row.sourceLocator,
      verificationStatus:
          VerificationStatus.tryParse(row.verificationStatus) ??
              VerificationStatus.sourceReviewed,
      manufacturer: row.manufacturer,
      material: row.material,
      variantSuffix: row.variantSuffix,
      baseDesignation: row.baseDesignation,
      reviewNote: row.reviewNote,
    );
  }
}
