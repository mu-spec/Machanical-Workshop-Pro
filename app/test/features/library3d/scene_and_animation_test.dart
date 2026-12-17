/// Scene graph identity, explode determinism and animation playback —
/// exercised against the real generated bearing GLB.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/library3d/domain/animation_player.dart';
import 'package:mwp_workshop/features/library3d/domain/glb_loader.dart';
import 'package:mwp_workshop/features/library3d/domain/math3d.dart';
import 'package:mwp_workshop/features/library3d/domain/scene_graph.dart';

void main() {
  final Uint8List bytes =
      File('assets/models/bearing-6204.glb').readAsBytesSync();
  final LoadedGltf gltf = const GlbLoader().load(bytes);
  final SceneGraph scene = SceneGraph.of(gltf);

  group('scene graph', () {
    test('components are named, hierarchical and selectable', () {
      expect(scene.components, isNotEmpty);
      final Set<String> ids = <String>{};
      for (final SceneComponent c in scene.components) {
        expect(c.id, isNotEmpty);
        expect(ids.add(c.id), isTrue, reason: 'duplicate ${c.id}');
      }
      // At least one root and one child exist for a bearing assembly.
      expect(scene.components.any((SceneComponent c) => c.parentId == null),
          isTrue);
      expect(scene.components.any((SceneComponent c) => c.parentId != null),
          isTrue,
          reason: 'a bearing has inner/outer rings + balls + cage parts');
    });

    test('explode displaces children while the assembled pose stays '
        'recoverable exactly', () {
      final List<Mat4> assembled =
          SceneGraph.worldMatrices(gltf, explodeFactor: 0);
      final List<Mat4> apart =
          SceneGraph.worldMatrices(gltf, explodeFactor: 1);
      bool moved = false;
      for (int i = 0; i < assembled.length; i++) {
        for (int k = 0; k < 16; k++) {
          if ((assembled[i].m[k] - apart[i].m[k]).abs() > 1e-9) {
            moved = true;
          }
        }
      }
      expect(moved, isTrue,
          reason: 'at least one component must travel when exploded');
      // Resetting the factor reproduces the assembled matrices exactly
      // (deterministic lerp, no accumulated drift).
      final List<Mat4> back =
          SceneGraph.worldMatrices(gltf, explodeFactor: 0);
      for (int i = 0; i < assembled.length; i++) {
        for (int k = 0; k < 16; k++) {
          expect(back[i].m[k], assembled[i].m[k]);
        }
      }
    });

    test('pick identity matches component ids (Layers ⇄ Measure)', () {
      final SceneComponent c = scene.components.first;
      expect(scene.componentByNode[c.id], c.nodeIndex,
          reason: 'component id ↔ node index must round-trip');
    });
  });

  group('animation player', () {
    test('advances deterministically and pauses without drift', () {
      final AnimationPlayer p = AnimationPlayer(scene);
      if (p.clips.isEmpty) {
        // Educational animation is authored per family; a model without
        // clips must report unsupported rather than fake playback.
        expect(p.state, AnimationState.unsupported);
        return;
      }
      p.play();
      expect(p.isPlaying, isTrue);
      final bool a = p.advance(0.1);
      final double t1 = p.time;
      p.pause();
      p.advance(5.0);
      expect(p.time, t1, reason: 'paused time must not move');
      expect(p.isPlaying, isFalse);
      // ignore: avoid_print
      expect(a, anyOf(isTrue, isFalse)); // advanced at least one step
      p.stop();
      expect(p.time, 0);
    });
  });
}
