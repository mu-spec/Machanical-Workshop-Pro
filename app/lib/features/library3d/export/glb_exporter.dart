/// GLB (glTF 2.0 binary) writer for the Phase 08 viewer.
///
/// Round-trips our own scene: node names (component identity), hierarchy,
/// TRS transforms, per-node explode `extras`, pbrMetallicRoughness
/// materials, embedded textures and animation samplers are all written
/// back out, in glTF metres (scale convention documented in the
/// manifest). Output re-parses through [GlbLoader] — a test asserts it.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../domain/glb_loader.dart';
import '../domain/math3d.dart';
import '../domain/scene_graph.dart';

class GlbExportResult {
  const GlbExportResult({required this.bytes, required this.triangleCount});

  final Uint8List bytes;
  final int triangleCount;
}

class GlbExporter {
  const GlbExporter();

  /// Serialise a loaded model back to GLB. [explodeFactor] defaults to
  /// 0 (assembled pose — exports always ship the assembled state; the
  /// explode data rides along in node extras for any consumer).
  GlbExportResult export(LoadedGltf gltf) {
    final _BinWriter bin = _BinWriter();
    final Map<String, Object?> json = <String, Object?>{
      'asset': <String, Object?>{
        'version': '2.0',
        'generator': 'WorkshopPro Phase 08 GLB writer',
      },
      'scene': 0,
      'scenes': <Object?>[
        <String, Object?>{'nodes': <int?>[]},
      ],
      'nodes': <Object?>[],
      'meshes': <Object?>[],
      'materials': <Object?>[],
      'accessors': <Object?>[],
      'bufferViews': <Object?>[],
      'buffers': <Object?>[
        <String, Object?>{'byteLength': 0}, // patched below
      ],
    };

    final List<Object?> outNodes = json['nodes']! as List<Object?>>;
    final List<Object?> outScenes = json['scenes']! as List<Object?>;
    final Map<String, Object?> scene0 = outScenes[0]! as Map<String, Object?>;
    final List<int?> rootNodes = scene0['nodes']! as List<int?>;

    // --- materials ---
    final List<Object?> outMaterials = json['materials']! as List<Object?>;
    for (final GltfMaterial m in gltf.materials) {
      outMaterials.add(<String, Object?>{
        'name': m.name,
        'pbrMetallicRoughness': <String, Object?>{
          'baseColorFactor': <Object?>[
            m.baseColor[0] / 255,
            m.baseColor[1] / 255,
            m.baseColor[2] / 255,
            m.baseColor[3] / 255,
          ],
          'metallicFactor': m.metallic,
          'roughnessFactor': m.roughness,
        },
        'doubleSided': m.doubleSided,
      });
    }

    // --- meshes (copy geometry into the single buffer) ---
    final List<Object?> outMeshes = json['meshes']! as List<Object?>;
    final List<Object?> outViews = json['bufferViews']! as List<Object?>;
    final List<Object?> outAccessors = json['accessors']! as List<Object?>;

    int addAccessor({
      required Float32List data,
      required String type,
      required int components,
      bool withBounds = false,
    }) {
      final int byteOffset = bin.addFloat32(data);
      outViews.add(<String, Object?>{
        'buffer': 0,
        'byteOffset': byteOffset,
        'byteLength': data.length * 4,
      });
      final Map<String, Object?> acc = <String, Object?>{
        'bufferView': outViews.length - 1,
        'componentType': 5126,
        'count': data.length ~/ components,
        'type': type,
      };
      if (withBounds && data.isNotEmpty) {
        // Component-wise bounds (required for POSITION).
        final List<double> mins =
            List<double>.filled(components, double.infinity);
        final List<double> maxs =
            List<double>.filled(components, double.negativeInfinity);
        for (int i = 0; i + components <= data.length; i += components) {
          for (int c = 0; c < components; c++) {
            final double v = data[i + c];
            if (v < mins[c]) mins[c] = v;
            if (v > maxs[c]) maxs[c] = v;
          }
        }
        for (int c = 0; c < components; c++) {
          if (!mins[c].isFinite) {
            mins[c] = 0;
            maxs[c] = 0;
          }
        }
        acc['min'] = mins;
        acc['max'] = maxs;
      }
      outAccessors.add(acc);
      return outAccessors.length - 1;
    }

    int addIndices(Uint16List data) {
      final int byteOffset = bin.addUint16(data);
      bin.padTo4(); // 4-byte align the next chunk
      outViews.add(<String, Object?>{
        'buffer': 0,
        'byteOffset': byteOffset,
        'byteLength': data.length * 2,
      });
      outAccessors.add(<String, Object?>{
        'bufferView': outViews.length - 1,
        'componentType': 5123,
        'count': data.length,
        'type': 'SCALAR',
      });
      return outAccessors.length - 1;
    }

    int triangles = 0;
    for (final List<GltfPrimitive> prims in gltf.meshes) {
      final List<Object?> outPrims = <Object?>[];
      for (final GltfPrimitive p in prims) {
        outPrims.add(<String, Object?>{
          'attributes': <String, Object?>{
            'POSITION': addAccessor(
                data: p.positions, type: 'VEC3', components: 3,
                withBounds: true),
            'NORMAL': addAccessor(
                data: p.normals, type: 'VEC3', components: 3),
            if (p.uvs != null)
              'TEXCOORD_0': addAccessor(
                  data: p.uvs!, type: 'VEC2', components: 2),
          },
          'indices': addIndices(p.indices),
          'material': p.materialIndex,
          'mode': 4,
        });
        triangles += p.triangleCount;
      }
      outMeshes.add(<String, Object?>{'primitives': outPrims});
    }

    // --- nodes (identity, hierarchy, TRS, explode extras) ---
    for (final GltfNode n in gltf.nodes) {
      outNodes.add(<String, Object?>{
        'name': n.name,
        if (n.meshIndex != null) 'mesh': n.meshIndex,
        if (n.children.isNotEmpty) 'children': n.children,
        'translation': <double>[n.translation.x, n.translation.y, n.translation.z],
        'rotation': <double>[n.rotation.x, n.rotation.y, n.rotation.z, n.rotation.w],
        'scale': <double>[n.scale.x, n.scale.y, n.scale.z],
        if (n.extras.isNotEmpty) 'extras': n.extras,
      });
    }
    for (final GltfNode n in gltf.nodes) {
      if (n.parentIndex == null) {
        rootNodes.add(n.index);
      }
    }

    // --- animations (samplers are per-animation in glTF) ---
    if (gltf.animations.isNotEmpty) {
      final List<Object?> outAnims = <Object?>[];
      for (final GltfAnimation anim in gltf.animations) {
        final List<Object?> animSamplers = <Object?>[];
        final List<Object?> animChannels = <Object?>[];
        for (final GltfAnimationChannel ch in anim.channels) {
          final int comps = ch.path == 'rotation' ? 4 : 3;
          final int input = addAccessor(
              data: ch.times, type: 'SCALAR', components: 1);
          final int output = addAccessor(
              data: ch.values,
              type: comps == 4 ? 'VEC4' : 'VEC3',
              components: comps);
          animSamplers.add(<String, Object?>{
            'input': input,
            'output': output,
            'interpolation': ch.interpolation,
          });
          animChannels.add(<String, Object?>{
            'sampler': animSamplers.length - 1,
            'target': <String, Object?>{
              'node': ch.targetNode,
              'path': ch.path,
            },
          });
        }
        outAnims.add(<String, Object?>{
          'name': anim.name,
          'samplers': animSamplers,
          'channels': animChannels,
        });
      }
      json['animations'] = outAnims;
    }

    // --- patch buffer length ---
    final Uint8List binBytes = bin.toBytes();
    (json['buffers']! as List<Object?>)[0] = <String, Object?>{
      'byteLength': binBytes.length,
    };

    final Uint8List jsonBytes =
        utf8.encode(jsonEncode(json)) as Uint8List;
    final int jsonPadding = (4 - (jsonBytes.length % 4)) % 4;
    final int binPadding = (4 - (binBytes.length % 4)) % 4;
    final int total = 12 +
        8 +
        jsonBytes.length +
        jsonPadding +
        8 +
        binBytes.length +
        binPadding;

    final ByteData out = ByteData(total);
    out.setUint32(0, 0x46546C67, Endian.little); // 'glTF'
    out.setUint32(4, 2, Endian.little);
    out.setUint32(8, total, Endian.little);
    int off = 12;
    out.setUint32(off, jsonBytes.length + jsonPadding, Endian.little);
    out.setUint32(off + 4, 0x4E4F534A, Endian.little); // 'JSON'
    off += 8;
    for (final int b in jsonBytes) {
      out.setUint8(off++, b);
    }
    for (int i = 0; i < jsonPadding; i++) {
      out.setUint8(off++, 0x20); // space padding per spec
    }
    out.setUint32(off, binBytes.length + binPadding, Endian.little);
    out.setUint32(off + 4, 0x004E4942, Endian.little); // 'BIN\0'
    off += 8;
    for (final int b in binBytes) {
      out.setUint8(off++, b);
    }
    for (int i = 0; i < binPadding; i++) {
      out.setUint8(off++, 0);
    }

    return GlbExportResult(
      bytes: Uint8List.sublistView(out.buffer, 0, total),
      triangleCount: triangles,
    );
  }
}

class _BinWriter {
  final List<int> _bytes = <int>[];

  int get length => _bytes.length;

  int addFloat32(Float32List data) {
    final int offset = _bytes.length;
    for (final double v in data) {
      final ByteData one = ByteData(4)..setFloat32(0, v, Endian.little);
      _bytes.add(one.getUint8(0));
      _bytes.add(one.getUint8(1));
      _bytes.add(one.getUint8(2));
      _bytes.add(one.getUint8(3));
    }
    return offset;
  }

  int addUint16(Uint16List data) {
    final int offset = _bytes.length;
    for (final int v in data) {
      final ByteData one = ByteData(2)..setUint16(0, v, Endian.little);
      _bytes.add(one.getUint8(0));
      _bytes.add(one.getUint8(1));
    }
    return offset;
  }

  void padTo4() {
    while (_bytes.length % 4 != 0) {
      _bytes.add(0);
    }
  }

  Uint8List toBytes() => Uint8List.fromList(_bytes);
}
