/// Matcher acceptance against the **real production bundle** — pure Dart.
///
/// The source here is an in-memory [CandidateSource] built by parsing
/// `assets/catalogue/catalogue_v1.json`, i.e. the exact records the app ships
/// with. That makes these the Phase 02 acceptance assertions:
///
///  * the fixture 20×47×14 mm retrieves verified 6204 candidates with the
///    closure/suffix variants distinguishable and honestly ranked;
///  * designation, suffix and prefix semantics (open vs shielded vs sealed,
///    manufacturer suffixes not interchangeable → honest no-match);
///  * pitch ↔ TPI conversion is exact and the standards filter is a hard
///    boundary (no cross-family inference);
///  * seals are profile-driven, belts never convert length conventions, and
///    nothing ever invents a candidate.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_import.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_record.dart';
import 'package:mwp_workshop/features/identify/domain/bearing_matcher.dart';
import 'package:mwp_workshop/features/identify/domain/belt_matcher.dart';
import 'package:mwp_workshop/features/identify/domain/candidate_source.dart';
import 'package:mwp_workshop/features/identify/domain/identify_types.dart';
import 'package:mwp_workshop/features/identify/domain/seal_matcher.dart';
import 'package:mwp_workshop/features/identify/domain/thread_matcher.dart';

/// In-memory source over the parsed production bundle — implements the port
/// exactly as documented (band prefilter + hard limit; the matcher re-checks).
class _BundleSource implements CandidateSource {
  _BundleSource(this._records);

  factory _BundleSource.fromAsset() {
    final CatalogParseResult outcome = parseCatalogueBundle(
      File('assets/catalogue/catalogue_v1.json').readAsStringSync(),
    );
    if (outcome is! CatalogParseOk) {
      fail('production bundle failed to parse');
    }
    return _BundleSource(outcome.bundle.records);
  }

  final List<CatalogRecord> _records;

  @override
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
    int? limit,
  }) async {
    final double tol = toleranceM ?? 0;
    bool band(double? value, double centre) =>
        value != null && (value - centre).abs() <= tol;
    final List<CatalogRecord> hits = _records.where((CatalogRecord r) {
      if (r.family.storageValue != family) return false;
      final CatalogDimensions d = r.dimensions;
      if (boreM != null && !band(d.boreM, boreM)) return false;
      if (outerM != null && !band(d.outerM, outerM)) return false;
      if (widthM != null && !band(d.widthM, widthM)) return false;
      if (crossSectionM != null && !band(d.crossSectionM, crossSectionM)) {
        return false;
      }
      if (majorDiaM != null && !band(d.majorDiaM, majorDiaM)) return false;
      if (pitchM != null && !band(d.pitchM, pitchM)) return false;
      if (topWidthM != null && !band(d.topWidthM, topWidthM)) return false;
      return true;
    }).toList(growable: false);
    return hits.take(limit ?? 500).toList(growable: false);
  }

  @override
  Future<CatalogRecord?> byDesignationKey(String designationKey) async {
    for (final CatalogRecord r in _records) {
      if (r.designationKey == designationKey) return r;
    }
    return null;
  }

  @override
  Future<List<CatalogRecord>> familyRecords(
    String family, {
    int? limit,
  }) async {
    return _records
        .where((CatalogRecord r) => r.family.storageValue == family)
        .take(limit ?? 500)
        .toList(growable: false);
  }
}

void main() {
  final _BundleSource source = _BundleSource.fromAsset();

  group('bearing fixture gate (20×47×14 ±0.05 mm)', () {
    late MatchResult result;
    setUpAll(() async {
      result = await BearingMatcher(source).find(
        BearingQuery.byDimension(
          boreM: 0.020,
          outerM: 0.047,
          widthM: 0.014,
          toleranceM: 0.00005,
        ),
      );
    });

    test('retrieves 6204, 6204-2RS, 6204-ZZ and NU204', () {
      final Set<String> designations = result.candidates
          .map((RankedCandidate c) => c.record.designation)
          .toSet();
      expect(
        designations,
        containsAll(<String>['6204', '6204-2RS', '6204-ZZ', 'NU204']),
      );
      expect(result.noMatchExplanation, isNull);
      expect(result.resultCount, greaterThanOrEqualTo(4));
    });

    test('ranks base before variants before other series, all with evidence',
        () {
      final List<String> order = result.candidates
          .map((RankedCandidate c) => c.record.designation)
          .toList(growable: false);
      final int iBase = order.indexOf('6204');
      final int i2rs = order.indexOf('6204-2RS');
      final int iZz = order.indexOf('6204-ZZ');
      final int iNu = order.indexOf('NU204');
      expect(iBase, greaterThanOrEqualTo(0));
      expect(iBase, lessThan(i2rs), reason: 'base before variant');
      expect(i2rs, lessThan(iZz), reason: 'deterministic variant order');
      expect(iZz, lessThan(iNu), reason: 'series cluster stays together');
      // Distinguishable variants, not one merged result.
      expect(
        result.candidates
            .firstWhere((RankedCandidate c) =>
                c.record.designation == '6204-2RS')
            .record
            .variantSuffix,
        '2RS',
      );
      // Dimensional evidence is present for every candidate.
      for (final RankedCandidate c in result.candidates) {
        expect(c.quality, MatchQuality.dimensional);
        expect(c.deltaMm, inInclusiveRange(0, 0.05));
        expect(c.reasons, isNotEmpty);
      }
    });
  });

  group('bearing by designation and suffix semantics', () {
    test('exact designation match ranks first with quality exact', () async {
      final MatchResult r = await BearingMatcher(source)
          .find(BearingQuery.byDesignation(designation: '6204-2RS'));
      expect(r.candidates, isNotEmpty);
      expect(r.candidates.first.record.designation, '6204-2RS');
      expect(r.candidates.first.quality, MatchQuality.exact);
    });

    test('base designation offers its variants as related, base first',
        () async {
      final MatchResult r = await BearingMatcher(source)
          .find(BearingQuery.byDesignation(designation: '6204'));
      final List<String> order =
          r.candidates.map((RankedCandidate c) => c.record.designation).toList();
      expect(order.first, '6204');
      expect(order, containsAll(<String>['6204-2RS', '6204-ZZ']));
      expect(r.candidates.first.quality, MatchQuality.exact);
      for (final RankedCandidate c in r.candidates.skip(1)) {
        expect(c.quality, anyOf(MatchQuality.related, MatchQuality.exact));
      }
    });

    test('suffix filter: 2RS, ZZ and open are distinct answers', () async {
      final MatchResult rs = await BearingMatcher(source).find(
        BearingQuery.byDesignation(designation: '6204', suffix: '2RS'),
      );
      expect(rs.candidates.first.record.designation, '6204-2RS');
      expect(rs.candidates.first.quality, MatchQuality.exact);

      final MatchResult zz = await BearingMatcher(source).find(
        BearingQuery.byDesignation(designation: '6204', suffix: 'ZZ'),
      );
      expect(zz.candidates.first.record.designation, '6204-ZZ');

      for (final String open in <String>['OPEN', 'NONE', 'O']) {
        final MatchResult o = await BearingMatcher(source).find(
          BearingQuery.byDesignation(designation: '6204', suffix: open),
        );
        expect(o.candidates.first.record.designation, '6204',
            reason: 'suffix "$open" means the open record only');
        expect(o.candidates.first.record.variantSuffix, isNull);
      }
    });

    test('an uncompiled manufacturer suffix is an honest no-match', () async {
      final MatchResult r = await BearingMatcher(source).find(
        BearingQuery.byDesignation(designation: '6204', suffix: '2RSH'),
      );
      // SKF-style 2RSH is not this bundle's 2RS — never silently equated.
      final bool anyExact = r.candidates
          .any((RankedCandidate c) => c.quality == MatchQuality.exact);
      expect(anyExact, isFalse);
      if (r.candidates.isNotEmpty) {
        // If related records are shown at all, none claims to be the match.
        expect(r.candidates.any((RankedCandidate c) =>
            c.record.variantSuffix == '2RSH'), isFalse);
      } else {
        expect(r.noMatchExplanation, isNotNull);
      }
    });

    test('unknown designation says so instead of inventing one', () async {
      final MatchResult r = await BearingMatcher(source)
          .find(BearingQuery.byDesignation(designation: 'ZZZ9999'));
      expect(r.candidates, isEmpty);
      expect(r.noMatchExplanation, isNotNull);
    });

    test('a designation prefix is labelled partial, never dimensional',
        () async {
      // The prefix fallback only exists so the user can correct toward a
      // real record; it must not claim the measurements were compared.
      final MatchResult r = await BearingMatcher(source)
          .find(BearingQuery.byDesignation(designation: '620'));
      expect(r.candidates, isNotEmpty);
      for (final RankedCandidate c in r.candidates) {
        expect(c.quality, MatchQuality.partialDesignation);
      }
      expect(r.candidates.first.reasons.join(' '), contains('Designation starts with'));
    });
  });

  group('thread identification', () {
    test('M6×1.0 matches by pitch and the same record matches by TPI',
        () async {
      final MatchResult byPitch = await ThreadMatcher(source)
          .find(const ThreadQuery(
        family: 'fastener',
        majorDiaM: 0.006,
        pitchM: 0.001,
        tpi: null,
        toleranceM: 0.00005,
      ));
      expect(byPitch.candidates, isNotEmpty);
      final String designation =
          byPitch.candidates.first.record.designation;
      expect(designation.toUpperCase(), contains('M6'));

      // 0.0254 / 1 mm = 25.4 TPI — exact conversion reaches the same record.
      final MatchResult byTpi = await ThreadMatcher(source)
          .find(const ThreadQuery(
        family: 'fastener',
        majorDiaM: 0.006,
        pitchM: null,
        tpi: 25.4,
        toleranceM: 0.00005,
      ));
      expect(
        byTpi.candidates
            .map((RankedCandidate c) => c.record.designation),
        contains(designation),
      );
    });

    test('UNC 1/4"-20 matches only when the UNC standard is selected',
        () async {
      final ThreadQuery metricOnly = ThreadQuery(
        family: 'fastener',
        majorDiaM: 0.00635, // 1/4 in
        pitchM: null,
        tpi: 20,
        toleranceM: 0.00005,
        subtypes: const <String>{'metric-coarse'},
      );
      final MatchResult refused =
          await ThreadMatcher(source).find(metricOnly);
      expect(refused.candidates, isEmpty,
          reason: 'no cross-standard inference: a 1/4" UNC is not metric');

      final ThreadQuery uncOnly = ThreadQuery(
        family: 'fastener',
        majorDiaM: 0.00635,
        pitchM: null,
        tpi: 20,
        toleranceM: 0.00005,
        subtypes: const <String>{'unc'},
      );
      final MatchResult allowed =
          await ThreadMatcher(source).find(uncOnly);
      expect(allowed.candidates, isNotEmpty);
      expect(
        allowed.candidates.first.record.subtype,
        'unc',
      );
    });

    test('fitting query never returns fastener records', () async {
      final MatchResult r = await ThreadMatcher(source)
          .find(const ThreadQuery(
        family: 'fitting',
        majorDiaM: 0.006,
        pitchM: 0.001,
        tpi: null,
        toleranceM: 0.00005,
      ));
      for (final RankedCandidate c in r.candidates) {
        expect(c.record.family, PartFamily.fitting);
      }
    });

    test('wrong pitch is an honest no-match, not a near-fit', () async {
      final MatchResult r = await ThreadMatcher(source)
          .find(const ThreadQuery(
        family: 'fastener',
        majorDiaM: 0.006,
        pitchM: 0.0015, // 1.5 mm pitch ≠ 1.0 mm coarse
        tpi: null,
        toleranceM: 0.00002,
      ));
      // M6 fine is 0.5 mm, not 1.5 mm — nothing may match within 0.02 mm.
      final bool anyFine = r.candidates
          .any((RankedCandidate c) => (c.deltaMm <= 0.02));
      expect(anyFine, isFalse);
    });
  });

  group('seal identification', () {
    test('O-ring by ID × cross-section matches the ISO 3601 record',
        () async {
      final MatchResult r = await SealMatcher(source)
          .find(const SealQuery.oRing(
        boreM: 0.020,
        crossSectionM: 0.0025,
        toleranceM: 0.00005,
      ));
      expect(r.candidates, isNotEmpty);
      expect(r.candidates.first.record.family, PartFamily.seal);
      expect(r.candidates.first.record.subtype, 'o-ring-metric');
      expect(SealMatcher.suitabilityNote, isNotEmpty);
    });

    test('oil seal by ID × OD × width matches the TC record', () async {
      final MatchResult r = await SealMatcher(source)
          .find(const SealQuery.oilSeal(
        boreM: 0.020,
        outerM: 0.035,
        widthM: 0.007,
        toleranceM: 0.00005,
      ));
      expect(r.candidates, isNotEmpty);
      expect(r.candidates.first.record.subtype, 'oil-seal-tc');
      expect(r.candidates.first.record.designation, 'TC 20×35×7');
    });

    test('O-ring query never returns oil-seal records and vice versa',
        () async {
      final MatchResult oRing = await SealMatcher(source)
          .find(const SealQuery.oRing(
        boreM: 0.020,
        crossSectionM: 0.0025,
        toleranceM: 0.00005,
      ));
      for (final RankedCandidate c in oRing.candidates) {
        expect(c.record.subtype, 'o-ring-metric');
      }
      final MatchResult oil = await SealMatcher(source)
          .find(const SealQuery.oilSeal(
        boreM: 0.020,
        outerM: 0.035,
        widthM: 0.007,
        toleranceM: 0.00005,
      ));
      for (final RankedCandidate c in oil.candidates) {
        expect(c.record.subtype, 'oil-seal-tc');
      }
    });
  });

  group('belt identification', () {
    test('profile designation returns that profile only', () async {
      final MatchResult r = await BeltMatcher(source)
          .find(const BeltQuery(
        profileDesignation: 'SPZ',
        toleranceM: 0.00005,
      ));
      expect(r.candidates, isNotEmpty);
      for (final RankedCandidate c in r.candidates) {
        expect(c.record.designation, 'SPZ');
        expect(c.quality, MatchQuality.exact);
      }
    });

    test('top width alone identifies the profile by dimension', () async {
      // SPZ top width as compiled: 9.7 mm (ISO 4183).
      final MatchResult r = await BeltMatcher(source)
          .find(const BeltQuery(
        topWidthM: 0.0097,
        toleranceM: 0.00005,
      ));
      expect(r.candidates, isNotEmpty);
      expect(r.candidates.first.record.designation, 'SPZ');
    });

    test('length alone never matches — conventions are not converted',
        () async {
      final MatchResult r = await BeltMatcher(source)
          .find(const BeltQuery(
        lengthM: 1.0,
        lengthConvention: 'inside',
        toleranceM: 0.00005,
      ));
      expect(r.candidates, isEmpty);
      expect(r.noMatchExplanation, isNotNull);
      expect(BeltMatcher.lengthNote, isNotEmpty);
    });
  });

  group('explainable ranking', () {
    test('quality then delta ordering is deterministic', () {
      const RankedCandidate exactFar = RankedCandidate(
        record: _rankRecord,
        quality: MatchQuality.exact,
        deltaMm: 9,
        reasons: <String>['exact'],
      );
      const RankedCandidate dimZero = RankedCandidate(
        record: _rankRecord,
        quality: MatchQuality.dimensional,
        deltaMm: 0,
        reasons: <String>['delta 0'],
      );
      const RankedCandidate dimTwo = RankedCandidate(
        record: _rankRecord,
        quality: MatchQuality.dimensional,
        deltaMm: 2,
        reasons: <String>['delta 2'],
      );
      const RankedCandidate related = RankedCandidate(
        record: _rankRecord,
        quality: MatchQuality.related,
        deltaMm: 0,
        reasons: <String>['related'],
      );
      final List<RankedCandidate> ranked = rankCandidates(<RankedCandidate>[
        related,
        dimTwo,
        exactFar,
        dimZero,
      ]);
      expect(
        ranked.map((RankedCandidate c) => c.quality).toList(),
        <MatchQuality>[
          MatchQuality.exact,
          MatchQuality.dimensional,
          MatchQuality.dimensional,
          MatchQuality.related,
        ],
      );
      expect(ranked[1].deltaMm, 0);
      expect(ranked[2].deltaMm, 2);
    });
  });
}

// Ordering fixture: a record's content is irrelevant to ranking — only the
// quality/delta fields participate — so one shared const record stands in.
const CatalogRecord _rankRecord = CatalogRecord(
  id: 'x',
  family: PartFamily.bearing,
  subtype: 'deep-groove',
  designation: '0',
  designationKey: '0',
  description: 'ranking fixture',
  dimensions: CatalogDimensions(),
  sourceId: 'iso-15',
  verificationStatus: VerificationStatus.fixture,
  variantSuffix: null,
  baseDesignation: null,
);
