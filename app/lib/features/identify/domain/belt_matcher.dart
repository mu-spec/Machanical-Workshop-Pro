/// Belt identification: profile geometry from the compiled standards, with
/// ISO 4184 length conversion for the compiled profiles.
///
/// The catalogue holds **profile records only** — top width, section height,
/// groove angle — and there are no per-profile length series (the conversion
/// constants are part of the length module, not of the records). What that
/// means:
///
///  * a length the user enters is echoed exactly as entered — it is never
///    silently reinterpreted through an unverified basis;
///  * when a profile is selected, the result carries a note stating what that
///    length means on each of the published bases for that profile (ISO 4184);
///  * a length-only search (no profile, no top width) cannot honestly match
///    a profile — a length is valid on every profile — and says so.
///
/// Profiles are matched on top width (± tolerance) or exactly on designation
/// (`SPZ`, `A`, …). No pulley/drive calculations — Phase 03.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'belt_lengths.dart';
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

  /// Measured length as entered. The matcher does not rewrite it; it only
  /// echoes it and (when a profile is compiled) states its conversions.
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
      'Length is echoed exactly as you entered it (the convention you chose); '
      'the catalogue holds profile geometry, not a length series. Conversion '
      'between the published bases for the chosen profile is shown below.';

  Future<MatchResult> find(BeltQuery query) async {
    if (!query.hasProfile && !query.hasWidth) {
      if (query.hasLength) {
        return const MatchResult(
          candidates: <RankedCandidate>[],
          noMatchExplanation:
              'A length alone cannot identify a profile: the same length is valid on every '
              'profile. Choose a profile or enter the measured top width — '
              'if a profile is chosen, the length is then converted on screen.',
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

    final List<String> notes = <String>[
      if (query.hasLength) lengthNote,
      'Matched on profile geometry — pulley transmission calculations are '
          'not part of identification.',
    ];

    if (query.hasLength) {
      final BeltLengthConvention? from =
          BeltLengthConvention.tryParse(query.lengthConvention);
      if (from != null && query.hasProfile &&
          BeltLengthConversion.isConvertible(query.profileDesignation!)) {
        final String profile = query.profileDesignation!.trim().toUpperCase();
        final List<String> converted = <String>[];
        for (final BeltLengthConvention to in BeltLengthConvention.values) {
          final double? v = BeltLengthConversion.convert(
            profile: profile,
            from: from,
            to: to,
            valueM: query.lengthM!,
          );
          if (v == null) continue;
          final String note = to == from ? '(you entered this one)' : '';
          converted.add('${to.shortLabel} ${_mm(v)} mm $note'.trim());
        }
        if (converted.isNotEmpty) {
          notes.add(
              'Length as entered: ${_mm(query.lengthM!)} mm (${from.shortLabel}). '
              'For profile $profile — ${converted.join(', ')}.');
        }
      }
    }

    return MatchResult(
      candidates: ranked,
      truncated: pool.length >= 500,
      notes: notes,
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
