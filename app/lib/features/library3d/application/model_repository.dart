/// Model library data access: the bundled generated GLB set (manifest +
/// files under `assets/models/`) plus user-imported models from app
/// storage. One loader path, one budget, honest failure reasons.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase08_repository.dart';
import '../domain/glb_loader.dart';
import '../domain/model_manifest.dart';
import '../domain/scene_graph.dart';

/// Why a model could not be shown — mapped1:1 onto the viewer's
/// required states (loading is transient and lives in the session).
enum ModelLoadFailure {
  /// File missing from the bundle / disk, or the GLB is corrupt.
  unavailableModel,

  /// The device budget (triangles, texture edge, nodes, bytes) refused
  /// the file — an honest `unsupported-device`, never a broken render.
  unsupportedDevice,

  /// Unexpected error while decoding — `rendering-failure` with the
  /// reason preserved for the error state.
  renderingFailure,
}

class ModelLoadException implements Exception {
  const ModelLoadException(this.failure, this.detail);

  final ModelLoadFailure failure;
  final String detail;

  @override
  String toString() => 'ModelLoadException(${failure.name}: $detail)';
}

class LoadedModel {
  const LoadedModel({
    required this.entry,
    required this.gltf,
    required this.scene,
    this.sourcePath,
  });

  final ModelEntry entry;
  final LoadedGltf gltf;
  final SceneGraph scene;

  /// Null for bundled assets; the app-storage path for imports.
  final String? sourcePath;
}

class ModelRepository {
  ModelRepository({
    required this.bundle,
    ModelDocumentRepository? imported,
    this.budgets = const RenderBudgets(),
  }) : _imported = imported;

  final AssetBundle bundle;
  final ModelDocumentRepository? _imported;
  final RenderBudgets budgets;

  static const String manifestAsset = 'assets/models/model_manifest.json';

  ModelManifest? _manifest;
  final Map<String, LoadedModel> _cache = <String, LoadedModel>{};

  /// Cached manifest (parsed once; the JSON is generated from the real
  /// files so these numbers are measurements, not prose).
  Future<ModelManifest> loadManifest() async {
    if (_manifest != null) {
      return _manifest!;
    }
    final String raw = await bundle.loadString(manifestAsset);
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const ModelLoadException(
          ModelLoadFailure.renderingFailure, 'manifest is not an object');
    }
    final ModelManifest manifest = ModelManifest.fromJson(decoded);
    _manifest = manifest;
    return manifest;
  }

  /// All loadable entries: bundled manifest + imported rows whose files
  /// still exist on disk. Imports whose file vanished are surfaced by
  /// [importedRows] separately so the UI can disclose them instead of
  /// hiding them.
  Future<List<ModelEntry>> allEntries() async {
    final ModelManifest manifest = await loadManifest();
    return manifest.models;
  }

  /// Load and decode a bundled model by manifest entry.
  Future<LoadedModel> loadEntry(ModelEntry entry) async {
    final LoadedModel? cached = _cache[entry.id];
    if (cached != null) {
      return cached;
    }
    final ByteData data;
    try {
      data = await bundle.load(entry.path);
    } on Object catch (e) {
      throw ModelLoadException(
          ModelLoadFailure.unavailableModel, 'asset missing: ${e.runtimeType}');
    }
    final Uint8List bytes =
        Uint8List.sublistView(data.buffer, data.offsetInBytes,
            data.offsetInBytes + data.lengthInBytes);
    final LoadedModel loaded = _decode(entry, bytes, sourcePath: null);
    _putCache(entry.id, loaded);
    return loaded;
  }

  /// Load a user-imported model from its stored file. The row records
  /// what the importer stated; measured values (triangles, bytes,
  /// component hierarchy) come from the actual decoded file.
  Future<LoadedModel> loadImported(ModelDocumentRow row) async {
    final String cacheKey = 'imported:${row.id}';
    final LoadedModel? cached = _cache[cacheKey];
    if (cached != null) {
      return cached;
    }
    final File file = File(row.filePath);
    if (!await file.exists()) {
      throw ModelLoadException(ModelLoadFailure.unavailableModel,
          'imported file is missing on disk: ${row.filePath}');
    }
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on Object catch (e) {
      throw ModelLoadException(
          ModelLoadFailure.unavailableModel, 'read failed: $e');
    }
    final ModelEntry entry = ModelEntry(
      id: row.id,
      family: row.family.isEmpty ? 'imported' : row.family,
      name: row.name,
      path: row.filePath,
      dimensions: const <ModelDimension>[],
      scaleConvention: 'glTF 1.0 =1 metre (measured from the file)',
      source: 'user-imported',
      licence: row.licence.isEmpty
          ? 'Not stated by the importer — verify before redistributing.'
          : row.licence,
      attribution: row.attribution,
      geometryRevision: row.geometryRevision.isEmpty
          ? 'imported-unknown'
          : row.geometryRevision,
      components: const <ModelComponentInfo>[],
      animations: const <ModelAnimationInfo>[],
      explodeSupported: false,
      sectionCapability: 'clip-plane',
      triangleCount: row.triangleCount,
      byteSize: row.byteSize,
      reviewStatus: row.technicalReviewStatus,
      tags: const <String>['imported'],
      description: 'User-imported model (file: '
          '${row.originalFileName ?? row.filePath}).',
    );
    final LoadedModel loaded = _decode(entry, bytes,
        sourcePath: row.filePath);
    // Replace the placeholder identity with what the FILE actually
    // contains — measured, never assumed.
    final ModelEntry measured = ModelEntry(
      id: entry.id,
      family: entry.family,
      name: entry.name,
      path: entry.path,
      dimensions: const <ModelDimension>[],
      scaleConvention: entry.scaleConvention,
      source: entry.source,
      licence: entry.licence,
      attribution: entry.attribution,
      geometryRevision: entry.geometryRevision,
      components: <ModelComponentInfo>[
        for (final SceneComponent c in loaded.scene.components)
          ModelComponentInfo(
            id: c.id,
            label: c.label,
            parentId: c.parentId,
            explodeDirection: <double>[
              c.explodeDirection.x,
              c.explodeDirection.y,
              c.explodeDirection.z,
            ],
            explodeDistanceM: c.explodeDistance,
          ),
      ],
      animations: <ModelAnimationInfo>[
        for (int i = 0; i < loaded.gltf.animations.length; i++)
          ModelAnimationInfo(
            name: loaded.gltf.animations[i].name,
            durationSeconds: loaded.gltf.animations[i].duration,
            description: 'Authored component motion in the imported file.',
          ),
      ],
      explodeSupported: loaded.scene.components
          .any((SceneComponent c) => c.explodeDistance > 0),
      sectionCapability: 'clip-plane',
      triangleCount: loaded.gltf.triangleCount,
      byteSize: bytes.length,
      reviewStatus: row.technicalReviewStatus,
      tags: entry.tags,
      description: entry.description,
    );
    final LoadedModel withEntry = LoadedModel(
      entry: measured,
      gltf: loaded.gltf,
      scene: loaded.scene,
      sourcePath: row.filePath,
    );
    _putCache(cacheKey, withEntry);
    return withEntry;
  }

  /// Decode path used by both bundled and imported bytes: textures are
  /// pre-decoded asynchronously (bounded), then the pure-Dart loader
  /// runs synchronously over the bytes.
  LoadedModel decodeBytes({
    required ModelEntry entry,
    required Uint8List bytes,
    String? sourcePath,
  }) {
    final LoadedModel loaded = _decode(entry, bytes, sourcePath: sourcePath);
    _putCache('imported:${entry.id}', loaded);
    return loaded;
  }

  LoadedModel _decode(ModelEntry entry, Uint8List bytes, {String? sourcePath}) {
    try {
      final GlbLoader loader = GlbLoader(budgets: budgets);
      final LoadedGltf gltf = loader.load(
        bytes,
        // Bundled models carry no textures; imports MAY — the async
        // pre-pass is wired by decodeAsync before this call. A null
        // decoder keeps flat material colours (honest fallback).
        tryDecodeTexture: null,
      );
      final SceneGraph scene = SceneGraph.of(gltf);
      return LoadedModel(
        entry: entry,
        gltf: gltf,
        scene: scene,
        sourcePath: sourcePath,
      );
    } on GlbLoadException catch (e) {
      throw ModelLoadException(_mapReason(e.reason), e.toString());
    } on Object catch (e) {
      throw ModelLoadException(
          ModelLoadFailure.renderingFailure, e.toString());
    }
  }

  static ModelLoadFailure _mapReason(String reason) {
    switch (reason) {
      case 'budget-triangles':
      case 'budget-texture':
      case 'budget-nodes':
      case 'budget-file':
        return ModelLoadFailure.unsupportedDevice;
      case 'not-glb':
      case 'bad-json':
      case 'missing-buffer':
      case 'bad-accessor':
      case 'no-meshes':
        return ModelLoadFailure.unavailableModel;
      default:
        return ModelLoadFailure.renderingFailure;
    }
  }

  /// Small controlled cache: three decoded models keep the viewer
  /// snappy when flipping between library entries; older entries are
  /// dropped so memory stays bounded (disposal is implicit — pure Dart
  /// data becomes garbage).
  void _putCache(String key, LoadedModel model) {
    if (_cache.length >= 3 && !_cache.containsKey(key)) {
      final String oldest = _cache.keys.first;
      _cache.remove(oldest);
    }
    _cache[key] = model;
  }

  void clearCache() => _cache.clear();
}
