/// The catalogue domain: plain models and enums, no Drift, no Flutter.
///
/// Separating this from the tables lets the importer validate a bundle with
/// zero database access (which is what makes the validation unit-testable
/// against JSON fixtures) and lets matchers run on records without a query
/// builder in scope.
library;

/// The five mechanically supported families. Anything else is rejected at
/// import time — an unknown family would be a record the finder cannot
/// honestly search.
enum PartFamily {
  bearing('bearing', 'Bearings'),
  fastener('fastener', 'Fasteners & threads'),
  seal('seal', 'Seals & O-rings'),
  belt('belt', 'Belts'),
  fitting('fitting', 'Fittings');

  const PartFamily(this.storageValue, this.label);

  /// Value stored in `part_specs.family` — kept explicit so the SQL CHECK
  /// and this enum cannot drift apart silently.
  final String storageValue;

  /// Display label for the identify dashboard (m19).
  final String label;

  static PartFamily? tryParse(String raw) {
    for (final PartFamily family in values) {
      if (family.storageValue == raw) return family;
    }
    return null;
  }
}

/// Verification status of a source or record.
///
/// The honest ladder: `sourceReviewed` is what this whole build can earn
/// (a human cross-checked the record against the cited public source during
/// compilation). `technicallySignedOff` requires a *named* technical reviewer
/// approving catalogue data — PRD blocker B2, so no production record may
/// carry it yet. `fixture` exists only for `test/fixtures/` bundles and is
/// refused by the production importer.
enum VerificationStatus {
  sourceReviewed('source-reviewed'),
  technicallySignedOff('technically-signed-off'),
  fixture('fixture');

  const VerificationStatus(this.storageValue);

  final String storageValue;

  static VerificationStatus? tryParse(String raw) {
    for (final VerificationStatus status in values) {
      if (status.storageValue == raw) return status;
    }
    return null;
  }
}

/// One provenance source (a standard or citable public reference).
class CatalogSource {
  const CatalogSource({
    required this.id,
    required this.title,
    required this.publisher,
    required this.documentRef,
    required this.licenseNote,
    required this.verificationStatus,
    this.edition,
    this.url,
    this.notes,
  });

  final String id;
  final String title;
  final String publisher;
  final String? edition;
  final String documentRef;
  final String? url;
  final String licenseNote;
  final VerificationStatus verificationStatus;
  final String? notes;
}

/// Dimensions of one record, canonical SI (metres), null where the family
/// does not use that dimension. Mirrors the `part_specs` columns 1:1 so the
/// repository mapping cannot lose anything.
class CatalogDimensions {
  const CatalogDimensions({
    this.boreM,
    this.outerM,
    this.widthM,
    this.crossSectionM,
    this.majorDiaM,
    this.pitchM,
    this.tpi,
    this.threadAngleDeg,
    this.tappingDrillM,
    this.topWidthM,
    this.profileHeightM,
    this.grooveAngleDeg,
    this.lengthM,
    this.lengthConvention,
  });

  final double? boreM;
  final double? outerM;
  final double? widthM;
  final double? crossSectionM;
  final double? majorDiaM;
  final double? pitchM;
  final double? tpi;
  final double? threadAngleDeg;
  final double? tappingDrillM;
  final double? topWidthM;
  final double? profileHeightM;
  final double? grooveAngleDeg;
  final double? lengthM;
  final String? lengthConvention;

  Map<String, Object?> toJson() => <String, Object?>{
        'boreM': boreM,
        'outerM': outerM,
        'widthM': widthM,
        'crossSectionM': crossSectionM,
        'majorDiaM': majorDiaM,
        'pitchM': pitchM,
        'tpi': tpi,
        'threadAngleDeg': threadAngleDeg,
        'tappingDrillM': tappingDrillM,
        'topWidthM': topWidthM,
        'profileHeightM': profileHeightM,
        'grooveAngleDeg': grooveAngleDeg,
        'lengthM': lengthM,
        'lengthConvention': lengthConvention,
      };
}

/// One catalogue record as the bundle carries it (post-conversion, metres).
class CatalogRecord {
  const CatalogRecord({
    required this.id,
    required this.family,
    required this.subtype,
    required this.designation,
    required this.designationKey,
    required this.description,
    required this.dimensions,
    required this.sourceId,
    required this.verificationStatus,
    this.manufacturer,
    this.material,
    required this.variantSuffix,
    required this.baseDesignation,
    this.sourceLocator,
    this.reviewNote,
  });

  final String id;
  final PartFamily family;
  final String subtype;
  final String designation;

  /// Pre-normalised by the importer via [designationKeyFor] — never taken
  /// from the file on trust.
  final String designationKey;
  final String description;
  final String? manufacturer;
  final String? material;
  final String? variantSuffix;
  final String? baseDesignation;
  final CatalogDimensions dimensions;
  final String sourceId;
  final String? sourceLocator;
  final VerificationStatus verificationStatus;
  final String? reviewNote;
}

/// Builds the normalised lookup key for a designation.
///
/// Upper-cases and strips the separators people type inconsistently
/// (`-`, ` `, `·`, `×`/`x` used as a size separator is *kept* as `X` because
/// `M6x1` and `M6×1` must agree). Dots survive (`2.5` is meaningful),
/// slashes survive (`G1/2`). The result is what `idx_part_specs_designation_key`
/// indexes and what exact-match lookups compare.
String designationKeyFor(String designation) {
  final String upper = designation.toUpperCase().trim();
  final StringBuffer buffer = StringBuffer();
  for (final int code in upper.codeUnits) {
    final String char = String.fromCharCode(code);
    switch (char) {
      case '-' || ' ' || '·' || '_' || '\t':
        continue; // separators vanish: 6204-2RS → 62042RS
      case '×':
        buffer.write('X');
      default:
        buffer.write(char);
    }
  }
  return buffer.toString();
}
