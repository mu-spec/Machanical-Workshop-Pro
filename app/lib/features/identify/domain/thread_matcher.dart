/// Thread identification for **fasteners** and **fittings** — one matcher,
/// two families, never mixed.
///
/// The task's thread rules, implemented literally:
///
///  * pitch ↔ TPI conversion is exact (`pitch = 0.0254 / tpi`, by definition
///    of the inch) and runs in both directions, so a user may measure pitch
///    in mm on a UNC bolt or read TPI off a chart for a metric thread;
///  * comparison happens in **pitch space** (canonical metres) so metric and
///    unified records compete on one axis;
///  * the profile/standard selection is a hard filter — a BSP fitting is
///    never returned for a fastener search and vice versa (no cross-family
///    inference);
///  * results state thread form, angle and sealing method as *facts* — there
///    is no compatibility, pressure, torque or load claim anywhere in this
///    file.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import 'candidate_source.dart';
import 'identify_types.dart';

/// The thread standards the two families expose, as subtype storage values.
abstract final class ThreadStandards {
  static const String metricCoarse = 'metric-coarse';
  static const String metricFine = 'metric-fine';
  static const String unc = 'unc';
  static const String unf = 'unf';
  static const String bspParallel = 'bsp-parallel';
  static const String bspTapered = 'bsp-tapered';
  static const String npt = 'npt';
  static const String jic = 'jic';

  /// Standards belonging to a family — the cross-family guard.
  static const Map<String, List<String>> byFamily = <String, List<String>>{
    'fastener': <String>[metricCoarse, metricFine, unc, unf],
    'fitting': <String>[bspParallel, bspTapered, npt, jic],
  };

  static String labelOf(String subtype) => switch (subtype) {
        metricCoarse => 'Metric coarse',
        metricFine => 'Metric fine',
        unc => 'UNC',
        unf => 'UNF',
        bspParallel => 'BSP parallel (G)',
        bspTapered => 'BSP tapered (R)',
        npt => 'NPT',
        jic => 'JIC 37°',
        _ => subtype,
      };
}

/// One thread search.
class ThreadQuery {
  const ThreadQuery({
    required this.family,
    required this.majorDiaM,
    required this.pitchM,
    required this.tpi,
    required this.toleranceM,
    this.subtypes = const <String>{},
  }) : assert(family == 'fastener' || family == 'fitting');

  /// `'fastener'` or `'fitting'` — never both.
  final String family;

  /// Nominal major diameter (canonical metres).
  final double? majorDiaM;

  /// Thread pitch in metres when the user measured pitch (mm entry).
  final double? pitchM;

  /// Threads-per-inch when the user read TPI (unified/pipe entry).
  final double? tpi;

  /// ± tolerance for both diameter and pitch comparisons.
  final double toleranceM;

  /// Selected standard subtypes; empty = every standard of [family].
  final Set<String> subtypes;

  /// Pitch in canonical metres after exact TPI conversion — null when the
  /// user gave neither pitch nor TPI.
  double? get effectivePitchM {
    if (pitchM != null) return pitchM;
    if (tpi != null && tpi! > 0) return 0.0254 / tpi!;
    return null;
  }

  /// TPI after conversion from pitch — for display against unified records.
  double? get effectiveTpi {
    if (tpi != null) return tpi;
    final double? pitch = pitchM;
    if (pitch != null && pitch > 0) return 0.0254 / pitch;
    return null;
  }
}

class ThreadMatcher {
  const ThreadMatcher(this._source);

  final CandidateSource _source;

  Future<MatchResult> find(ThreadQuery query) async {
    final double? pitch = query.effectivePitchM;
    final double? major = query.majorDiaM;

    if (major == null || pitch == null) {
      return const MatchResult(
        candidates: <RankedCandidate>[],
        noMatchExplanation:
            'Enter the measured major diameter and the pitch (or TPI) to '
            'identify the thread standard.',
      );
    }

    // Hard family scope + optional standard filter, band-prefiltered on the
    // diameter (pitch is re-checked in Dart against canonical values).
    final List<CatalogRecord> pool = await _source.candidates(
      family: query.family,
      majorDiaM: major,
      toleranceM: query.toleranceM,
      limit: 500,
    );

    final List<String> allowedSubtypes = query.subtypes.isEmpty
        ? (ThreadStandards.byFamily[query.family] ?? const <String>[])
        : query.subtypes
            .where((String s) =>
                (ThreadStandards.byFamily[query.family] ?? const <String>[])
                    .contains(s))
            .toList();

    final List<RankedCandidate> matches = <RankedCandidate>[];
    for (final CatalogRecord record in pool) {
      if (!allowedSubtypes.contains(record.subtype)) continue;
      final CatalogDimensions d = record.dimensions;
      if (d.majorDiaM == null) continue;
      if (!withinTolerance(major, d.majorDiaM!, query.toleranceM)) continue;

      final double? recordPitch = recordPitchM(d);
      if (recordPitch == null) continue;
      if (!withinTolerance(pitch, recordPitch, query.toleranceM)) continue;

      final double delta = ((major - d.majorDiaM!).abs() +
              (pitch - recordPitch).abs()) *
          1000;

      matches.add(RankedCandidate(
        record: record,
        quality: MatchQuality.dimensional,
        deltaMm: delta,
        reasons: <String>[
          'Major diameter within ±${_mm(query.toleranceM)} mm',
          'Pitch within ±${_mm(query.toleranceM)} mm '
              '(${_pitchText(pitch)})',
          if (d.threadAngleDeg != null)
            'Thread angle ${_trim(d.threadAngleDeg!)}° '
                '(${ThreadStandards.labelOf(record.subtype)})',
        ],
      ));
    }

    final List<RankedCandidate> ranked = rankCandidates(matches);
    final bool truncated = pool.length >= 500;

    if (ranked.isEmpty) {
      final String standards = allowedSubtypes
          .map(ThreadStandards.labelOf)
          .join(', ');
      return MatchResult(
        candidates: const <RankedCandidate>[],
        truncated: truncated,
        noMatchExplanation:
            'No ${query.family} thread in the catalogue matches major '
            'diameter ${_mm(major)} mm with pitch ${_pitchText(pitch)} '
            'within ±${_mm(query.toleranceM)} mm (standards searched: '
            '$standards). Check the measurement and units, try the other '
            'pitch/TPI convention, or note that this catalogue covers the '
            'compiled standards only. Thread geometry alone never '
            'establishes compatibility between standards.',
      );
    }

    return MatchResult(candidates: ranked, truncated: truncated);
  }

  /// Pitch of a record in canonical metres: stored pitch directly, or the
  /// exact TPI conversion for unified/pipe records.
  static double? recordPitchM(CatalogDimensions d) {
    if (d.pitchM != null) return d.pitchM;
    if (d.tpi != null && d.tpi! > 0) return 0.0254 / d.tpi!;
    return null;
  }
}

String _mm(double metres) {
  final double mm = metres * 1000;
  String fixed = mm.toStringAsFixed(3);
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return fixed;
}

String _pitchText(double pitchM) {
  final double mm = pitchM * 1000;
  final double tpi = 0.0254 / pitchM;
  // Show whichever reading is natural: mm pitch with its TPI equivalent.
  String mmText = mm.toStringAsFixed(3);
  if (mmText.contains('.')) {
    mmText =
        mmText.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  String tpiText = tpi.toStringAsFixed(2);
  if (tpiText.contains('.')) {
    tpiText =
        tpiText.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return '$mmText mm ($tpiText TPI)';
}

String _trim(double value) {
  String text = value.toStringAsFixed(2);
  if (text.contains('.')) {
    text = text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return text;
}
