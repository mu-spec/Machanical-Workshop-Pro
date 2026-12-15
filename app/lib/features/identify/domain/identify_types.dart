/// Shared identification types: queries, ranked candidates, match states.
///
/// Every finder produces the same honest shape:
///
///   * **exact** — the user's designation exists verbatim in the catalogue;
///   * **dimensional** — dimensions (or thread geometry) fall inside the
///     stated tolerance of a record;
///   * **related** — a suffix variant of an exactly-matched designation
///     (present so `6204` can honestly surface `6204-2RS` without calling it
///     an exact match);
///   * **unmatched** — nothing verified; [MatchResult.noMatchExplanation]
///     says why and the original input stays untouched for editing.
///
/// Ranking is deterministic and explainable (task §9): every candidate
/// carries the human-readable reasons it ranks where it does. There are no
/// AI confidence percentages anywhere — the numbers are measured deltas.
///
/// Pure Dart.
library;

import '../../catalog/domain/catalog_record.dart';
import '../../catalog/domain/catalog_import.dart' show designationKeyFor;

/// How a candidate relates to the user's input.
enum MatchQuality {
  /// The designation (or designation + suffix) is present verbatim.
  exact,

  /// All provided measurements fall inside the tolerance band.
  dimensional,

  /// A suffix variant of an exactly-matched base designation.
  related,

  /// Only a designation prefix — dimensions were NOT compared. Never
  /// present this as a dimensional or exact match.
  partialDesignation,
}

/// One verified candidate, with its measured evidence.
class RankedCandidate {
  const RankedCandidate({
    required this.record,
    required this.quality,
    required this.deltaMm,
    required this.reasons,
  });

  final CatalogRecord record;
  final MatchQuality quality;

  /// Sum of absolute per-dimension deltas in millimetres (0 for exact and
  /// for designation-driven matches where no dimensions were entered). Used
  /// for ordering only — displayed as the individual dimension values, never
  /// as a "score" that could be mistaken for confidence.
  final double deltaMm;

  /// Ordered explanation, rendered under the candidate card:
  /// e.g. `['Exact designation match', 'd/D/B within ±0.05 mm']`.
  final List<String> reasons;

  RankedCandidate copyWith({List<String>? reasons}) => RankedCandidate(
        record: record,
        quality: quality,
        deltaMm: deltaMm,
        reasons: reasons ?? this.reasons,
      );
}

/// The full outcome of one finder search.
class MatchResult {
  const MatchResult({
    required this.candidates,
    this.truncated = false,
    this.noMatchExplanation,
    this.notes = const <String>[],
  });

  /// Ranked, genuine candidates — the count shown to the user is
  /// `candidates.length`, never a fabricated total.
  final List<RankedCandidate> candidates;

  /// True when the SQL prefilter hit its row limit and more records *may*
  /// exist. The UI says "search narrowed to the first N candidates" rather
  /// than pretending completeness.
  final bool truncated;

  /// Present only when [candidates] is empty: the honest reason nothing
  /// matched (m30 state).
  final String? noMatchExplanation;

  /// Family-level honest notes that apply to the whole result set (e.g.
  /// "belt length not verified by this catalogue").
  final List<String> notes;

  bool get isUnmatched => candidates.isEmpty;

  /// The genuine result count for the header line.
  int get resultCount => candidates.length;
}

// ── Ranking ─────────────────────────────────────────────────────────────────

/// Deterministic, documented ordering (the "explainable ranking" requirement):
///
///  1. quality — exact before dimensional before related before partial designation;
///  2. measured delta (mm), ascending — closest dimensions first;
///  3. designation cluster — a base record and its variants stay together,
///     base first (`6204`, `6204-2RS`, `6204-ZZ` before `NU204` when all
///     three are dimensionally equal);
///  4. designation key ascending as the final stable tiebreak.
///
/// Step 3 is what makes the fixture ordering read the way a mechanic reads a
/// shelf: the group they asked about, base part first, then its closure
/// options, then other designations with the same envelope.
List<RankedCandidate> rankCandidates(List<RankedCandidate> input) {
  final List<RankedCandidate> sorted = List<RankedCandidate>.of(input);
  sorted.sort((RankedCandidate a, RankedCandidate b) {
    final int byQuality = a.quality.index.compareTo(b.quality.index);
    if (byQuality != 0) return byQuality;

    final int byDelta = a.deltaMm.compareTo(b.deltaMm);
    if (byDelta != 0) return byDelta;

    final String clusterA = a.record.baseDesignation ?? a.record.designation;
    final String clusterB = b.record.baseDesignation ?? b.record.designation;
    final int byCluster = clusterA.compareTo(clusterB);
    if (byCluster != 0) return byCluster;

    final bool aVariant = a.record.baseDesignation != null;
    final bool bVariant = b.record.baseDesignation != null;
    if (aVariant != bVariant) return aVariant ? 1 : -1;

    return a.record.designationKey.compareTo(b.record.designationKey);
  });
  return sorted;
}

/// Per-dimension delta sum in mm for a candidate against measured input —
/// the number ranking step 2 uses. Only dimensions the user actually entered
/// contribute, so a two-field search is not penalised for the third field.
double deltaMm({
  required CatalogRecord record,
  double? boreM,
  double? outerM,
  double? widthM,
  double? crossSectionM,
  double? majorDiaM,
  double? pitchM,
  double? topWidthM,
}) {
  double sum = 0;
  void add(double? entered, double? stored) {
    if (entered == null || stored == null) return;
    sum += ((entered - stored).abs()) * 1000.0; // m → mm for a readable scale
  }

  add(boreM, record.dimensions.boreM);
  add(outerM, record.dimensions.outerM);
  add(widthM, record.dimensions.widthM);
  add(crossSectionM, record.dimensions.crossSectionM);
  add(majorDiaM, record.dimensions.majorDiaM);
  add(pitchM, record.dimensions.pitchM);
  add(topWidthM, record.dimensions.topWidthM);
  return sum;
}

/// Builds the dimension evidence line (`d 20 mm · D 47 mm · B 14 mm`) for a
/// candidate — entered value and catalogue value side by side when they were
/// both given, catalogue value alone otherwise. This is where "show entered
/// values alongside catalogue values" is implemented.
String dimensionEvidence({
  required CatalogRecord record,
  double? enteredBoreM,
  double? enteredOuterM,
  double? enteredWidthM,
  double? enteredCrossSectionM,
  double? enteredMajorDiaM,
  double? enteredPitchM,
  double? enteredTopWidthM,
  int decimals = 2,
}) {
  final CatalogDimensions d = record.dimensions;
  final List<String> parts = <String>[];

  String pair(String label, double? entered, double? stored) {
    if (stored == null) return '';
    final String cat = '${_mm(stored, decimals)} mm';
    if (entered == null) return '$label $cat';
    final double delta = (entered - stored).abs() * 1000; // m → mm
    final String deltaText =
        delta < 0.0005 ? '' : ' (Δ ${_mm(delta, decimals)} mm)';
    return '$label ${_mm(entered * 1000, decimals)} / $cat$deltaText';
  }

  String? add(String value) => value.isEmpty ? null : value;
  parts.addAll(<String>[
    if (add(pair('d', enteredBoreM, d.boreM)) case final String v) v,
    if (add(pair('D', enteredOuterM, d.outerM)) case final String v) v,
    if (add(pair('B', enteredWidthM, d.widthM)) case final String v) v,
    if (add(pair('CS', enteredCrossSectionM, d.crossSectionM))
        case final String v) v,
    if (add(pair('⌀', enteredMajorDiaM, d.majorDiaM)) case final String v) v,
    if (add(pair('pitch', enteredPitchM, d.pitchM)) case final String v) v,
    if (add(pair('top', enteredTopWidthM, d.topWidthM)) case final String v) v,
  ]);
  return parts.join(' · ');
}

String _mm(double metres, int decimals) {
  final double mm = metres * 1000.0;
  String fixed = mm.toStringAsFixed(decimals);
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  if (fixed == '-0') fixed = '0';
  return fixed;
}

/// Inclusive tolerance test in canonical metres — shared by every matcher so
/// "within ±tolerance" means one thing app-wide.
bool withinTolerance(double entered, double stored, double toleranceM) =>
    (entered - stored).abs() <= toleranceM;

/// Exact-designation lookup shared by every finder: returns the record whose
/// key equals the input, plus its base-registered variants, quality-ranked.
List<RankedCandidate> relatedVariantCandidates({
  required CatalogRecord exact,
  required Iterable<CatalogRecord> familyRecords,
}) {
  final List<RankedCandidate> out = <RankedCandidate>[
    RankedCandidate(
      record: exact,
      quality: MatchQuality.exact,
      deltaMm: 0,
      reasons: <String>['Exact designation match'],
    ),
  ];
  for (final CatalogRecord record in familyRecords) {
    if (record.id == exact.id) continue;
    final bool isVariantOfExact = record.baseDesignation != null &&
        designationKeyFor(record.baseDesignation!) ==
            exact.designationKey;
    if (!isVariantOfExact) continue;
    out.add(RankedCandidate(
      record: record,
      quality: MatchQuality.related,
      deltaMm: 0,
      reasons: <String>[
        'Suffix variant of ${exact.designation}',
        if (record.variantSuffix != null)
          'Closure/variant: ${record.variantSuffix}',
      ],
    ));
  }
  return rankCandidates(out);
}
