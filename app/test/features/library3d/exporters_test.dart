/// Exporters: GLB round-trip identity, STL millimetre convention with
/// an honest integrity report, and the STEP refusal string.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/library3d/domain/glb_loader.dart';
import 'package:mwp_workshop/features/library3d/export/glb_exporter.dart';
import 'package:mwp_workshop/features/library3d/export/model_export_service.dart';
import 'package:mwp_workshop/features/library3d/export/stl_exporter.dart';

void main() {
  final Uint8List source =
      File('assets/models/bearing-6204.glb').readAsBytesSync();
  final LoadedGltf gltf = const GlbLoader().load(source);

  group('GLB exporter', () {
    test('round-trips triangle count and reloads through the loader', () {
      final GlbExportResult out = const GlbExporter().export(gltf);
      expect(out.triangleCount, gltf.triangleCount);
      expect(out.bytes.length, greaterThan(1000));
      // GLB container magic 'glTF'.
      expect(String.fromCharCodes(out.bytes.sublist(0, 4)), 'glTF');
      // The re-serialised file must load under the same budgets.
      final LoadedGltf again = const GlbLoader().load(out.bytes);
      expect(again.triangleCount, gltf.triangleCount);
      expect(again.nodes.length, gltf.nodes.length);
      expect(again.meshes.length, gltf.meshes.length);
      expect(again.materials.length, gltf.materials.length);
    });
  });

  group('STL exporter', () {
    test('writes a genuine binary STL in millimetres with a report', () {
      final StlExportResult out = StlExporter().export(gltf);
      expect(out.report.refused, isFalse,
          reason: 'generated assets must pass the integrity gate: '
              '${out.report.refusalReason}');
      expect(out.report.trianglesWritten, gltf.triangleCount);
      expect(out.report.trianglesIn, gltf.triangleCount);
      expect(out.bytes.length,
          greaterThan(84 + out.report.trianglesWritten * 50 - 1),
          reason: '80-byte header + uint32 count +50 B per triangle');
      // Binary STL: bytes80..83 hold the little-endian triangle count.
      final ByteData view =
          ByteData.sublistView(out.bytes, 80, 84);
      expect(view.getUint32(0, Endian.little),
          out.report.trianglesWritten);
    });

    test('the service exposes the honest STEP refusal', () {
      expect(ModelExportService.stepUnavailable, contains('unavailable'));
      expect(ModelExportService.stepUnavailable,
          contains('validated CAD kernel'));
      expect(ModelExportService.stepUnavailable.toLowerCase(),
          isNot(contains('exported')));
    });
  });
}
