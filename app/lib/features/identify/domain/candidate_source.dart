/// The port matchers read the catalogue through.
///
/// `architecture.md`: numerical truth stays Flutter-free, and layers depend
/// on abstractions they own. Matchers run in pure Dart tests against a fake
/// implementing this interface; `CatalogRepository` is the production
/// implementation (a thin adapter over the Drift queries). Nothing here
/// imports Drift, Flutter or the database.
library;

import '../../catalog/domain/catalog_record.dart';

/// Bounded, family-scoped candidate loading plus exact-key lookup.
abstract class CandidateSource {
  /// Records of [family], optionally prefiltered in storage to an inclusive
  /// ±[toleranceM] band around each provided centre (canonical metres).
  /// Implementations must apply a hard [limit] and report truncation through
  /// the returned list's contract: exactly [limit] rows means "possibly
  /// truncated" to the caller.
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
    int limit,
  });

  /// The record whose normalised designation key equals [designationKey],
  /// or null. [designationKey] is produced by `designationKeyFor`.
  Future<CatalogRecord?> byDesignationKey(String designationKey);

  /// Every record of [family] — used only for small bundles (variant lookup
  /// after an exact hit, browse lists) and always bounded by [limit].
  Future<List<CatalogRecord>> familyRecords(String family, {int limit});
}
