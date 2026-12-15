/// Saving candidates: snapshot construction and the write helpers.
///
/// The snapshot is the contract (task §14): what the catalogue said, under
/// which bundle version, at the moment the user saved it. A later catalogue
/// update must not be able to alter that — so the row stores its own copy of
/// designation, description, dimensions, provenance and version, and the live
/// `partId` is only a *bonus* lookup, never the source of truth for display
/// once saved.
///
/// Snapshot JSON is small and bounded (a few hundred bytes), well inside the
/// 8 MB backup limit that already bounds the whole file.
library;

import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/units/display_rounding.dart';
import '../../../core/units/length.dart';
import '../../../core/utils/id.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../../settings/domain/unit_system.dart';

/// The catalogue bundle version the current app ships — stamped into every
/// snapshot. Read from the imported bundle, not hard-coded, so a data-only
/// bundle bump cannot leave stale stamps behind.
final FutureProvider<int> catalogueVersionProvider = FutureProvider<int>(
  (Ref ref) async {
    final CatalogImportOutcome outcome =
        await ref.watch(catalogueSeedProvider.future);
    return outcome.bundle?.version ?? 0;
  },
  name: 'catalogueVersion',
);

/// One saved reference's snapshot payload.
class PartSnapshot {
  const PartSnapshot({
    required this.partId,
    required this.designation,
    required this.family,
    required this.description,
    required this.sourceId,
    required this.sourceLocator,
    required this.verificationStatus,
    required this.reviewNote,
    required this.variantSuffix,
    required this.dimensions,
    required this.catalogueVersion,
  });

  final String partId;
  final String designation;
  final PartFamily family;
  final String description;
  final String sourceId;
  final String? sourceLocator;
  final String verificationStatus;
  final String? reviewNote;
  final String? variantSuffix;
  final CatalogDimensions dimensions;
  final int catalogueVersion;

  Map<String, Object?> toJson() => <String, Object?>{
        'partId': partId,
        'designation': designation,
        'family': family.storageValue,
        'description': description,
        'sourceId': sourceId,
        'sourceLocator': sourceLocator,
        'verificationStatus': verificationStatus,
        'reviewNote': reviewNote,
        'variantSuffix': variantSuffix,
        'dimensions': dimensions.toJson(),
        'catalogueVersion': catalogueVersion,
      };

  /// One line of stored geometry for the saved-reference card: every
  /// dimension the snapshot actually carries, nothing invented.
  String get specSummary {
    final CatalogDimensions d = dimensions;
    final List<String> parts = <String>[];
    void addMm(String label, double? metres) {
      if (metres == null) return;
      parts.add('$label ${formatDecimal(metres * 1000.0, decimals: 3)} mm');
    }
    void addDeg(String label, double? value) {
      if (value == null) return;
      parts.add('$label ${formatDecimal(value, decimals: 2)}°');
    }
    addMm('bore', d.boreM);
    addMm('outer', d.outerM);
    addMm('width', d.widthM);
    addMm('cross-section', d.crossSectionM);
    addMm('major dia', d.majorDiaM);
    addMm('pitch', d.pitchM);
    addMm('tapping drill', d.tappingDrillM);
    addMm('top width', d.topWidthM);
    addMm('section height', d.profileHeightM);
    if (d.tpi != null) {
      parts.add('TPI ${formatDecimal(d.tpi!, decimals: 2)}');
    }
    addDeg('thread angle', d.threadAngleDeg);
    addDeg('groove angle', d.grooveAngleDeg);
    if (d.lengthM != null) {
      final String convention =
          d.lengthConvention == null ? '' : ' (${d.lengthConvention})';
      parts.add(
          'length ${formatDecimal(d.lengthM! * 1000.0, decimals: 3)} mm$convention');
    }
    if (parts.isEmpty) return 'No dimensions stored in this snapshot.';
    return parts.join(' · ');
  }

  static PartSnapshot? tryParse(String jsonText) {
    try {
      final Object? decoded = jsonDecode(jsonText);
      if (decoded is! Map<String, Object?>) return null;
      final Map<String, Object?> map = decoded;
      final String? familyRaw = map['family'] as String?;
      final PartFamily family =
          familyRaw == null ? PartFamily.bearing : (PartFamily.tryParse(familyRaw) ?? PartFamily.bearing);
      final Object? dimsRaw = map['dimensions'];
      final Map<String, Object?> dims =
          dimsRaw is Map<String, Object?> ? dimsRaw : <String, Object?>{};
      double? numOf(String key) {
        final Object? v = dims[key];
        return v is num ? v.toDouble() : null;
      }

      return PartSnapshot(
        partId: map['partId'] as String? ?? '',
        designation: map['designation'] as String? ?? '',
        family: family,
        description: map['description'] as String? ?? '',
        sourceId: map['sourceId'] as String? ?? '',
        sourceLocator: map['sourceLocator'] as String?,
        verificationStatus:
            map['verificationStatus'] as String? ?? 'source-reviewed',
        reviewNote: map['reviewNote'] as String?,
        variantSuffix: map['variantSuffix'] as String?,
        dimensions: CatalogDimensions(
          boreM: numOf('boreM'),
          outerM: numOf('outerM'),
          widthM: numOf('widthM'),
          crossSectionM: numOf('crossSectionM'),
          majorDiaM: numOf('majorDiaM'),
          pitchM: numOf('pitchM'),
          tpi: numOf('tpi'),
          threadAngleDeg: numOf('threadAngleDeg'),
          tappingDrillM: numOf('tappingDrillM'),
          topWidthM: numOf('topWidthM'),
          profileHeightM: numOf('profileHeightM'),
          grooveAngleDeg: numOf('grooveAngleDeg'),
          lengthM: numOf('lengthM'),
          lengthConvention: map['lengthConvention'] as String?,
        ),
        catalogueVersion: (map['catalogueVersion'] as num?)?.toInt() ?? 0,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

/// Builds the row that records a save. Ids are caller-generated UUIDs
/// (same rule as projects) so exports and associations stay stable.
SavedPartsCompanion buildSavedPart({
  required CatalogRecord record,
  required int catalogueVersion,
  required DateTime now,
  String? note,
}) {
  final PartSnapshot snapshot = PartSnapshot(
    partId: record.id,
    designation: record.designation,
    family: record.family,
    description: record.description,
    sourceId: record.sourceId,
    sourceLocator: record.sourceLocator,
    verificationStatus: record.verificationStatus.storageValue,
    reviewNote: record.reviewNote,
    variantSuffix: record.variantSuffix,
    dimensions: record.dimensions,
    catalogueVersion: catalogueVersion,
  );

  return SavedPartsCompanion.insert(
    id: newUuidV4(),
    partId: record.id,
    designation: record.designation,
    family: record.family.storageValue,
    description: record.description,
    specSnapshotJson: jsonEncode(snapshot.toJson()),
    catalogueVersion: catalogueVersion,
    createdAt: now,
    updatedAt: now,
    note: Value<String?>(note),
  );
}

/// Preferred display unit for a system — the wiring the task requires
/// (persisted `UnitSystem` → every Phase 02 input and display).
LengthUnit defaultLengthUnitFor(UnitSystem system) => switch (system) {
      UnitSystem.metric => LengthUnit.millimetre,
      UnitSystem.imperial => LengthUnit.inch,
    };
