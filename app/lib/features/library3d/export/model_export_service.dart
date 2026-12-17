/// m68 model exports (spec deliverable 9): GLB (identity re-serialise),
/// STL (genuine mesh, millimetre convention, no watertight claim),
/// DXF through the Phase 04 writer, and STEP honestly unavailable.
///
/// The DXF path reuses `writeDxf(PatternDesign)` by projecting each
/// component's world-space bounding box onto the XY plane — exact
/// axis-aligned footprints, disclosed as footprints (never a
/// "flat pattern" of a 3D body). Per-component footprints ride the
/// component hierarchy so downstream cutting sees the real layout of
/// parts, not one overall rectangle.
library;

import '../../fabrication/domain/geometry/geom_types.dart';
import '../../fabrication/domain/geometry/vec.dart' show Vec2;
import '../../fabrication/domain/export/dxf_writer.dart';
import '../../fabrication/domain/pattern/pattern_dto.dart';
import '../domain/math3d.dart';
import '../domain/glb_loader.dart';
import '../domain/model_manifest.dart';
import '../domain/scene_graph.dart';
import 'glb_exporter.dart';
import 'stl_exporter.dart';

class ModelExportService {
  const ModelExportService();

  GlbExportResult toGlb(LoadedGltf gltf) => GlbExporter().export(gltf);

  StlExportResult toStl(LoadedGltf gltf) => StlExporter().export(gltf);

  /// DXF of component footprints (metres → mm inside the Phase 04
  /// writer). Notes disclose the projection.
  String toDxf({
    required LoadedGltf gltf,
    required ModelEntry entry,
  }) {
    final SceneGraph scene = SceneGraph.of(gltf);
    final List<SceneComponent> roots = <SceneComponent>[
      for (final SceneComponent c in scene.components)
        if (c.parentId == null) c,
    ];
    final List<SceneComponent> pieces = roots.isEmpty
        ? <SceneComponent>[...scene.components]
        : roots;

    final List<Mat4> worlds =
        SceneGraph.worldMatrices(gltf, explodeFactor: 0);
    final List<PatternPiece> out = <PatternPiece>[];
    int index = 0;
    for (final SceneComponent c in pieces) {
      final Aabb? box =
          _nodeSubtreeBounds(gltf, worlds, c.nodeIndex);
      if (box == null || box.isEmpty) {
        continue;
      }
      // Project the 3D box onto XY: a true axis-aligned footprint.
      final double minX = box.min.x;
      final double minY = box.min.y;
      final double maxX = box.max.x;
      final double maxY = box.max.y;
      if (!(maxX - minX > 1e-6) || !(maxY - minY > 1e-6)) {
        continue;
      }
      final Contour2 outer = Contour2.polygon(<Vec2>[
        Vec2(minX, minY),
        Vec2(maxX, minY),
        Vec2(maxX, maxY),
        Vec2(minX, maxY),
      ]);
      final double w = maxX - minX;
      final double h = maxY - minY;
      out.add(PatternPiece(
        pieceId: c.id,
        label: c.label,
        index: index++,
        outerContours: <Contour2>[outer],
        holes: const <Contour2>[],
        netAreaM2: w * h,
        grossAreaM2: w * h,
        perimeterM: 2 * (w + h),
        cutPathLengthM: 2 * (w + h),
        bbox: BBox2(minX: minX, minY: minY, maxX: maxX, maxY: maxY),
      ));
    }

    final PatternDesign design = PatternDesign(
      designId: 'model-${entry.id}',
      revision: 1,
      familyId: 'model-footprint',
      engineId: 'model-footprint',
      engineVersion: 1,
      enteredValues: const <String, double>{},
      enteredUnits: const <String, String>{},
      canonicalDims: const <String, double>{},
      material: const MaterialSnapshot(
        materialId: '',
        grade: 'not specified by model',
        condition: '',
        revision: 'n/a',
        densityKgM3: 0,
        densityBasis: 'library-reference',
        densityNote: 'Model exports carry no material claim.',
      ),
      thicknessM: 0,
      quantity: 1,
      pieces: out,
      allowances: const AllowanceSet(),
      validation: PatternValidation(status: PatternStatus.valid),
      approximation: const ApproximationInfo(
        method: 'axis-aligned footprint projection',
        maxErrorM: 0,
        basis: 'world-space bounding box of each component projected '
            'onto the XY plane — exact for the box, not a body outline',
      ),
      references: <String>[
        'model ${entry.name} (${entry.id}), geometry revision '
            '${entry.geometryRevision}',
      ],
      inputFingerprint: 'model-dxf:${entry.id}:${entry.geometryRevision}',
      generatedAt: DateTime.now(),
      notes: const <String>[
        'Component footprints from a 3D model — axis-aligned XY '
            'projection of each component bounding box. Not a flat '
            'pattern and not a machinable contour of the solid.',
      ],
    );
    return writeDxf(design);
  }

  /// STEP needs a validated CAD kernel we do not ship — the UI shows
  /// this exact string rather than a fake file.
  static const String stepUnavailable =
      'STEP export is unavailable in this version: it requires a '
      'validated CAD kernel, and shipping an unvalidated converter '
      'would misrepresent the result. Use STL (mesh) or DXF '
      '(component footprints) instead.';

  /// Subtree world-space bounds for a node (mesh vertices of the node
  /// and all descendants). Null when the subtree has no geometry.
  static Aabb? _nodeSubtreeBounds(
    LoadedGltf gltf,
    List<Mat4> worlds,
    int rootIndex,
  ) {
    double minX = double.infinity, minY = double.infinity;
    double minZ = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    double maxZ = -double.infinity;
    bool any = false;

    void visit(int ni) {
      final GltfNode node = gltf.nodes[ni];
      final int? meshIndex = node.meshIndex;
      if (meshIndex != null) {
        final Mat4 world = worlds[ni];
        for (final GltfPrimitive prim in gltf.meshes[meshIndex]) {
          final List<double> pos = prim.positions;
          for (int i = 0; i + 2 < pos.length; i += 3) {
            final Vec3 p = world
                .transformPoint(Vec3(pos[i], pos[i + 1], pos[i + 2]));
            any = true;
            if (p.x < minX) minX = p.x;
            if (p.y < minY) minY = p.y;
            if (p.z < minZ) minZ = p.z;
            if (p.x > maxX) maxX = p.x;
            if (p.y > maxY) maxY = p.y;
            if (p.z > maxZ) maxZ = p.z;
          }
        }
      }
      for (final int child in node.children) {
        visit(child);
      }
    }

    visit(rootIndex);
    if (!any) {
      return null;
    }
    return Aabb(Vec3(minX, minY, minZ), Vec3(maxX, maxY, maxZ));
  }
}
