/// GLB / glTF 2.0 loader for the Phase 08 viewer.
///
/// Pure Dart: container parsing, accessor decoding, node hierarchy,
/// materials, embedded textures (decoded lazily through `dart:ui` with a
/// hard size bound) and animation samplers. No game engine, no GPU
/// dependency — geometry arrives as plain typed data for the software
/// rasteriser in `render_pipeline.dart`.
///
/// Failure is always explicit: malformed input throws [GlbLoadException]
/// with a reason the UI maps to the `unavailable-model` /
/// `unsupported-device` / `rendering-failure` states.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'math3d.dart';

/// Decoded texture bitmap handed back by the injected decoder.
class TextureBitmap {
  const TextureBitmap({
    required this.rgba,
    required this.width,
    required this.height,
  });

  final Uint8List rgba;
  final int width;
  final int height;
}

/// Decoder contract: encoded image bytes + max edge + image index →
/// RGBA within the bound, or null when the image cannot be decoded.
/// The index lets callers pre-decode asynchronously and answer from a
/// cache (the loader itself stays synchronous and pure).
typedef TextureDecoder = TextureBitmap? Function(
    Uint8List bytes, int maxEdge, int imageIndex);

/// Bounded budgets — a device that cannot hold these gets an honest
/// `unsupported-device` refusal instead of a frozen frame.
class RenderBudgets {
  const RenderBudgets({
    this.maxTriangles = 120000,
    this.maxTextureEdge = 512,
    this.maxNodes = 2048,
    this.maxFileBytes = 32 * 1024 * 1024,
  });

  final int maxTriangles;
  final int maxTextureEdge;
  final int maxNodes;
  final int maxFileBytes;
}

class GlbLoadException implements Exception {
  const GlbLoadException(this.reason, {this.detail = ''});

  /// Machine-readable reason: `not-glb`, `bad-json`, `missing-buffer`,
  /// `bad-accessor`, `budget-triangles`, `budget-texture`, `budget-nodes`,
  /// `budget-file`, `no-meshes`, `unsupported`.
  final String reason;
  final String detail;

  @override
  String toString() => 'GlbLoadException($reason${detail.isEmpty ? '' : ': $detail'})';
}

class GltfMaterial {
  const GltfMaterial({
    required this.name,
    required this.baseColor,
    required this.metallic,
    required this.roughness,
    this.textureIndex,
    this.doubleSided = false,
  });

  final String name;
  /// RGBA 0..255.
  final List<int> baseColor;
  final double metallic;
  final double roughness;
  final int? textureIndex;
  final bool doubleSided;
}

class GltfTexture {
  const GltfTexture({
    required this.name,
    required this.rgba,
    required this.width,
    required this.height,
  });

  final String name;
  final Uint8List rgba;
  final int width;
  final int height;
}

/// One mesh primitive: triangles only (our generator and the exporter
/// never emit triangle strips/fans; strip input is refused up front).
class GltfPrimitive {
  const GltfPrimitive({
    required this.positions,
    required this.normals,
    required this.uvs,
    required this.indices,
    required this.materialIndex,
  });

  /// xyz triplets in metres.
  final Float32List positions;
  final Float32List normals;
  final Float32List? uvs;
  final Uint16List indices;
  final int materialIndex;

  int get triangleCount => indices.length ~/ 3;
}

class GltfNode {
  GltfNode({
    required this.name,
    required this.index,
    this.meshIndex,
    required this.children,
    required this.translation,
    required this.rotation,
    required this.scale,
    required this.extras,
    this.parentIndex,
  });

  final String name;
  final int index;
  final int? meshIndex;
  final List<int> children;
  final Vec3 translation;
  final Quat rotation;
  final Vec3 scale;
  final Map<String, Object?> extras;
  int? parentIndex;
}

class GltfAnimationChannel {
  const GltfAnimationChannel({
    required this.targetNode,
    required this.path,
    required this.times,
    required this.values,
    required this.interpolation,
  });

  final int targetNode;
  /// `translation` | `rotation` | `scale`.
  final String path;
  final Float32List times;
  final Float32List values;
  /// `LINEAR` | `STEP` (catmull-rom refused by the player).
  final String interpolation;

  double get duration => times.isEmpty ? 0 : times.last;
}

class GltfAnimation {
  const GltfAnimation({required this.name, required this.channels});

  final String name;
  final List<GltfAnimationChannel> channels;

  double get duration =>
      channels.isEmpty ? 0 : channels.map((c) => c.duration).reduce(
            (a, b) => a > b ? a : b,
          );
}

/// A fully decoded model, ready for the scene graph.
class LoadedGltf {
  LoadedGltf({
    required this.nodes,
    required this.meshes,
    required this.materials,
    required this.textures,
    required this.animations,
    required this.triangleCount,
    required this.assetBytes,
    required this.generation,
  });

  final List<GltfNode> nodes;
  final List<List<GltfPrimitive>> meshes;
  final List<GltfMaterial> materials;
  final List<GltfTexture> textures;
  final List<GltfAnimation> animations;
  final int triangleCount;
  final int assetBytes;
  /// glTF `asset.generator` — records which build produced the file.
  final String generation;

  /// Root nodes (no parent).
  List<GltfNode> get roots =>
      nodes.where((n) => n.parentIndex == null).toList(growable: false);
}

class GlbLoader {
  const GlbLoader({this.budgets = const RenderBudgets()});

  final RenderBudgets budgets;

  /// Decode a GLB byte stream. [decodeTextures] is injected so callers
  /// (and tests) can substitute a fake image decoder or skip textures.
  LoadedGltf load(
    Uint8List bytes, {
    TextureDecoder? tryDecodeTexture,
  }) {
    if (bytes.length > budgets.maxFileBytes) {
      throw const GlbLoadException('budget-file');
    }
    if (bytes.length < 12) {
      throw const GlbLoadException('not-glb', detail: 'shorter than header');
    }
    final ByteData view =
        ByteData.sublistView(bytes, 0, bytes.length);
    final int magic = view.getUint32(0, Endian.little);
    if (magic != 0x46546C67) {
      // 'glTF'
      throw const GlbLoadException('not-glb', detail: 'bad magic');
    }
    final int version = view.getUint32(4, Endian.little);
    if (version != 2) {
      throw GlbLoadException('unsupported', detail: 'glTF version $version');
    }
    final int declaredLength = view.getUint32(8, Endian.little);
    if (declaredLength > bytes.length) {
      throw const GlbLoadException('not-glb', detail: 'truncated container');
    }

    // Chunk 0 must be JSON.
    int offset = 12;
    if (offset + 8 > bytes.length) {
      throw const GlbLoadException('not-glb', detail: 'missing json chunk');
    }
    final int jsonLength = view.getUint32(offset, Endian.little);
    final int jsonType = view.getUint32(offset + 4, Endian.little);
    if (jsonType != 0x4E4F534A) {
      // 'JSON'
      throw const GlbLoadException('bad-json', detail: 'first chunk is not JSON');
    }
    offset += 8;
    if (offset + jsonLength > bytes.length) {
      throw const GlbLoadException('bad-json', detail: 'truncated json chunk');
    }
    final String jsonText = utf8.decode(
      bytes.sublist(offset, offset + jsonLength),
      allowMalformed: false,
    );
    offset += jsonLength;

    Map<String, Object?> json;
    try {
      final Object? parsed = jsonDecode(jsonText);
      if (parsed is! Map<String, Object?>) {
        throw const FormatException('root is not an object');
      }
      json = parsed;
    } on FormatException catch (e) {
      throw GlbLoadException('bad-json', detail: e.message);
    }

    // Chunk 1: BIN (optional but required when accessors reference it).
    Uint8List bin = Uint8List(0);
    if (offset + 8 <= bytes.length) {
      final int binLength = view.getUint32(offset, Endian.little);
      final int binType = view.getUint32(offset + 4, Endian.little);
      offset += 8;
      if (binType == 0x004E4942 && offset + binLength <= bytes.length) {
        // 'BIN\0'
        bin = Uint8List.sublistView(bytes, offset, offset + binLength);
      }
    }

    return _decode(
      json: json,
      bin: bin,
      assetBytes: bytes.length,
      tryDecodeTexture: tryDecodeTexture,
    );
  }

  LoadedGltf _decode({
    required Map<String, Object?> json,
    required Uint8List bin,
    required int assetBytes,
    required TextureDecoder? tryDecodeTexture,
  }) {
    final List<Object?> bufferViews =
        (json['bufferViews'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> accessors =
        (json['accessors'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> meshes =
        (json['meshes'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> nodesJson =
        (json['nodes'] as List<Object?>?) ?? const <Object?>[];

    if (nodesJson.length > budgets.maxNodes) {
      throw GlbLoadException('budget-nodes', detail: '${nodesJson.length}');
    }

    ByteData bufferView(int index) {
      if (index < 0 || index >= bufferViews.length) {
        throw GlbLoadException('bad-accessor', detail: 'bufferView $index');
      }
      final Map<String, Object?> bv =
          bufferViews[index]! as Map<String, Object?>;
      final int start = (bv['byteOffset'] as int?) ?? 0;
      final int len = bv['byteLength'] as int;
      if (start < 0 || len < 0 || start + len > bin.length) {
        throw const GlbLoadException('bad-accessor', detail: 'bufferView out of range');
      }
      return ByteData.sublistView(bin, start, start + len);
    }

    const int componentTypeSize = <int, int>{
      5120: 1, // BYTE
      5121: 1, // UNSIGNED_BYTE
      5122: 2, // SHORT
      5123: 2, // UNSIGNED_SHORT
      5125: 4, // UNSIGNED_INT
      5126: 4, // FLOAT
    };

    Float32List readFloats(int accessorIndex, int expectedComponents) {
      if (accessorIndex < 0 || accessorIndex >= accessors.length) {
        throw GlbLoadException('bad-accessor', detail: 'index $accessorIndex');
      }
      final Map<String, Object?> acc =
          accessors[accessorIndex]! as Map<String, Object?>;
      final int type = acc['componentType'] as int;
      final String typeName = acc['type'] as String;
      final int count = acc['count'] as int;
      if (type != 5126) {
        throw GlbLoadException('bad-accessor', detail: 'expected FLOAT, got $type');
      }
      const int comps = <String, int>{
        'SCALAR': 1,
        'VEC2': 2,
        'VEC3': 3,
        'VEC4': 4,
      }[typeName]!;
      if (comps != expectedComponents) {
        throw GlbLoadException('bad-accessor', detail: 'expected VEC$expectedComponents');
      }
      final int bvIndex = acc['bufferView'] as int;
      final ByteData data = bufferView(bvIndex);
      final int accOffset = (acc['byteOffset'] as int?) ?? 0;
      final int stride = (acc['byteStride'] as int?) ?? comps * 4;
      if (accOffset + (count - 1) * stride + comps * 4 > data.lengthInBytes) {
        throw const GlbLoadException('bad-accessor', detail: 'reads past bufferView');
      }
      final Float32List out = Float32List(count * comps);
      for (int i = 0; i < count; i++) {
        for (int c = 0; c < comps; c++) {
          out[i * comps + c] =
              data.getFloat32(accOffset + i * stride + c * 4, Endian.little);
        }
      }
      for (final double v in out) {
        if (!v.isFinite) {
          throw const GlbLoadException('bad-accessor', detail: 'non-finite vertex');
        }
      }
      return out;
    }

    Uint16List readIndices(int accessorIndex) {
      if (accessorIndex < 0 || accessorIndex >= accessors.length) {
        throw GlbLoadException('bad-accessor', detail: 'index $accessorIndex');
      }
      final Map<String, Object?> acc =
          accessors[accessorIndex]! as Map<String, Object?>;
      final int type = acc['componentType'] as int;
      final int count = acc['count'] as int;
      final int bvIndex = acc['bufferView'] as int;
      final ByteData data = bufferView(bvIndex);
      final int accOffset = (acc['byteOffset'] as int?) ?? 0;
      if (type == 5123) {
        // UNSIGNED_SHORT
        if (accOffset + count * 2 > data.lengthInBytes) {
          throw const GlbLoadException('bad-accessor', detail: 'index overflow');
        }
        final Uint16List out = Uint16List(count);
        for (int i = 0; i < count; i++) {
          out[i] = data.getUint16(accOffset + i * 2, Endian.little);
        }
        return out;
      }
      if (type == 5125) {
        // UNSIGNED_INT — widen, refusing >16-bit indices (budget cap).
        if (accOffset + count * 4 > data.lengthInBytes) {
          throw const GlbLoadException('bad-accessor', detail: 'index overflow');
        }
        if (count > 0xFFFF) {
          throw GlbLoadException('budget-triangles', detail: 'index count $count');
        }
        final Uint16List out = Uint16List(count);
        for (int i = 0; i < count; i++) {
          out[i] = data.getUint32(accOffset + i * 4, Endian.little);
        }
        return out;
      }
      throw GlbLoadException('bad-accessor', detail: 'index componentType $type');
    }

    // --- materials ---
    final List<GltfMaterial> materials = <GltfMaterial>[];
    final List<Object?> materialsJson =
        (json['materials'] as List<Object?>?) ?? const <Object?>[];
    for (int i = 0; i < materialsJson.length; i++) {
      final Map<String, Object?> m = materialsJson[i]! as Map<String, Object?>;
      final Map<String, Object?> pbr =
          (m['pbrMetallicRoughness'] as Map<String, Object?>?) ??
              const <String, Object?>{};
      final List<Object?> baseColor =
          (pbr['baseColorFactor'] as List<Object?>?) ??
              const <Object?>[1, 1, 1, 1];
      int textureIndex;
      final Map<String, Object?>? baseColorTex =
          pbr['baseColorTexture'] as Map<String, Object?>?;
      textureIndex = (baseColorTex?['index'] as int?) ?? -1;
      materials.add(GltfMaterial(
        name: (m['name'] as String?) ?? 'material-$i',
        baseColor: <int>[
          _clamp255((baseColor[0] as num).toDouble()),
          _clamp255((baseColor[1] as num).toDouble()),
          _clamp255((baseColor[2] as num).toDouble()),
          _clamp255((baseColor[3] as num).toDouble()),
        ],
        metallic: ((pbr['metallicFactor'] as num?) ?? 0).toDouble(),
        roughness: ((pbr['roughnessFactor'] as num?) ?? 1).toDouble(),
        textureIndex: textureIndex >= 0 ? textureIndex : null,
        doubleSided: (m['doubleSided'] as bool?) ?? false,
      ));
    }
    if (materials.isEmpty) {
      materials.add(const GltfMaterial(
        name: 'default',
        baseColor: <int>[176, 184, 196, 255],
        metallic: 0.2,
        roughness: 0.7,
      ));
    }

    // --- meshes ---
    final List<List<GltfPrimitive>> meshes = <List<GltfPrimitive>>[];
    int triangles = 0;
    final List<Object?> meshDefs =
        (json['meshes'] as List<Object?>?) ?? const <Object?>[];
    for (int mi = 0; mi < meshDefs.length; mi++) {
      final Map<String, Object?> mesh = meshDefs[mi]! as Map<String, Object?>;
      final List<Object?> prims =
          (mesh['primitives'] as List<Object?>?) ?? const <Object?>[];
      final List<GltfPrimitive> out = <GltfPrimitive>[];
      for (final Object? p in prims) {
        final Map<String, Object?> prim = p! as Map<String, Object?>;
        final int mode = (prim['mode'] as int?) ?? 4;
        if (mode != 4) {
          throw const GlbLoadException('unsupported',
              detail: 'only TRIANGLES primitives are supported');
        }
        final Map<String, Object?> attrs =
            prim['attributes']! as Map<String, Object?>;
        final int posIndex = attrs['POSITION'] as int;
        final Float32List positions = readFloats(posIndex, 3);
        Float32List normals;
        if (attrs.containsKey('NORMAL')) {
          normals = readFloats(attrs['NORMAL'] as int, 3);
        } else {
          normals = Float32List(positions.length);
          for (int i = 0; i + 2 < normals.length; i += 3) {
            normals[i + 1] = 1;
          }
        }
        Float32List? uvs;
        if (attrs.containsKey('TEXCOORD_0')) {
          uvs = readFloats(attrs['TEXCOORD_0'] as int, 2);
        }
        final Uint16List indices;
        if (prim.containsKey('indices')) {
          indices = readIndices(prim['indices'] as int);
        } else {
          if (positions.length ~/ 3 > 0xFFFF) {
            throw GlbLoadException('budget-triangles',
                detail: 'non-indexed vertex count ${positions.length ~/ 3}');
          }
          indices = Uint16List(positions.length ~/ 3);
          for (int i = 0; i < indices.length; i++) {
            indices[i] = i;
          }
        }
        if (indices.length % 3 != 0) {
          throw const GlbLoadException('bad-accessor', detail: 'index count % 3 != 0');
        }
        final int vertexCount = positions.length ~/ 3;
        for (final int idx in indices) {
          if (idx >= vertexCount) {
            throw const GlbLoadException('bad-accessor', detail: 'index out of range');
          }
        }
        triangles += indices.length ~/ 3;
        final int mat = (prim['material'] as int?) ?? 0;
        out.add(GltfPrimitive(
          positions: positions,
          normals: normals,
          uvs: uvs,
          indices: indices,
          materialIndex: mat < materials.length ? mat : 0,
        ));
      }
      meshes.add(out);
    }
    if (triangles > budgets.maxTriangles) {
      throw GlbLoadException('budget-triangles', detail: '$triangles');
    }

    // --- nodes ---
    final List<GltfNode> nodes = <GltfNode>[];
    for (int i = 0; i < nodesJson.length; i++) {
      final Map<String, Object?> n = nodesJson[i]! as Map<String, Object?>;
      Vec3 t = Vec3.zero;
      Quat r = Quat.identity;
      Vec3 s = Vec3.one;
      if (n.containsKey('translation')) {
        final List<Object?> v = n['translation']! as List<Object?>;
        t = Vec3((v[0] as num).toDouble(), (v[1] as num).toDouble(),
            (v[2] as num).toDouble());
      }
      if (n.containsKey('rotation')) {
        final List<Object?> v = n['rotation']! as List<Object?>;
        r = Quat((v[0] as num).toDouble(), (v[1] as num).toDouble(),
            (v[2] as num).toDouble(), (v[3] as num).toDouble());
      }
      if (n.containsKey('scale')) {
        final List<Object?> v = n['scale']! as List<Object?>;
        s = Vec3((v[0] as num).toDouble(), (v[1] as num).toDouble(),
            (v[2] as num).toDouble());
      }
      if (n.containsKey('matrix')) {
        // Matrix form: convert to TRS by decomposing translation only and
        // refusing shear (our generator never writes matrix nodes).
        final List<Object?> v = n['matrix']! as List<Object?>;
        t = Vec3((v[12] as num).toDouble(), (v[13] as num).toDouble(),
            (v[14] as num).toDouble());
        final double m0 = (v[0] as num).toDouble();
        final double m5 = (v[5] as num).toDouble();
        final double m10 = (v[10] as num).toDouble();
        if ((v[1] as num).abs() > 1e-6 ||
            (v[2] as num).abs() > 1e-6 ||
            (v[4] as num).abs() > 1e-6 ||
            (v[6] as num).abs() > 1e-6 ||
            (v[8] as num).abs() > 1e-6 ||
            (v[9] as num).abs() > 1e-6) {
          throw const GlbLoadException('unsupported',
              detail: 'matrix node with rotation/shear not supported');
        }
        s = Vec3(m0.abs(), m5.abs(), m10.abs());
      }
      final List<int> children =
          ((n['children'] as List<Object?>?) ?? const <Object?>[])
              .cast<int>();
      final Map<String, Object?> extras =
          (n['extras'] as Map<String, Object?>?) ?? const <String, Object?>{};
      nodes.add(GltfNode(
        name: (n['name'] as String?) ?? 'node-$i',
        index: i,
        meshIndex: n['mesh'] as int?,
        children: children,
        translation: t,
        rotation: r,
        scale: s,
        extras: extras,
      ));
    }
    for (final GltfNode n in nodes) {
      for (final int child in n.children) {
        if (child < 0 || child >= nodes.length) {
          throw const GlbLoadException('bad-accessor', detail: 'child index range');
        }
        nodes[child].parentIndex = n.index;
      }
    }

    // --- animations ---
    final List<GltfAnimation> animations = <GltfAnimation>[];
    final List<Object?> animJson =
        (json['animations'] as List<Object?>?) ?? const <Object?>[];
    for (final Object? a in animJson) {
      final Map<String, Object?> anim = a! as Map<String, Object?>;
      final List<Object?> channelsJson =
          (anim['channels'] as List<Object?>?) ?? const <Object?>[];
      final List<Object?> samplersJson =
          (anim['samplers'] as List<Object?>?) ?? const <Object?>[];
      final List<GltfAnimationChannel> channels = <GltfAnimationChannel>[];
      for (final Object? c in channelsJson) {
        final Map<String, Object?> ch = c! as Map<String, Object?>;
        final int samplerIndex = ch['sampler'] as int;
        final Map<String, Object?> target =
            ch['target']! as Map<String, Object?>;
        final int nodeIndex = target['node'] as int;
        final String path = target['path'] as String;
        if (path != 'translation' && path != 'rotation' && path != 'scale') {
          continue; // weights animation is out of scope — skip honestly
        }
        final Map<String, Object?> sampler =
            samplersJson[samplerIndex]! as Map<String, Object?>;
        final String interp =
            (sampler['interpolation'] as String?) ?? 'LINEAR';
        if (interp != 'LINEAR' && interp != 'STEP') {
          throw GlbLoadException('unsupported', detail: 'interpolation $interp');
        }
        final Float32List times = readFloats(sampler['input'] as int, 1);
        final int comps = path == 'rotation' ? 4 : 3;
        final Float32List values =
            readFloats(sampler['output'] as int, comps);
        if (times.isEmpty || values.length ~/ comps != times.length) {
          throw const GlbLoadException('bad-accessor', detail: 'animation lengths');
        }
        if (nodeIndex < 0 || nodeIndex >= nodes.length) {
          throw const GlbLoadException('bad-accessor', detail: 'animation node');
        }
        channels.add(GltfAnimationChannel(
          targetNode: nodeIndex,
          path: path,
          times: times,
          values: values,
          interpolation: interp,
        ));
      }
      if (channels.isNotEmpty) {
        animations.add(GltfAnimation(
          name: (anim['name'] as String?) ?? 'animation-${animations.length}',
          channels: channels,
        ));
      }
    }

    // --- textures (bounded decode, optional decoder) ---
    // The decoder contract: given encoded bytes and the max edge, return
    // RGBA pixels already downscaled within the bound, or null to skip
    // (bad/unsupported image — the material keeps its flat colour, the
    // model still loads).
    final List<GltfTexture> textures = <GltfTexture>[];
    if (tryDecodeTexture != null) {
      final List<Object?> imagesJson =
          (json['images'] as List<Object?>?) ?? const <Object?>[];
      for (int i = 0; i < imagesJson.length; i++) {
        final Map<String, Object?> img = imagesJson[i]! as Map<String, Object?>;
        Uint8List? encoded;
        if (img.containsKey('bufferView')) {
          final int bv = img['bufferView'] as int;
          if (bv < 0 || bv >= bufferViews.length) {
            throw const GlbLoadException('bad-accessor', detail: 'image bufferView');
          }
          final Map<String, Object?> def =
              bufferViews[bv]! as Map<String, Object?>;
          final int start = (def['byteOffset'] as int?) ?? 0;
          final int len = def['byteLength'] as int;
          if (start < 0 || len < 0 || start + len > bin.length) {
            throw const GlbLoadException('bad-accessor', detail: 'image out of range');
          }
          encoded = Uint8List.sublistView(bin, start, start + len);
        }
        if (encoded == null) {
          continue; // external URI image — never shipped offline; skip
        }
        final TextureBitmap? decoded =
            tryDecodeTexture(encoded, budgets.maxTextureEdge, i);
        if (decoded == null) {
          continue; // decoder declined — material keeps its flat colour
        }
        if (decoded.width > budgets.maxTextureEdge ||
            decoded.height > budgets.maxTextureEdge ||
            decoded.rgba.length != decoded.width * decoded.height * 4) {
          throw GlbLoadException('budget-texture',
              detail: '${decoded.width}x${decoded.height}');
        }
        textures.add(GltfTexture(
          name: (img['name'] as String?) ?? 'image-$i',
          rgba: decoded.rgba,
          width: decoded.width,
          height: decoded.height,
        ));
      }
    }

    final Map<String, Object?> asset =
        (json['asset'] as Map<String, Object?>?) ?? const <String, Object?>{};

    return LoadedGltf(
      nodes: nodes,
      meshes: meshes,
      materials: materials,
      textures: textures,
      animations: animations,
      triangleCount: triangles,
      assetBytes: assetBytes,
      generation: (asset['generator'] as String?) ?? 'unknown',
    );
  }

  static int _clamp255(double v) {
    final int i = (v * 255).round();
    if (i < 0) {
      return 0;
    }
    if (i > 255) {
      return 255;
    }
    return i;
  }
}
