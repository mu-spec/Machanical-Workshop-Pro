/// Bearing identification — dimension search and designation search.
///
/// Scope and honesty rules baked in here:
///
///  * only records the catalogue validated for the `bearing` family are
///    considered — never a cross-family guess (an NU204 with the same
///    envelope is returned *as an NU204*, with its type stated, never as a
///    substitute for a 6204);
///  * tolerance is applied per dimension against canonical SI values with the
///    user's ± band (unit-normalised: the band is converted before compare);
///  * ranking follows `identify_types.dart` — documented, deterministic,
///    no confidence percentages;
///  * suffix variants are surfaced only as [MatchQuality.related] and only
///    when their base designation was found — suffixes are never assumed
///    interchangeable across manufacturers.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'identify_types.dart';

/// Normalisation shared with the catalogue domain — one definition, re-exported
/// here for matcher call sites.
String designationKeyForLookup(String raw) => designationKeyFor(raw);

/// One bearing search, ready to validate and run.
class BearingQuery {
  const BearingQuery.byDimension({
    required this.boreM,
    required this.outerM,
    required this.widthM,
    required this.toleranceM,
  })  : designation = null,
        suffix = null,
        byDesignation = false;

  const BearingQuery.byDesignation({
    required this.designation,
    this.suffix,
  })  : boreM = null,
        outerM = null,
        widthM = null,
        toleranceM = null,
        byDesignation = true;

  /// Dimension mode inputs (canonical metres).
  final double? boreM;
  final double? outerM;
  final double? widthM;
  final double? toleranceM;

  /// Designation mode inputs.
  final String? designation;
  final String? suffix;

  final bool byDesignation;
}

class BearingMatcher {
  const BearingMatcher(this._source);

  final CandidateSource _source;

  static const String family = 'bearing';

  /// Returns genuine candidates or an honest unmatched result. Never throws
  /// for "no data" — an empty source is an empty result with explanation.
  Future<MatchResult> find(BearingQuery query) async {
    if (query.byDesignation) {
      return _findByDesignation(query);
    }
    return _findByDimension(query);
  }

  Future<MatchResult> _findByDimension(BearingQuery query) async {
    final double? tolerance = query.toleranceM;
    final List<CatalogRecord> pool = await _source.candidates(
      family: family,
      boreM: query.boreM,
      outerM: query.outerM,
      widthM: query.widthM,
      toleranceM: tolerance,
      limit: 500,
    );

    final List<RankedCandidate> matches = <RankedCandidate>[];
    for (final CatalogRecord record in pool) {
      final CatalogDimensions d = record.dimensions;
      bool allIn = true;
      final List<String> evidence = <String>[];

      void check(String label, double? entered, double? stored) {
        if (entered == null || stored == null) return;
        if (tolerance == null || !withinTolerance(entered, stored, tolerance)) {
          allIn = false;
          return;
        }
        evidence.add('$label within ±${_mmText(tolerance)} mm');
      }

      check('d', query.boreM, d.boreM);
      check('D', query.outerM, d.outerM);
      check('B', query.widthM, d.widthM);

      // A record missing a dimension the user entered cannot be confirmed
      // against it — skip rather than silently ignore the field.
      if (query.boreM != null && d.boreM == null) continue;
      if (query.outerM != null && d.outerM == null) continue;
      if (query.widthM != null && d.widthM == null) continue;
      if (!allIn) continue;

      matches.add(RankedCandidate(
        record: record,
        quality: MatchQuality.dimensional,
        deltaMm: deltaMm(
          record: record,
          boreM: query.boreM,
          outerM: query.outerM,
          widthM: query.widthM,
        ),
        reasons: evidence,
      ));
    }

    final bool truncated = pool.length >= 500;
    final List<RankedCandidate> ranked = rankCandidates(matches);

    if (ranked.isEmpty) {
      return MatchResult(
        candidates: const <RankedCandidate>[],
        truncated: truncated,
        noMatchExplanation:
            'No bearing in the catalogue matches ${_enteredSummary(query)} '
            'within the selected tolerance. Check the dimensions, review the '
            'units, or try the exact designation. The catalogue covers the '
            'compiled families only — other families may be unavailable.',
      );
    }

    // Cluster note: identical envelopes read better with an explicit line
    // when a base + variants group was returned.
    final List<String> notes = <String>[];
    if (ranked.length > 1) {
      final int variants =
          ranked.where((RankedCandidate c) => c.quality == MatchQuality.related ||
              c.record.baseDesignation != null).length;
      if (variants > 0) {
        notes.add('Same dimensions, different closure/type — compare before '
            'substituting.');
      }
    }

    return MatchResult(
      candidates: ranked,
      truncated: truncated,
      notes: notes,
    );
  }

  Future<MatchResult> _findByDesignation(BearingQuery query) async {
    final String raw = (query.designation ?? '').trim();
    if (raw.isEmpty) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation: 'Enter a part designation to search.',
      );
    }

    final CatalogRecord? exact = await _source.byDesignationKey(
      designationKeyForLookup(raw),
    );

    if (exact == null) {
      // Prefix fallback: a designation prefix gives the user something
      // honest to correct toward, labelled as partial — dimensions were NOT
      // compared, so this is never a dimensional or exact match.
      final List<CatalogRecord> records =
          await _source.familyRecords(family, limit: 500);
      final String prefix = designationKeyForLookup(raw);
      final List<RankedCandidate> partial = <RankedCandidate>[
        for (final CatalogRecord record in records)
          if (record.designationKey.startsWith(prefix))
            RankedCandidate(
              record: record,
              quality: MatchQuality.partialDesignation,
              deltaMm: 0,
              reasons: <String>['Designation starts with "$raw"'],
            ),
      ];
      final List<RankedCandidate> ranked = rankCandidates(partial);
      if (ranked.isEmpty) {
        return MatchResult(
          candidates: const <RankedCandidate>[],
          noMatchExplanation:
              'No catalogue record with designation "$raw". Check the '
              'marking (suffixes like 2RS and ZZ are part of the '
              'designation) or search by dimensions instead.',
        );
      }
      return MatchResult(candidates: ranked);
    }

    // Suffix filter: when the user typed a suffix, only closure-matching
    // variants survive — never assume a different suffix is equivalent.
    List<RankedCandidate> candidates = relatedVariantCandidates(
      exact: exact,
      familyRecords: await _source.familyRecords(family, limit: 500),
    );
    final String suffix = (query.suffix ?? '').trim();
    if (suffix.isNotEmpty) {
      final String want = suffix.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
      candidates = candidates.where((RankedCandidate c) {
        final String have = (c.record.variantSuffix ?? '')
            .toUpperCase()
            .replaceAll(RegExp(r'[^A-Z0-9]'), '');
        // The base (open) record matches an explicit "open"/"none" request.
        final bool openRequest =
            want == 'OPEN' || want == 'NONE' || want == 'O';
        if (openRequest) return have.isEmpty;
        return have == want;
      }).toList();
      if (candidates.isEmpty) {
        return MatchResult(
          candidates: const <RankedCandidate>[],
          noMatchExplanation:
              '"$raw" exists in the catalogue, but no variant with suffix '
              '"$suffix" is compiled. Suffixes are manufacturer-specific — '
              'the variant you need may be listed under a different maker\'s '
              'marking and is honestly unavailable here.',
        );
      }
    }

    return MatchResult(candidates: rankCandidates(candidates));
  }
}

String _mmText(double metres) {
  final double mm = metres * 1000;
  String fixed = mm.toStringAsFixed(3);
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return fixed;
}

String _enteredSummary(BearingQuery query) {
  final List<String> parts = <String>[
    if (query.boreM != null) 'd ${_mmText(query.boreM!)} mm',
    if (query.outerM != null) 'D ${_mmText(query.outerM!)} mm',
    if (query.widthM != null) 'B ${_mmText(query.widthM!)} mm',
  ];
  return parts.join(' × ');
}
