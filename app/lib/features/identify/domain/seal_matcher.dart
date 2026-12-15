/// Seal identification: metric O-rings and TC oil seals.
///
/// Profiles decide the required fields (task §5): an O-ring is matched on
/// inside diameter × cross-section; an oil seal on inside diameter × outside
/// diameter × width. Dimensions are compared in canonical SI against the
/// user's tolerance band.
///
/// What this file deliberately does **not** do: infer temperature, fluid,
/// pressure or speed suitability from dimensions — those depend on material
/// and design, which the catalogue does not hold for these records, so the
/// result carries an explicit note instead of a claim.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'identify_types.dart';

/// One seal search.
class SealQuery {
  const SealQuery.oRing({
    required this.boreM,
    required this.crossSectionM,
    required this.toleranceM,
  })  : subtype = 'o-ring-metric',
        outerM = null,
        widthM = null;

  const SealQuery.oilSeal({
    required this.boreM,
    required this.outerM,
    required this.widthM,
    required this.toleranceM,
  })  : subtype = 'oil-seal-tc',
        crossSectionM = null;

  /// Which profile family the user selected — fields depend on it.
  final String subtype;

  /// Inside diameter (shaft/bore) — both profiles.
  final double? boreM;
  final double? crossSectionM; // O-ring CS
  final double? outerM; // oil seal OD
  final double? widthM; // oil seal width
  final double toleranceM;
}

class SealMatcher {
  const SealMatcher(this._source);

  final CandidateSource _source;

  static const String family = 'seal';
  static const String suitabilityNote =
      'Dimensions identify the size only — material, temperature, fluid and '
      'speed suitability are not established by this catalogue.';

  Future<MatchResult> find(SealQuery query) async {
    final double? bore = query.boreM;
    if (bore == null) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation: 'Enter the inside diameter to search.',
      );
    }
    if (query.subtype == 'o-ring-metric' && query.crossSectionM == null) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation:
            'Enter the cross-section (cord diameter) of the O-ring.',
      );
    }
    if (query.subtype == 'oil-seal-tc' &&
        (query.outerM == null || query.widthM == null)) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation:
            'Enter the outside diameter and the width of the oil seal.',
      );
    }

    final List<CatalogRecord> pool = await _source.candidates(
      family: family,
      boreM: bore,
      outerM: query.outerM,
      widthM: query.widthM,
      crossSectionM: query.crossSectionM,
      toleranceM: query.toleranceM,
      limit: 500,
    );

    final List<RankedCandidate> matches = <RankedCandidate>[];
    for (final CatalogRecord record in pool) {
      if (record.subtype != query.subtype) continue;
      final CatalogDimensions d = record.dimensions;
      if (d.boreM == null) continue;
      if (!withinTolerance(bore, d.boreM!, query.toleranceM)) continue;

      final List<String> reasons = <String>[
        'Inside diameter within ±${_mm(query.toleranceM)} mm',
      ];

      if (query.subtype == 'o-ring-metric') {
        final double? cs = query.crossSectionM;
        if (cs == null || d.crossSectionM == null) continue;
        if (!withinTolerance(cs, d.crossSectionM!, query.toleranceM)) continue;
        reasons.add('Cross-section within ±${_mm(query.toleranceM)} mm');
      } else {
        final double? od = query.outerM;
        final double? width = query.widthM;
        if (od == null || d.outerM == null) continue;
        if (width == null || d.widthM == null) continue;
        if (!withinTolerance(od, d.outerM!, query.toleranceM)) continue;
        if (!withinTolerance(width, d.widthM!, query.toleranceM)) continue;
        reasons.add('Outside diameter within ±${_mm(query.toleranceM)} mm');
        reasons.add('Width within ±${_mm(query.toleranceM)} mm');
      }

      matches.add(RankedCandidate(
        record: record,
        quality: MatchQuality.dimensional,
        deltaMm: deltaMm(
          record: record,
          boreM: bore,
          crossSectionM: query.crossSectionM,
          outerM: query.outerM,
          widthM: query.widthM,
        ),
        reasons: reasons,
      ));
    }

    final List<RankedCandidate> ranked = rankCandidates(matches);
    if (ranked.isEmpty) {
      final String entered = query.subtype == 'o-ring-metric'
          ? 'ID ${_mm(bore)} mm × CS ${_mm(query.crossSectionM ?? 0)} mm'
          : 'ID ${_mm(bore)} mm × OD ${_mm(query.outerM ?? 0)} mm × W '
              '${_mm(query.widthM ?? 0)} mm';
      return MatchResult(
        candidates: const <RankedCandidate>[],
        truncated: pool.length >= 500,
        noMatchExplanation:
            'No ${query.subtype == 'o-ring-metric' ? 'O-ring' : 'oil seal'} '
            'size matches $entered within ±${_mm(query.toleranceM)} mm. '
            'Check the measurement (O-rings measure free, uncompressed) and '
            'the units. This catalogue compiles only the listed size series.',
      );
    }

    return MatchResult(
      candidates: ranked,
      truncated: pool.length >= 500,
      notes: const <String>[suitabilityNote],
    );
  }
}

String _mm(double metres) {
  final double mm = metres * 1000;
  String fixed = mm.toStringAsFixed(2);
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return fixed;
}
