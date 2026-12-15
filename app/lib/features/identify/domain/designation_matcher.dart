/// Designation-based identification for a single family — the scanner's
/// route for the families that do not have a dedicated matcher.
///
/// Same discipline as the bearing matcher, mirrored for `fastener`, `seal`
/// and `fitting`:
///
///  * the exact record (normalised key, `designationKeyFor`) wins, plus its
///    suffix variants when the family compiles them — a base designation
///    honestly surfaces its variants as [MatchQuality.related];
///  * when the exact record exists in *another* family, that is said out
///    loud rather than returned as the winner — the user chose this family
///    and the scanner must not pretend otherwise;
///  * when nothing is exact, a prefix-scoped partial fallback is offered
///    clearly labelled as a partial designation (dimensions were NOT
///    compared — never presented as a dimensional or exact match);
///  * a scan never reports a dimension that is not in the catalogue.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'identify_types.dart';

/// One designation search scoped to [family].
class DesignationMatcher {
  const DesignationMatcher(this._source, {required this.family});

  final CandidateSource _source;

  /// `fastener`, `seal` or `fitting` — the families this matcher serves.
  final String family;

  Future<MatchResult> find(String raw) async {
    final String input = raw.trim();
    if (input.isEmpty) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation: 'Enter a marking to search.',
      );
    }

    final String key = designationKeyFor(input).trim();
    final CatalogRecord? exact =
        await _source.byDesignationKey(key);

    if (exact != null && exact.family.storageValue == family) {
      final List<CatalogRecord> records =
          await _source.familyRecords(family, limit: 500);
      return MatchResult(
        candidates: rankCandidates(relatedVariantCandidates(
          exact: exact,
          familyRecords: records,
        )),
      );
    }

    // The exact record exists in another family — say so honestly.
    if (exact != null) {
      return MatchResult(
        candidates: const <RankedCandidate>[],
        noMatchExplanation:
            '"$input" exists in the catalogue, but as a ${exact.family.storageValue} '
            'record, not a $family. Change the family above to ${exact.family.storageValue} '
            'to search that match exactly.',
      );
    }

    // Nothing exact: a prefix-scoped partial fallback, honestly labelled.
    final List<CatalogRecord> records =
        await _source.familyRecords(family, limit: 500);
    final List<RankedCandidate> partial = <RankedCandidate>[
      for (final CatalogRecord record in records)
        if (record.designationKey.startsWith(key))
          RankedCandidate(
            record: record,
            quality: MatchQuality.partialDesignation,
            deltaMm: 0,
            reasons: <String>['Designation starts with "$input"'],
          ),
    ];
    final List<RankedCandidate> ranked = rankCandidates(partial);
    if (ranked.isEmpty) {
      return MatchResult(
        candidates: const <RankedCandidate>[],
        noMatchExplanation:
            'No $family record in the catalogue carries a designation '
            'matching "$input". Check the marking (suffixes and case belong to '
            'the designation), change the family above, or enter the '
            'measurements in the finder.',
      );
    }
    return MatchResult(candidates: ranked);
  }
}
