/// Designation identification for the scanner — the families that do not
/// have a dedicated matcher. Uses a hand-built in-memory source: the exact
/// contract is "the catalogue says so", independent of the bundle.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_record.dart';
import 'package:mwp_workshop/features/identify/domain/candidate_source.dart';
import 'package:mwp_workshop/features/identify/domain/designation_matcher.dart';
import 'package:mwp_workshop/features/identify/domain/identify_types.dart';

class _FakeSource implements CandidateSource {
  _FakeSource(this._records);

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
  }) async =>
      _records
          .where((CatalogRecord r) => r.family.storageValue == family)
          .take(limit ?? 500)
          .toList();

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
  }) async =>
      _records
          .where((CatalogRecord r) => r.family.storageValue == family)
          .take(limit ?? 500)
          .toList();
}

CatalogRecord _record({
  required String id,
  required String family,
  required String designation,
  String? baseDesignation,
  String? variantSuffix,
  double? majorDiaM,
  double? pitchM,
}) {
  return CatalogRecord(
    id: id,
    family: PartFamily.tryParse(family)!,
    subtype: 'subtype',
    designation: designation,
    designationKey: designationKeyFor(designation),
    description: 'test record',
    dimensions: CatalogDimensions(
      majorDiaM: majorDiaM,
      pitchM: pitchM,
      threadAngleDeg: 60,
    ),
    sourceId: 'test-source',
    sourceLocator: null,
    verificationStatus: VerificationStatus.sourceReviewed,
    baseDesignation: baseDesignation,
    variantSuffix: variantSuffix,
    reviewNote: null,
  );
}

void main() {
  CatalogRecord fastener(String designation, [String id = 'x']) => _record(
        id: id,
        family: 'fastener',
        designation: designation,
        majorDiaM: 0.006,
        pitchM: 0.001,
      );

  CatalogRecord belt(String designation) => _record(
        id: designation.toLowerCase(),
        family: 'belt',
        designation: designation,
      );

  test('exact designation wins inside its family', () async {
    final DesignationMatcher matcher = DesignationMatcher(
      _FakeSource(<CatalogRecord>[
        fastener('M6×1.0', 'a'),
        fastener('M6×1.0', 'b'), // same key: importer would refuse duplicates —
      ]),
      family: 'fastener',
    );
    final MatchResult r = await matcher.find('M6×1.0');
    expect(r.candidates, isNotEmpty);
    expect(r.candidates.first.record.designation, 'M6×1.0');
    expect(r.candidates.first.quality, MatchQuality.exact);
  });

  test('an exact record in another family is named honestly, not returned',
      () async {
    final DesignationMatcher matcher = DesignationMatcher(
      _FakeSource(<CatalogRecord>[
        _record(
          id: 'brg-6204',
          family: 'bearing',
          designation: '6204',
        ),
      ]),
      family: 'seal',
    );
    final MatchResult r = await matcher.find('6204');
    expect(r.candidates, isEmpty);
    expect(r.noMatchExplanation, isNotNull);
    expect(r.noMatchExplanation, contains('bearing'));
  });

  test('prefix fallback is labelled partial designation, never dimensional', () async {
    final DesignationMatcher matcher = DesignationMatcher(
      _FakeSource(<CatalogRecord>[
        fastener('M6×1.0', 'a'),
        fastener('M6×0.75', 'b'),
      ]),
      family: 'fastener',
    );
    final MatchResult r = await matcher.find('M6');
    expect(r.candidates, isNotEmpty);
    expect(r.candidates.every((RankedCandidate c) => c.quality == MatchQuality.partialDesignation), isTrue);
    expect(r.candidates.first.reasons, contains('Designation starts with "M6"'));
  });

  test('empty input refuses honestly', () async {
    final DesignationMatcher matcher = DesignationMatcher(
      _FakeSource(const <CatalogRecord>[]),
      family: 'fastener',
    );
    final MatchResult r = await matcher.find('   ');
    expect(r.candidates, isEmpty);
    expect(r.noMatchExplanation, isNotNull);
  });

  test('nothing matching in-family gives an honest no-match', () async {
    final DesignationMatcher matcher = DesignationMatcher(
      _FakeSource(<CatalogRecord>[
        belt('SPZ'),
        belt('SPA'),
      ]),
      family: 'seal',
    );
    final MatchResult r = await matcher.find('Z');
    expect(r.candidates, isEmpty);
    expect(r.noMatchExplanation, contains('seal'));
  });
}
