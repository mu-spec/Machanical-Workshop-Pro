/// The software renderer: camera matrices, deterministic frame
/// building, picking in MODEL coordinates, and the genuine clip-plane
/// section (fewer triangles, never a colour trick).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/library3d/domain/glb_loader.dart';
import 'package:mwp_workshop/features/library3d/domain/math3d.dart';
import 'package:mwp_workshop/features/library3d/domain/render_pipeline.dart';
import 'package:mwp_workshop/features/library3d/domain/scene_graph.dart';

void main() {
  final Uint8List bytes =
      File('assets/models/bearing-6204.glb').readAsBytesSync();
  final LoadedGltf gltf = const GlbLoader().load(bytes);
  final SceneGraph scene = SceneGraph.of(gltf);
  final RenderPipeline pipeline = const RenderPipeline();

  RenderCamera _camera() {
    final RenderCamera cam = RenderCamera();
    cam.fit(scene.boundsAtAssembled);
    return cam;
  }

  group('render pipeline', () {
    test('builds a real depth-sorted frame for a viewport', () {
      final List<ScreenTriangle> frame = pipeline.buildFrame(
        scene: scene,
        camera: _camera(),
        width: 400,
        height: 300,
        settings: const RenderSettings(),
      );
      expect(frame, isNotEmpty);
      expect(frame.length, lessThanOrEqualTo(120000));
      // Depth order: nearest (largest z after projection) first.
      for (int i = 1; i < frame.length; i++) {
        expect(frame[i - 1].depth, greaterThanOrEqualTo(frame[i].depth),
            reason: 'back-to-front order is required for painter correctness');
      }
      // All screen coords finite and inside a sane range (allow a small
      // margin for triangles straddling the frustum edge).
      for (final ScreenTriangle t in frame.take(500)) {
        expect(t.x0.isFinite, isTrue);
        expect(t.y0.isFinite, isTrue);
        expect(t.x0, inInclusiveRange(-4000, 4400));
      }
    });

    test('picking returns model-space metres, not pixels', () {
      final RenderCamera cam = _camera();
      // Aim at the viewport centre — the model's centre projects there.
      final SceneHit? hit = pipeline.pick(
        scene: scene,
        camera: cam,
        width: 400,
        height: 300,
        px: 200,
        py: 150,
      );
      expect(hit, isNotNull,
          reason: 'the fitted camera must put geometry under the centre');
      final SceneHit h = hit!;
      expect(h.pointM.x.isFinite, isTrue);
      expect(h.pointM.y.isFinite, isTrue);
      expect(h.pointM.z.isFinite, isTrue);
      // Inside the model's world bounds (small epsilon margin).
      final Aabb b = scene.boundsAtAssembled;
      expect(h.pointM.x, inInclusiveRange(b.min.x - 1e-3, b.max.x + 1e-3));
      expect(h.componentId, isNotEmpty);
      // Distance is a real ray distance in metres.
      expect(h.distance, greaterThan(0));
      expect(h.distance, lessThan(10));
    });

    test('section plane genuinely clips triangles (fewer drawn)', () {
      final RenderCamera cam = _camera();
      final int full = pipeline.buildFrame(
        scene: scene,
        camera: cam,
        width: 400,
        height: 300,
        settings: const RenderSettings(),
      ).length;
      final Aabb b = scene.boundsAtAssembled;
      final Vec3 n = (cam.eye - cam.target).normalized();
      final int sliced = pipeline.buildFrame(
        scene: scene,
        camera: cam,
        width: 400,
        height: 300,
        settings: RenderSettings(
          section: SectionPlane(pointM: b.center, normal: n),
        ),
      ).length;
      expect(sliced, greaterThan(0));
      expect(sliced, lessThan(full),
          reason: 'a clip plane must remove real geometry');
    });

    test('zero-size viewport yields an empty frame, never a crash', () {
      expect(
        pipeline.buildFrame(
          scene: scene,
          camera: _camera(),
          width: 0,
          height: 100,
          settings: const RenderSettings(),
        ),
        isEmpty,
      );
      expect(
        pipeline.pick(
          scene: scene,
          camera: _camera(),
          width: 0,
          height: 0,
          px: 1,
          py: 1,
        ),
        isNull,
      );
    });
  });
}
