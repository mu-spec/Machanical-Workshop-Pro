/// The bundled production catalogue: structure, provenance completeness and
/// the Phase 02 fixture gate (20×47×14 mm → verified 6204 candidates).
///
/// Pure Dart — `dart:convert` and `File` only, no Flutter runtime. The file
/// read here is the *production* asset (test cwd is the package root);
/// malformed-input fixtures are synthetic strings built in this file and are
/// never written anywhere near the asset.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_import.dart';
import 'package:mwp_workshop/features/catalog/domain/catalog_record.dart';

void main() {
  final String bundleText =
      File('assets/catalogue/catalogue_v1.json').readAsStringSync();

  group('production bundle', () {
    late final CatalogBundle bundle;
    setUpAll(() {
      final CatalogParseResult outcome = parseCatalogueBundle(bundleText);
      if (outcome is! CatalogParseOk) {
        fail('production bundle failed to parse: '
            '${(outcome as CatalogParseFailed).issues}');
      }
      bundle = outcome.bundle;
    });

    test('parses with the documented counts', () {
      expect(bundle.version, 2);
      expect(bundle.sources, hasLength(15));
      expect(bundle.records, hasLength(114));
      expect(bundle.countsByFamily[PartFamily.bearing], 25);
      expect(bundle.countsByFamily[PartFamily.fastener], 34);
      expect(bundle.countsByFamily[PartFamily.seal], 25);
      expect(bundle.countsByFamily[PartFamily.belt], 7);
      expect(bundle.countsByFamily[PartFamily.fitting], 23);
    });

    test('every record carries complete provenance', () {
      final Set<String> sourceIds =
          bundle.sources.map((CatalogSource s) => s.id).toSet();
      for (final CatalogRecord r in bundle.records) {
        expect(r.id, isNotEmpty, reason: r.designation);
        expect(r.sourceId, isNotEmpty, reason: r.designation);
        expect(sourceIds, contains(r.sourceId), reason: r.designation);
        expect(r.description, isNotEmpty, reason: r.designation);
        expect(r.subtype, isNotEmpty, reason: r.designation);
        expect(
          r.verificationStatus,
          anyOf(
            VerificationStatus.sourceReviewed,
            VerificationStatus.technicallySignedOff,
          ),
          reason: r.designation,
        );
      }
      for (final CatalogSource s in bundle.sources) {
        expect(s.documentRef, isNotEmpty, reason: s.id);
        expect(s.publisher, isNotEmpty, reason: s.id);
        expect(s.licenseNote, isNotEmpty, reason: s.id);
        expect(s.verificationStatus, isNot(VerificationStatus.fixture),
            reason: s.id);
      }
    });

    test('fixture: 20×47×14 mm retrieves verified 6204 candidates', () {
      const double tol = 0.00005; // ±0.05 mm expressed in metres
      const double bore = 0.020, outer = 0.047, width = 0.014;
      final List<CatalogRecord> hits = bundle.records
          .where((CatalogRecord r) =>
              r.family == PartFamily.bearing &&
              r.dimensions.boreM != null &&
              r.dimensions.outerM != null &&
              r.dimensions.widthM != null &&
              (r.dimensions.boreM! - bore).abs() <= tol &&
              (r.dimensions.outerM! - outer).abs() <= tol &&
              (r.dimensions.widthM! - width).abs() <= tol)
          .toList(growable: false);
      final Set<String> designations =
          hits.map((CatalogRecord r) => r.designation).toSet();
      expect(
        designations,
        containsAll(<String>['6204', '6204-2RS', '6204-ZZ', 'NU204']),
        reason: 'closure/suffix variants and NU204 must all be present '
            'with the same boundary dimensions',
      );
      // Distinguishable: the open record has no suffix, the variants do.
      expect(
        hits.firstWhere((CatalogRecord r) => r.designation == '6204')
            .variantSuffix,
        isNull,
      );
      expect(
        hits.firstWhere((CatalogRecord r) => r.designation == '6204-2RS')
            .variantSuffix,
        '2RS',
      );
      expect(
        hits.firstWhere((CatalogRecord r) => r.designation == '6204-ZZ')
            .variantSuffix,
        'ZZ',
      );
    });

    test('belt family carries ISO 4183 cross-sections, no per-record lengths', () {
      final List<CatalogRecord> belts = bundle.records
          .where((CatalogRecord r) => r.family == PartFamily.belt)
          .toList(growable: false);
      expect(belts, isNotEmpty);
      final Map<String, double> expectedHeightsM = <String, double>{
        'SPZ': 0.008, 'SPA': 0.010, 'SPB': 0.013, 'SPC': 0.018,
        'A': 0.008, 'B': 0.011, 'C': 0.014,
      };
      for (final CatalogRecord b in belts) {
        expect(b.dimensions.profileHeightM,
            expectedHeightsM[b.designation],
            reason: b.designation);
        expect(b.dimensions.grooveAngleDeg, 40, reason: b.designation);
        // Cross-sections are geometry; a per-record length is not data (the
        // length conversion lives in the belt-length module, per ISO 4184).
        expect(b.dimensions.lengthM, isNull, reason: b.designation);
        expect(b.dimensions.lengthConvention, isNull, reason: b.designation);
      }
    });
  });

  group('designationKeyFor', () {
    test('normalises separators, × and case', () {
      expect(designationKeyFor('6204-2RS'), '62042RS');
      expect(designationKeyFor('6204 2rs'), '62042RS');
      expect(designationKeyFor('6204·2Z'), '62042Z');
      expect(designationKeyFor('6204_2RS'), '62042RS');
      expect(designationKeyFor('20×47×14'), '20X47X14');
      expect(designationKeyFor(' 6204 '), '6204');
      // 'x' typed instead of '×' must agree with '×'.
      expect(designationKeyFor('20x47x14'), '20X47X14');
    });

    test('keeps / and . — pipe sizes and pitches depend on them', () {
      expect(designationKeyFor('G1/2'), 'G1/2');
      expect(designationKeyFor('M6×1.0'), 'M6X1.0');
      // '-' and spaces vanish: 1/4"-20 UNC and 1-14 NPT normalise flat.
      expect(designationKeyFor('1/4"-20 UNC'), '1/4"20UNC');
      expect(designationKeyFor('1-14 NPT'), '114NPT');
    });
  });

  group('rejections — malformed, duplicate, unverified, missing', () {
    Map<String, Object?> sourceDoc() => <String, Object?>{
          'id': 'iso-15',
          'title': 'Ball bearings — boundary dimensions',
          'publisher': 'ISO',
          'documentRef': 'ISO 15:2017',
          'licenseNote': 'Bibliographic reference only; dimensions are '
              'standard boundary sizes.',
          'verificationStatus': 'source-reviewed',
        };

    Map<String, Object?> doc(List<Object?> records,
        {List<Object?>? sources, String format = 'mwp-catalogue'}) {
      return <String, Object?>{
        'format': format,
        'formatVersion': 1,
        'generatedAt': '2026-12-12T00:00:00Z',
        'sources': sources ?? <Object?>[sourceDoc()],
        'records': records,
      };
    }

    Map<String, Object?> bearingRecord({
      String id = 'brg-6204',
      String designation = '6204',
      String sourceId = 'iso-15',
      String status = 'source-reviewed',
      bool withDims = true,
    }) {
      return <String, Object?>{
        'id': id,
        'family': 'bearing',
        'subtype': 'deep-groove',
        'designation': designation,
        'description': 'Deep groove ball bearing',
        'sourceId': sourceId,
        'sourceLocator': 'ISO 15 boundary table',
        'verificationStatus': status,
        if (withDims)
          'dimensions': <String, Object?>{
            'bore': 20,
            'outer': 47,
            'width': 14,
          },
      };
    }

    test('a valid single record parses', () {
      final CatalogParseResult outcome = parseCatalogueBundle(
          jsonEncode(doc(<Object?>[bearingRecord()])));
      expect(outcome, isA<CatalogParseOk>());
    });

    test('non-JSON and wrong format refuse', () {
      expect(parseCatalogueBundle('not json'), isA<CatalogParseFailed>());
      expect(
        parseCatalogueBundle(jsonEncode(
            doc(<Object?>[bearingRecord()], format: 'something-else'))),
        isA<CatalogParseFailed>(),
      );
    });

    test('duplicate record ids and duplicate keys refuse', () {
      expect(
        parseCatalogueBundle(
            jsonEncode(doc(<Object?>[bearingRecord(), bearingRecord()]))),
        isA<CatalogParseFailed>(),
      );
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[
          bearingRecord(id: 'a'),
          bearingRecord(id: 'b', designation: '6204 '), // same key
        ]))),
        isA<CatalogParseFailed>(),
      );
    });

    test('unknown sourceId refuses', () {
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[
          bearingRecord(sourceId: 'not-declared'),
        ]))),
        isA<CatalogParseFailed>(),
      );
    });

    test('fixture status refuses without the fixture flag', () {
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[
          bearingRecord(status: 'fixture'),
        ]))),
        isA<CatalogParseFailed>(),
      );
      // …and is accepted only when tests explicitly allow fixtures.
      expect(
        parseCatalogueBundle(
          jsonEncode(doc(<Object?>[bearingRecord(status: 'fixture')])),
          allowFixtures: true,
        ),
        isA<CatalogParseOk>(),
      );
    });

    test('missing family-required dimensions refuse', () {
      expect(
        parseCatalogueBundle(
            jsonEncode(doc(<Object?>[bearingRecord(withDims: false)]))),
        isA<CatalogParseFailed>(),
      );
    });

    test('non-positive and physically impossible dimensions refuse', () {
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[
          <String, Object?>{
            ...bearingRecord(),
            'dimensions': <String, Object?>{
              'bore': 0,
              'outer': 47,
              'width': 14,
            },
          },
        ]))),
        isA<CatalogParseFailed>(),
      );
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[
          <String, Object?>{
            ...bearingRecord(),
            'dimensions': <String, Object?>{
              'bore': 50, // OD ≤ bore is physically impossible
              'outer': 47,
              'width': 14,
            },
          },
        ]))),
        isA<CatalogParseFailed>(),
      );
    });

    test('empty sources or records refuse', () {
      expect(
        parseCatalogueBundle(
            jsonEncode(doc(<Object?>[bearingRecord()], sources: <Object?>[]))),
        isA<CatalogParseFailed>(),
      );
      expect(
        parseCatalogueBundle(jsonEncode(doc(<Object?>[]))),
        isA<CatalogParseFailed>(),
      );
    });
  });
}
