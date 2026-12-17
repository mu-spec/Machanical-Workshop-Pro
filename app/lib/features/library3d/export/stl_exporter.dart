/// Binary STL writer for the Phase 08 viewer's geometry export.
///
/// Conventions and honesty rules enforced in code:
/// * glTF coordinates are metres; STL is written in **millimetres**
///   (×1000) — the header states the convention and the factor.
/// * Every coordinate and normal must be finite; non-finite geometry is
///   refused (`MeshIntegrityReport.refused`), never silently dropped.
/// * Degenerate triangles (zero area) are skipped and counted.
/// * Watertightness is *measured* (boundary-edge count from shared
///   vertex positions) and reported as a fact about THIS mesh — never as
///   a manufacturing guarantee. The export screen repeats the limitation:
///   STL carries no units, tolerances or material data, and this mesh has
///   not been validated for manufacturing.
library;

import 'dart:typed_data';

import '../domain/glb_loader.dart';
import '../domain/math3d.dart';
import '../domain/scene_graph.dart';

class MeshIntegrityReport {
  const MeshIntegrityReport({
    required this.trianglesIn,
    required this.trianglesWritten,
    required this.degenerateSkipped,
    required this.boundaryEdges,
    required this.closedSurface,
    required this.refused,
    this.refusalReason,
  });

  final int trianglesIn;
  final int trianglesWritten;
  final int degenerateSkipped;

  /// Edges used by exactly one triangle (position-keyed). Zero means the
  /// surface is closed *as tessellated* — a measured property, not a
  /// certification.
  final int boundaryEdges;
  final bool closedSurface;
  final bool refused;
  final String? refusalReason;

  List<String> limitationNotes() => <String>[
        'STL stores no units — this file is millimetres (scale ×1000 from '
            'the viewer’s metre coordinates).',
        'STL stores no tolerances, material, colour or part names.',
        'Mesh integrity: ${boundaryEdges == 0 ? 'closed as tessellated' : '$boundaryEdges boundary edge(s) — open surface'}, '
            '$degenerateSkipped degenerate triangle(s) skipped. '
            'Not validated for manufacturing.',
      ];
}

class StlExportResult {
  const StlExportResult({
    required this.bytes,
    required this.report,
  });

  final Uint8List bytes;
  final MeshIntegrityReport report;
}

class StlExporter {
  const StlExporter({this.scaleToMillimetres = 1000.0});

  /// glTF metre → STL unit factor (millimetres by convention above).
  final double scaleToMillimetres;

  /// Export the assembled pose (explodeFactor 0) of [gltf].
  StlExportResult export(LoadedGltf gltf, {double explodeFactor = 0}) {
    final List<Mat4> worlds =
        SceneGraph.worldMatrices(gltf, explodeFactor: explodeFactor);

    int trianglesIn = 0;
    int degenerate = 0;
    int written = 0;

    // Collect triangles first so integrity can be refused before bytes
    // are produced (no half-written file on bad geometry).
    final List<_StlTri> tris = <_StlTri>[];
    final Map<String, int> edgeUse = <String, int>{};

    for (int ni = 0; ni < gltf.nodes.length; ni++) {
      final GltfNode node = gltf.nodes[ni];
      if (node.meshIndex == null) {
        continue;
      }
      final Mat4 world = worlds[ni];
      for (final GltfPrimitive prim in gltf.meshes[node.meshIndex!]) {
        final List<double> pos = prim.positions;
        final List<int> idx = prim.indices;
        for (int t = 0; t + 2 < idx.length; t += 3) {
          trianglesIn++;
          final int i0 = idx[t] * 3;
          final int i1 = idx[t + 1] * 3;
          final int i2 = idx[t + 2] * 3;
          Vec3 a = world.transformPoint(Vec3(pos[i0], pos[i0 + 1], pos[i0 + 2]));
          Vec3 b = world.transformPoint(Vec3(pos[i1], pos[i1 + 1], pos[i1 + 2]));
          Vec3 c = world.transformPoint(Vec3(pos[i2], pos[i2 + 1], pos[i2 + 2]));
          if (!a.isFinite || !b.isFinite || !c.isFinite) {
            return StlExportResult(
              bytes: Uint8List(0),
              report: MeshIntegrityReport(
                trianglesIn: trianglesIn,
                trianglesWritten: 0,
                degenerateSkipped: 0,
                boundaryEdges: 0,
                closedSurface: false,
                refused: true,
                refusalReason: 'non-finite vertex coordinate',
              ),
            );
          }
          Vec3 n = (b - a).cross(c - a);
          final double area2 = n.length;
          if (area2 < 1e-14) {
            degenerate++;
            continue;
          }
          n = n * (1 / area2);
          a = a * scaleToMillimetres;
          b = b * scaleToMillimetres;
          c = c * scaleToMillimetres;
          tris.add(_StlTri(n, a, b, c));
          written++;
          _countEdge(edgeUse, a, b);
          _countEdge(edgeUse, b, c);
          _countEdge(edgeUse, c, a);
        }
      }
    }

    if (tris.isEmpty) {
      return StlExportResult(
        bytes: Uint8List(0),
        report: MeshIntegrityReport(
          trianglesIn: trianglesIn,
          trianglesWritten: 0,
          degenerateSkipped: degenerate,
          boundaryEdges: 0,
          closedSurface: false,
          refused: true,
          refusalReason: 'no drawable triangles',
        ),
      );
    }

    int boundary = 0;
    for (final int count in edgeUse.values) {
      if (count == 1) {
        boundary++;
      }
    }

    final ByteData out = ByteData(84 + tris.length * 50);
    final String header =
        'WorkshopPro STL — units: millimetres (x1000 from metres); '
        'not validated for manufacturing';
    for (int i = 0; i < 80; i++) {
      out.setUint8(
          i,
          i < header.length
              ? header.codeUnitAt(i)
              : 0x20);
    }
    out.setUint32(80, tris.length, Endian.little);
    int off = 84;
    for (final _StlTri t in tris) {
      out.setFloat32(off, t.n.x, Endian.little);
      out.setFloat32(off + 4, t.n.y, Endian.little);
      out.setFloat32(off + 8, t.n.z, Endian.little);
      out.setFloat32(off + 12, t.a.x, Endian.little);
      out.setFloat32(off + 16, t.a.y, Endian.little);
      out.setFloat32(off + 20, t.a.z, Endian.little);
      out.setFloat32(off + 24, t.b.x, Endian.little);
      out.setFloat32(off + 28, t.b.y, Endian.little);
      out.setFloat32(off + 32, t.b.z, Endian.little);
      out.setFloat32(off + 36, t.c.x, Endian.little);
      out.setFloat32(off + 40, t.c.y, Endian.little);
      out.setFloat32(off + 44, t.c.z, Endian.little);
      out.setUint16(off + 48, 0, Endian.little);
      off += 50;
    }

    return StlExportResult(
      bytes: Uint8List.sublistView(out.buffer, 0, out.lengthInBytes),
      report: MeshIntegrityReport(
        trianglesIn: trianglesIn,
        trianglesWritten: written,
        degenerateSkipped: degenerate,
        boundaryEdges: boundary,
        closedSurface: boundary == 0,
        refused: false,
      ),
    );
  }

  static void _countEdge(Map<String, int> use, Vec3 a, Vec3 b) {
    final String ka = _key(a);
    final String kb = _key(b);
    final String e = ka.compareTo(kb) <= 0 ? '$ka|$kb' : '$kb|$ka';
    use[e] = (use[e] ?? 0) + 1;
  }

  /// Quantise to 1 µm (0.001 mm) so float noise does not fake boundary
  /// edges — recorded as part of the integrity convention.
  static String _key(Vec3 p) =>
      '${(p.x * 1000).round()},${(p.y * 1000).round()},${(p.z * 1000).round()}';
}

class _StlTri {
  _StlTri(this.n, this.a, this.b, this.c);

  final Vec3 n;
  final Vec3 a;
  final Vec3 b;
  final Vec3 c;
}
