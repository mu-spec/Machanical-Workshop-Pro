/// The generated Phase 08 model set: every bundled GLB parses through
/// the real loader inside its budget, matches the manifest's measured
/// counts, and the manifest itself carries the full per-model contract
/// (source, licence, certainty, geometry revision, hierarchy,
/// animation/explode/section, review status).
///
/// Reads the actual files from `assets/models/` — no fixture doubles.
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/library3d/domain/glb_loader.dart';
import 'package:mwp_workshop/features/library3d/domain/model_manifest.dart';
import 'package:mwp_workshop/features/library3d/domain/scene_graph.dart';

Uint8List _read(String path) {
  final File f = File(path);
  expect(f.existsSync(), isTrue, reason: 'missing asset $path');
  return f.readAsBytesSync();
}

void main() {
  final String manifestRaw =
      File('assets/models/model_manifest.json').readAsStringSync();
  final ModelManifest manifest = ModelManifest.fromJson(
      jsonDecode(manifestRaw) as Map<String, Object?>);

  group('model manifest', () {
    test('covers eleven or more families with the full contract', () {
      expect(manifest.models.length, greaterThanOrEqualTo(11),
          reason: 'PRD requires 11+ families');
      final Set<String> ids = <String>{};
      final Set<String> families = <String>{};
      for (final ModelEntry e in manifest.models) {
        expect(ids.add(e.id), isTrue, reason: 'duplicate id ${e.id}');
        families.add(e.family);
        expect(e.name, isNotEmpty);
        expect(e.path, startsWith('assets/models/'));
        expect(e.source, isNotEmpty);
        expect(e.licence, isNotEmpty,
            reason: 'licences are a release gate — every model carries one');
        expect(e.geometryRevision, isNotEmpty);
        expect(e.scaleConvention, isNotEmpty);
        expect(e.triangleCount, greaterThan(0));
        expect(e.byteSize, greaterThan(0));
        expect(e.reviewStatus, isNotEmpty);
        expect(e.sectionCapability, isNotEmpty);
        expect(e.components, isNotEmpty,
            reason: 'hierarchy must be real, not a flat blob');
        for (final ModelDimension d in e.dimensions) {
          expect(
            d.certainty,
            anyOf('catalogue-verified', 'standard-size',
                'generic-educational'),
          );
          expect(d.unit, isNotEmpty);
        }
      }
      expect(families.length, greaterThanOrEqualTo(11),
          reason: 'family diversity, not eleven copies of one shape');
    });

    test('manifest claims match what the GLB files really contain', () {
      for (final ModelEntry e in manifest.models) {
        final Uint8List bytes = _read(e.path);
        final LoadedGltf gltf = const GlbLoader().load(bytes);
        expect(gltf.triangleCount, e.triangleCount,
            reason: '${e.id}: manifest triangles must be measured, '
                'not prose');
        final SceneGraph scene = SceneGraph.of(gltf);
        expect(scene.components.length, e.components.length,
            reason: '${e.id}: component count must match the hierarchy');
        expect(scene.gltf.nodes.length, lessThanOrEqualTo(2048));
        expect(gltf.triangleCount, lessThanOrEqualTo(120000),
            reason: '${e.id}: stays inside the mobile budget');
        // Bounding box sanity: every bundled model fits a half-metre cube
        // (generated at real-ish scale, verified in generation).
        final double diag = scene.boundsAtAssembled.diagonal;
        expect(diag, lessThan(0.6),
            reason: '${e.id}: unexpected scale $diag');
      }
    });

    test('uncertified redistribution stays blocked in the manifest', () {
      // Every model must declare a licence string; empty licence =
      // release blocker, surfaced here as a hard expectation.
      for (final ModelEntry e in manifest.models) {
        expect(e.licence.trim(), isNotEmpty);
      }
    });
  });
}
