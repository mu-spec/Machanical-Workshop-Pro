/// Software render pipeline for the Phase 08 viewer: orbit camera,
/// projection, per-triangle shading, genuine section-plane clipping and
/// model-space ray picking. Output is a depth-sorted list of screen
/// triangles that `viewer_painter.dart` strokes/fills through Flutter
/// Canvas — no GPU API, no game engine, deterministic and testable.
library;

import 'dart:typed_data';

import 'dart:math' as math;

import 'glb_loader.dart';
import 'math3d.dart';
import 'scene_graph.dart';

class RenderCamera {
  RenderCamera({
    this.yaw = 0.7,
    this.pitch = 0.35,
    this.distance = 0.3,
    Vec3? target,
    this.fovYRadians = 0.85,
  }) : target = target ?? Vec3.zero;

  /// Spherical angles around [target]; +yaw orbits right, +pitch looks
  /// from above. Distance is metres from the target.
  double yaw;
  double pitch;
  double distance;
  Vec3 target;
  double fovYRadians;

  Vec3 get eye => target +
      Vec3(
        math.cos(pitch) * math.sin(yaw),
        math.sin(pitch),
        math.cos(pitch) * math.cos(yaw),
      ) *
          distance;

  Mat4 viewMatrix() => Mat4.lookAt(eye, target, Vec3.up);

  Mat4 projectionMatrix(double aspect) =>
      Mat4.perspective(fovYRadians, aspect, _near(), _far());

  double _near() => math.max(distance * 0.01, 1e-4);
  double _far() => math.max(distance * 40, 10);

  /// Frame the given bounds with margin (fit model).
  void fit(Aabb bounds, {double margin = 1.35}) {
    if (bounds.isEmpty) {
      return;
    }
    target = bounds.center;
    final double radius = math.max(bounds.diagonal * 0.5, 1e-4);
    final double halfFov = fovYRadians / 2;
    distance = (radius / math.sin(halfFov)) * margin;
    pitch = 0.35;
  }

  /// Orbit by screen deltas (radians per pixel, scaled by the caller).
  void orbit(double dYaw, double dPitch) {
    yaw += dYaw;
    final double limit = math.pi / 2 - 0.05;
    pitch = (pitch + dPitch).clamp(-limit, limit);
  }

  /// Pan in the camera plane (metres).
  void pan(double dxScreen, double dyScreen, double viewportHeight) {
    final Mat4 view = viewMatrix();
    // Camera right/up expressed in world space.
    final Vec3 right = Vec3(view[0], view[4], view[8]);
    final Vec3 up = Vec3(view[1], view[5], view[9]);
    final double scale = distance * 0.0022;
    target = target - right * (dxScreen * scale) + up * (dyScreen * scale);
  }

  void zoom(double factor) {
    distance = (distance * factor).clamp(1e-4, 1e5);
  }

  void reset(Vec3 center, double radius) {
    yaw = 0.7;
    pitch = 0.35;
    target = center;
    distance = math.max(radius / math.sin(fovYRadians / 2) * 1.35, 1e-4);
  }
}

/// One screen-space triangle ready for Canvas drawing.
class ScreenTriangle {
  const ScreenTriangle({
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.depth,
    required this.color,
    required this.componentId,
    required this.frontFacing,
    required this.clipped,
  });

  final double x0, y0, x1, y1, x2, y2;
  /// Mean view-space distance (metres) for painter's-algorithm sorting.
  final double depth;
  /// Packed 0xRRGGBB after lighting.
  final int color;
  final String componentId;
  final bool frontFacing;
  /// True when the triangle was cut by the section plane (its geometry
  /// is genuine clipped geometry, not a drawn-on cutaway).
  final bool clipped;
}

class SectionPlane {
  const SectionPlane({required this.pointM, required this.normal});

  final Vec3 pointM;
  final Vec3 normal;

  /// Keep the half-space the viewer looks from: side(p) < 0 is kept.
  double side(Vec3 p) => normal.dot(p - pointM);
}

class RenderSettings {
  const RenderSettings({
    this.section,
    this.selectedComponentId,
    this.explodeFactor = 0,
  });

  final SectionPlane? section;

  /// Selected component id — the painter strokes its outline; picking
  /// and the Layers list both use the same identity.
  final String? selectedComponentId;
  final double explodeFactor;
}

class RenderPipeline {
  const RenderPipeline();

  /// Build a frame. [aspect] = width / height of the viewport.
  List<ScreenTriangle> buildFrame({
    required SceneGraph scene,
    required RenderCamera camera,
    required double width,
    required double height,
    required RenderSettings settings,
  }) {
    if (width <= 0 || height <= 0) {
      return const <ScreenTriangle>[];
    }
    final LoadedGltf gltf = scene.gltf;
    final List<Mat4> worlds =
        scene.worldMatricesNow(explodeFactor: settings.explodeFactor);
    final Mat4 view = camera.viewMatrix();
    final Mat4 proj = camera.projectionMatrix(width / height);
    final Mat4 viewProj = proj.multiply(view);
    final Vec3 eye = camera.eye;
    final SectionPlane? section = settings.section;

    // Light directions (world space).
    const Vec3 keyDir = Vec3(-0.45, 0.8, 0.35);
    const Vec3 fillDir = Vec3(0.6, 0.1, -0.5);

    final List<ScreenTriangle> out = <ScreenTriangle>[];

    for (int ni = 0; ni < gltf.nodes.length; ni++) {
      final GltfNode node = gltf.nodes[ni];
      if (node.meshIndex == null || !scene.isVisible(ni)) {
        continue;
      }
      final Mat4 world = worlds[ni];
      final Mat4 worldView = view.multiply(world);
      for (final GltfPrimitive prim in gltf.meshes[node.meshIndex!]) {
        final GltfMaterial mat = prim.materialIndex < gltf.materials.length
            ? gltf.materials[prim.materialIndex]
            : gltf.materials.first;
        final int baseR = mat.baseColor[0];
        final int baseG = mat.baseColor[1];
        final int baseB = mat.baseColor[2];
        // Flat texture sampling: one sample at the triangle centroid —
        // real texture data, bounded cost per triangle.
        int texR = 0, texG = 0, texB = 0;
        bool hasTexel = false;
        final int? texIndex = mat.textureIndex;
        if (texIndex != null &&
            texIndex < gltf.textures.length &&
            prim.uvs != null) {
          hasTexel = true; // sampled per-triangle below
        }

        final List<double> pos = prim.positions;
        final List<double> nrm = prim.normals;
        final List<int> idx = prim.indices;
        for (int t = 0; t + 2 < idx.length; t += 3) {
          final int i0 = idx[t] * 3;
          final int i1 = idx[t + 1] * 3;
          final int i2 = idx[t + 2] * 3;
          Vec3 w0 = world.transformPoint(
              Vec3(pos[i0], pos[i0 + 1], pos[i0 + 2]));
          Vec3 w1 = world.transformPoint(
              Vec3(pos[i1], pos[i1 + 1], pos[i1 + 2]));
          Vec3 w2 = world.transformPoint(
              Vec3(pos[i2], pos[i2 + 1], pos[i2 + 2]));

          // Geometric normal in world space (two-sided safe).
          Vec3 gn = (w1 - w0).cross(w2 - w0).normalized();

          // Section clip in world space (genuine geometry clip).
          bool clipped = false;
          List<Vec3> poly = <Vec3>[w0, w1, w2];
          if (section != null) {
            final List<Vec3> kept = <Vec3>[];
            for (int i = 0; i < poly.length; i++) {
              final Vec3 a = poly[i];
              final Vec3 b = poly[(i + 1) % poly.length];
              final double sa = section.side(a);
              final double sb = section.side(b);
              if (sa <= 0) {
                kept.add(a);
              }
              if ((sa < 0 && sb > 0) || (sa > 0 && sb < 0)) {
                final double tCut = sa / (sa - sb);
                kept.add(a.lerp(b, tCut));
              }
            }
            if (kept.length < 3) {
              continue;
            }
            if (kept.length != 3) {
              clipped = true;
            }
            poly = kept;
          }

          // Vertex normals (average of the three) → view space.
          Vec3 vn = Vec3(
            (nrm[i0] + nrm[i1] + nrm[i2]) / 3,
            (nrm[i0 + 1] + nrm[i1 + 1] + nrm[i2 + 1]) / 3,
            (nrm[i0 + 2] + nrm[i1 + 2] + nrm[i2 + 2]) / 3,
          );
          Vec3 worldN = world.transformDirection(vn);
          worldN = worldN.lengthSquared > 1e-12 ? worldN.normalized() : gn;
          if (gn.lengthSquared > 1e-12 && worldN.dot(gn) < 0) {
            worldN = -worldN; // always face the camera side of the face
          }

          // --- shading ---
          final double keyDiff =
              math.max(0.0, worldN.dot(keyDir.normalized()));
          final double fillDiff =
              math.max(0.0, worldN.dot(fillDir.normalized()));
          double r = baseR * (0.22 + 0.68 * keyDiff + 0.18 * fillDiff);
          double g = baseG * (0.22 + 0.68 * keyDiff + 0.18 * fillDiff);
          double b = baseB * (0.22 + 0.68 * keyDiff + 0.18 * fillDiff);
          // Blinn-ish specular from the key light.
          final Vec3 viewDir = (eye - w0).normalized();
          final Vec3 halfway = (keyDir.normalized() + viewDir).normalized();
          final double specStrength =
              (0.05 + mat.metallic * 0.55) * math.pow(1 - mat.roughness, 2).toDouble();
          final double spec = math.pow(
                  math.max(0.0, worldN.dot(halfway)), 24).toDouble() *
              specStrength *
              255;
          r += spec;
          g += spec;
          b += spec;

          if (hasTexel) {
            final Float32List uv = prim.uvs!;
            final int t0 = idx[t] * 2;
            final int t1 = idx[t + 1] * 2;
            final int t2 = idx[t + 2] * 2;
            final double uc = (uv[t0] + uv[t1] + uv[t2]) / 3;
            final double vc = (uv[t0 + 1] + uv[t1 + 1] + uv[t2 + 1]) / 3;
            final GltfTexture tex = gltf.textures[mat.textureIndex!];
            final int px = (uc.clamp(0.0, 0.9999) * tex.width).floor();
            final int py = (vc.clamp(0.0, 0.9999) * tex.height).floor();
            final int o = (py * tex.width + px) * 4;
            if (o + 3 < tex.rgba.length) {
              texR = tex.rgba[o];
              texG = tex.rgba[o + 1];
              texB = tex.rgba[o + 2];
              // modulate base colour with the texel
              r = r * texR / 255.0;
              g = g * texG / 255.0;
              b = b * texB / 255.0;
            }
          }

          // --- projection (fan for polygons created by the clipper) ---
          final int fanCount = poly.length - 2;
          for (int f = 0; f < fanCount; f++) {
            final List<Vec3> tri = <Vec3>[
              poly[0],
              poly[1 + f],
              poly[2 + f],
            ];
            final List<double> sx = <double>[];
            final List<double> sy = <double>[];
            final List<double> dep = <double>[];
            bool behind = false;
            for (final Vec3 wp in tri) {
              final List<double> clip = viewProj
                  .transformVec4(<double>[wp.x, wp.y, wp.z, 1.0]);
              if (clip[3] <= 1e-6) {
                behind = true;
                break;
              }
              final double cx = clip[0] / clip[3];
              final double cy = clip[1] / clip[3];
              final double cz = clip[2] / clip[3];
              if (cz < -1 || cz > 1) {
                behind = true;
                break;
              }
              sx.add((cx * 0.5 + 0.5) * width);
              sy.add((0.5 - cy * 0.5) * height);
              dep.add((eye - wp).length);
            }
            if (behind) {
              continue; // vertex behind the near plane — clipped away
            }
            // Backface cull via signed screen area (CCW front in glTF).
            final double area = (sx[1] - sx[0]) * (sy[2] - sy[0]) -
                (sx[2] - sx[0]) * (sy[1] - sy[0]);
            final bool front = area < 0; // y-down screen flips the sign
            if (!front && !mat.doubleSided && section == null) {
              continue;
            }
            if (area.abs() < 1e-9) {
              continue;
            }
            final double depth = (dep[0] + dep[1] + dep[2]) / 3;
            out.add(ScreenTriangle(
              x0: sx[0],
              y0: sy[0],
              x1: sx[1],
              y1: sy[1],
              x2: sx[2],
              y2: sy[2],
              depth: depth,
              color: _pack(r, g, b),
              componentId: node.name,
              frontFacing: front,
              clipped: clipped,
            ));
          }
        }
      }
    }

    out.sort((ScreenTriangle a, ScreenTriangle b) => b.depth.compareTo(a.depth));
    return out;
  }

  static int _pack(double r, double g, double b) {
    final int ri = r.round().clamp(0, 255).toInt();
    final int gi = g.round().clamp(0, 255).toInt();
    final int bi = b.round().clamp(0, 255).toInt();
    return (ri << 16) | (gi << 8) | bi;
  }

  /// Cast a ray through pixel ([px], [py]) (CSS pixels of the viewport)
  /// and return the nearest visible surface in model space (metres).
  ///
  /// This is the measurement foundation: results are world coordinates,
  /// never screen distances.
  SceneHit? pick({
    required SceneGraph scene,
    required RenderCamera camera,
    required double width,
    required double height,
    required double px,
    required double py,
    double explodeFactor = 0,
    SectionPlane? section,
  }) {
    if (width <= 0 || height <= 0) {
      return null;
    }
    final double ndcX = (px / width) * 2 - 1;
    final double ndcY = 1 - (py / height) * 2;
    final Mat4 viewProj =
        camera.projectionMatrix(width / height).multiply(camera.viewMatrix());
    final Mat4? inv = viewProj.inverse();
    if (inv == null) {
      return null;
    }
    final List<double> near =
        inv.transformVec4(<double>[ndcX, ndcY, -1, 1]);
    final List<double> far =
        inv.transformVec4(<double>[ndcX, ndcY, 1, 1]);
    if (near[3] == 0 || far[3] == 0) {
      return null;
    }
    final Vec3 pNear = Vec3(near[0] / near[3], near[1] / near[3], near[2] / near[3]);
    final Vec3 pFar = Vec3(far[0] / far[3], far[1] / far[3], far[2] / far[3]);
    final Vec3 dir = (pFar - pNear).normalized();

    final List<Mat4> worlds =
        scene.worldMatricesNow(explodeFactor: explodeFactor);
    SceneHit? best;
    double bestT = double.infinity;

    for (int ni = 0; ni < scene.gltf.nodes.length; ni++) {
      final GltfNode node = scene.gltf.nodes[ni];
      if (node.meshIndex == null || !scene.isVisible(ni)) {
        continue;
      }
      final Mat4 world = worlds[ni];
      final Mat4? invWorld = world.inverse();
      if (invWorld == null) {
        continue;
      }
      // Ray into model-local space of this node.
      final Vec3 oLocal = invWorld.transformPoint(pNear);
      final Vec3 dLocal =
          invWorld.transformDirection(dir).normalized();
      for (final GltfPrimitive prim in scene.gltf.meshes[node.meshIndex!]) {
        final List<double> pos = prim.positions;
        final List<int> idx = prim.indices;
        for (int t = 0; t + 2 < idx.length; t += 3) {
          final int i0 = idx[t] * 3;
          final int i1 = idx[t + 1] * 3;
          final int i2 = idx[t + 2] * 3;
          final Vec3 a = Vec3(pos[i0], pos[i0 + 1], pos[i0 + 2]);
          final Vec3 b = Vec3(pos[i1], pos[i1 + 1], pos[i1 + 2]);
          final Vec3 c = Vec3(pos[i2], pos[i2 + 1], pos[i2 + 2]);
          final double? hitT = _rayTriangle(oLocal, dLocal, a, b, c);
          if (hitT == null || hitT <= 0 || hitT >= bestT) {
            continue;
          }
          final Vec3 localHit = oLocal + dLocal * hitT;
          final Vec3 worldHit = world.transformPoint(localHit);
          // Section plane rejects hits on the hidden side.
          if (section != null && section.side(worldHit) > 0) {
            continue;
          }
          // Distance measured along the true world ray.
          final double worldT = (worldHit - pNear).length;
          if (worldT < bestT) {
            bestT = worldT;
            best = SceneHit(
              componentId: node.name,
              pointM: worldHit,
              distance: worldT,
            );
          }
        }
      }
    }
    return best;
  }

  /// Möller–Trumbore, double-sided.
  static double? _rayTriangle(
      Vec3 o, Vec3 d, Vec3 a, Vec3 b, Vec3 c) {
    const double eps = 1e-9;
    final Vec3 e1 = b - a;
    final Vec3 e2 = c - a;
    final Vec3 p = d.cross(e2);
    final double det = e1.dot(p);
    if (det.abs() < eps) {
      return null;
    }
    final double invDet = 1.0 / det;
    final Vec3 tv = o - a;
    final double u = tv.dot(p) * invDet;
    if (u < -1e-7 || u > 1 + 1e-7) {
      return null;
    }
    final Vec3 q = tv.cross(e1);
    final double v = d.dot(q) * invDet;
    if (v < -1e-7 || u + v > 1 + 1e-7) {
      return null;
    }
    final double t = e2.dot(q) * invDet;
    return t > eps ? t : null;
  }

  /// Distance between two picked model-space points — the only measure
  /// the app ever reports (metres; UI formats via the unit system).
  static double pointDistanceM(Vec3 a, Vec3 b) => (a - b).length;
}
