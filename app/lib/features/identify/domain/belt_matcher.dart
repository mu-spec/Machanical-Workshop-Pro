/// Belt identification: profile geometry from the compiled standards.
///
/// The honest boundary (blocker B-CAT-BELT, documented in the source
/// register): this bundle contains **profile records only** — top width,
/// section height, groove angle. Individual belt length series and the
/// inside/outside/effective/pitch conversion constants are not compiled, so:
///
///  * a length the user enters is preserved, shown and *never converted* —
///    converting without a verified family relationship would fabricate a
///    dimension;
///  * when a length is supplied, the result carries an explicit note that
///    length could not be verified against this catalogue;
///  * a length-only search (no profile, no top width) cannot honestly match
///    anything and says so, returning the input untouched for editing.
///
/// Profiles are matched on top width (± tolerance) or exactly on designation
/// (`SPZ`, `A`, …). No pulley/drive calculations — Phase 03.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'identify_types.dart';

/// One belt search.
class BeltQuery {
  const BeltQuery({
    this.profileDesignation,
    this.topWidthM,
    this.lengthM,
    this.lengthConvention,
    required this.toleranceM,
  });

  /// Exact profile designation when the user picked one (`SPZ`, `A`…).
  final String? profileDesignation;

  /// Measured belt top width (canonical metres).
  final double? topWidthM;

  /// Measured length as entered — never converted here.
  final double? lengthM;

  /// Which published convention the length was measured against
  /// (`inside`, `outside`, `effective`, `pitch`).
  final String? lengthConvention;

  final double toleranceM;

  bool get hasProfile => (profileDesignation ?? '').trim().isNotEmpty;
  bool get hasWidth => topWidthM != null;
  bool get hasLength => lengthM != null;
}

class BeltMatcher {
  const BeltMatcher(this._source);

  final CandidateSource _source;

  static const String family = 'belt';
  static const String lengthNote =
      'Belt length could not be verified: this catalogue holds profile '
      'geometry only, and length conventions (inside / outside / effective / '
      'pitch) are never converted without a verified family relationship. '
      'Check the length against the belt maker\'s table for the matched '
      'profile.';

  Future<MatchResult> find(BeltQuery query) async {
    if (!query.hasProfile && !query.hasWidth) {
      if (query.hasLength) {
        return const MatchResult(
          candidates: <RankedCandidate>[],
          noMatchExplanation:
              'A length alone cannot identify a belt in this catalogue: '
              'length series are not compiled and conventions are never '
              'converted without a verified source. Choose a profile or '
              'enter the measured top width to identify the section.',
        );
      }
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation:
            'Choose a belt profile or enter the measured top width.',
      );
    }

    final List<CatalogRecord> pool = await _source.candidates(
      family: family,
      topWidthM: query.topWidthM,
      toleranceM: query.hasWidth ? query.toleranceM : null,
      limit: 500,
    );

    final String wanted =
        designationKeyFor(query.profileDesignation ?? '').trim();

    final List<RankedCandidate> matches = <RankedCandidate>[];
    for (final CatalogRecord record in pool) {
      final CatalogDimensions d = record.dimensions;

      if (wanted.isNotEmpty) {
        if (record.designationKey != wanted) continue;
      }
      if (query.hasWidth) {
        if (d.topWidthM == null) continue;
        if (!withinTolerance(query.topWidthM!, d.topWidthM!, query.toleranceM)) {
          continue;
        }
      }

      final List<String> reasons = <String>[
        if (wanted.isNotEmpty && record.designationKey == wanted)
          'Exact profile designation',
        if (query.hasWidth && d.topWidthM != null)
          'Top width within ±${_mm(query.toleranceM)} mm',
        if (d.profileHeightM != null)
          'Section height ${_mm(d.profileHeightM!)} mm',
        if (d.grooveAngleDeg != null)
          'Groove angle ${_trim(d.grooveAngleDeg!)}°',
      ];

      matches.add(RankedCandidate(
        record: record,
        quality: wanted.isNotEmpty && record.designationKey == wanted
            ? MatchQuality.exact
            : MatchQuality.dimensional,
        deltaMm: deltaMm(
          record: record,
          topWidthM: query.topWidthM,
        ),
        reasons: reasons,
      ));
    }

    final List<RankedCandidate> ranked = rankCandidates(matches);

    if (ranked.isEmpty) {
      final String entered = <String>[
        if (query.hasProfile) 'profile "${query.profileDesignation}"',
        if (query.hasWidth) 'top width ${_mm(query.topWidthM!)} mm',
        if (query.hasLength)
          'length ${_mm(query.lengthM!)} mm (${query.lengthConvention ?? 'no convention stated'})',
      ].join(', ');
      return MatchResult(
        candidates: const <RankedCandidate>[],
        truncated: pool.length >= 500,
        noMatchExplanation:
            'No belt profile matches $entered within ±${_mm(query.toleranceM)} '
            'mm. Check the top width measurement (across the belt top, not '
            'the cord), review the units, or pick the profile directly. '
            'Only the compiled profiles are available.',
      );
    }

    return MatchResult(
      candidates: ranked,
      truncated: pool.length >= 500,
      notes: <String>[
        if (query.hasLength) lengthNote,
        'Matched on profile geometry — pulley transmission calculations are '
            'not part of identification.',
      ],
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

String _trim(double value) {
  String text = value.toStringAsFixed(2);
  if (text.contains('.')) {
    text = text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return text;
}
