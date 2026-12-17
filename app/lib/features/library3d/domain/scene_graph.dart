/// Runtime scene graph over a [LoadedGltf]: world transforms (including
/// the deterministic exploded-view offsets written into node `extras`),
/// component visibility, selection identity and model-space bounds.
///
/// Component ids are node names — stable across sessions, exported GLB
/// files and manifest references.
library;

import 'dart:math' as math;

import 'glb_loader.dart';
import 'math3d.dart';

class SceneComponent {
  SceneComponent({
    required this.id,
    required this.label,
    required this.nodeIndex,
    this.parentId,
    required this.explodeDirection,
    required this.explodeDistance,
    required this.selectable,
  });

  final String id;
  final String label;
  final int nodeIndex;
  final String? parentId;

  /// Unit direction (model space) and distance (metres) the component
  /// travels when the exploded slider reaches 1.0 — zero for fixed
  /// parts (the assembled pose is always recoverable exactly).
  final Vec3 explodeDirection;
  final double explodeDistance;
  final bool selectable;
}

class WorldNode {
  WorldNode({
    required this.index,
    required this.id,
    required this.local,
    required this.world,
    required this.visible,
  });

  final int index;
  final String id;
  final Mat4 local;
  final Mat4 world;
  final bool visible;
}

/// A picked point on the model: component id + position in metres.
class SceneHit {
  const SceneHit({
    required this.componentId,
    required this.pointM,
    required this.distance,
  });

  final String componentId;
  final Vec3 pointM;
  final double distance;
}

class SceneGraph {
  SceneGraph._({
    required this.gltf,
    required this.components,
    required this.componentByNode,
    required this.boundsAtAssembled,
  });

  final LoadedGltf gltf;
  final List<SceneComponent> components;
  final Map<String, int> componentByNode;
  final Aabb boundsAtAssembled;

  /// node index → visibility (component toggle; children inherit).
  final Map<int, bool> _visible = <int, bool>{};

  /// node index → animation override for the current frame.
  final Map<int, Mat4> _animationOverride = <int, Mat4>{};

  factory SceneGraph.of(LoadedGltf gltf) {
    final List<SceneComponent> components = <SceneComponent>[];
    final Map<String, int> byNode = <String, int>{};
    for (final GltfNode node in gltf.nodes) {
      // Explode metadata written by our generator:
      //   extras.explode     = [dx, dy, dz] unit direction (model space)
      //   extras.explodeDist = metres
      Vec3 dir = Vec3.zero;
      double dist = 0;
      final Object? rawDir = node.extras['explode'];
      if (rawDir is List && rawDir.length == 3) {
        dir = Vec3(
          (rawDir[0] as num).toDouble(),
          (rawDir[1] as num).toDouble(),
          (rawDir[2] as num).toDouble(),
        );
        final double len = dir.length;
        if (len > 1e-9) {
          dir = dir * (1 / len);
        } else {
          dir = Vec3.zero;
        }
      }
      final Object? rawDist = node.extras['explodeDist'];
      if (rawDist is num) {
        dist = rawDist.toDouble();
        if (!dist.isFinite || dist < 0) {
          dist = 0;
        }
      }
      final bool selectable =
          node.meshIndex != null || dist > 0 || dir.lengthSquared > 0;
      final String id = node.name;
      components.add(SceneComponent(
        id: id,
        label: (node.extras['label'] as String?) ?? node.name,
        nodeIndex: node.index,
        parentId: node.parentIndex == null
            ? null
            : gltf.nodes[node.parentIndex!].name,
        explodeDirection: dir,
        explodeDistance: dist,
        selectable: selectable,
      ));
      byNode[id] = node.index;
    }
    final SceneGraph graph = SceneGraph._(
      gltf: gltf,
      components: components,
      componentByNode: byNode,
      boundsAtAssembled: computeBounds(gltf, explodeFactor: 0),
    );
    for (int i = 0; i < gltf.nodes.length; i++) {
      graph._visible[i] = true;
    }
    return graph;
  }

  /// Model-space bounds at a given explode factor (0 = assembled).
  static Aabb computeBounds(LoadedGltf gltf, {required double explodeFactor}) {
    final Aabb box = Aabb.empty();
    final List<Mat4> worlds = worldMatrices(gltf, explodeFactor: explodeFactor);
    for (int ni = 0; ni < gltf.nodes.length; ni++) {
      final GltfNode node = gltf.nodes[ni];
      if (node.meshIndex == null) {
        continue;
      }
      final Mat4 world = worlds[ni];
      for (final GltfPrimitive prim in gltf.meshes[node.meshIndex!]) {
        final List<double> p = prim.positions;
        for (int i = 0; i + 2 < p.length; i += 3) {
          box.expand(world.transformPoint(Vec3(p[i], p[i + 1], p[i + 2])));
        }
      }
    }
    return box;
  }

  /// World matrices for every node at [explodeFactor]. Deterministic:
  /// same input → same matrices, always.
  static List<Mat4> worldMatrices(
    LoadedGltf gltf, {
    required double explodeFactor,
    Map<int, Mat4>? animationOverride,
  }) {
    final int n = gltf.nodes.length;
    final List<Mat4> out = List<Mat4>.filled(n, Mat4.identity(),
        growable: false);
    final List<bool> done = List<bool>.filled(n, false, growable: false);
    final double f = explodeFactor.clamp(0.0, 1.0);

    Mat4 localOf(int i) {
      final GltfNode node = gltf.nodes[i];
      Mat4 local = Mat4.fromTRS(node.translation, node.rotation, node.scale);
      final Object? rawDistance = node.extras['explodeDist'];
      final double distance = rawDistance is num && rawDistance.isFinite
          ? rawDistance.toDouble() : 0.0;
      if (f > 0 && distance > 0) {
        final Object? rawDir = node.extras['explode'];
        if (rawDir is List && rawDir.length == 3) {
          Vec3 dir = Vec3(
            (rawDir[0] as num).toDouble(),
            (rawDir[1] as num).toDouble(),
            (rawDir[2] as num).toDouble(),
          );
          final double len = dir.length;
          if (len > 1e-9) {
            dir = dir * (1 / len);
            local = Mat4.translation(dir * (distance * f))
                .multiply(local);
          }
        }
      }
      final Mat4? anim = animationOverride?[i];
      if (anim != null) {
        local = anim.multiply(local);
      }
      return local;
    }

    Mat4 resolve(int i) {
      if (done[i]) {
        return out[i];
      }
      final GltfNode node = gltf.nodes[i];
      final Mat4 local = localOf(i);
      if (node.parentIndex == null) {
        out[i] = local;
      } else {
        out[i] = resolve(node.parentIndex!).multiply(local);
      }
      done[i] = true;
      return out[i];
    }

    for (int i = 0; i < n; i++) {
      resolve(i);
    }
    return out;
  }

  /// Effective visibility: a node is visible when every ancestor (and it
  /// itself) is toggled on.
  bool isVisible(int nodeIndex) {
    int? i = nodeIndex;
    while (i != null) {
      if (_visible[i] == false) {
        return false;
      }
      i = gltf.nodes[i].parentIndex;
    }
    return true;
  }

  void setComponentVisible(String componentId, bool visible) {
    final int? idx = componentByNode[componentId];
    if (idx != null) {
      _visible[idx] = visible;
    }
  }

  bool isComponentVisible(String componentId) {
    final int? idx = componentByNode[componentId];
    return idx == null ? true : isVisible(idx);
  }

  Map<int, bool> get visibilitySnapshot => Map<int, bool>.unmodifiable(_visible);

  void setAnimationOverride(int nodeIndex, Mat4? local) {
    if (local == null) {
      _animationOverride.remove(nodeIndex);
    } else {
      _animationOverride[nodeIndex] = local;
    }
  }

  void clearAnimationOverrides() => _animationOverride.clear();

  /// Current world matrices honouring visibility-independent transforms
  /// (visibility culling happens at draw time so hidden components keep
  /// their correct positions).
  List<Mat4> worldMatricesNow({required double explodeFactor}) =>
      SceneGraph.worldMatrices(
        gltf,
        explodeFactor: explodeFactor,
        animationOverride: _animationOverride,
      );
}

/// Deterministic explode offset for a component — exported for tests and
/// for the GLB exporter so written files match what the viewer shows.
Vec3 explodeOffsetFor(SceneComponent c, double factor) {
  final double f = math.max(0, math.min(1, factor));
  if (c.explodeDistance <= 0) {
    return Vec3.zero;
  }
  return c.explodeDirection * (c.explodeDistance * f);
}
