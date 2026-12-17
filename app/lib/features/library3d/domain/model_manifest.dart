/// Typed view over `assets/models/model_manifest.json`.
///
/// The JSON is GENERATED from the real GLB files by
/// `docs/phase-08/model_generation/generate_models.py`: triangle counts
/// and byte sizes in the file are measured from the actual assets, never
/// hand-written. This code only reads it — a test cross-checks every
/// entry against the shipped bytes.
library;

class ModelDimension {
  const ModelDimension({
    required this.label,
    required this.value,
    required this.unit,
    required this.certainty,
    this.note,
  });

  final String label;
  final double value;
  /// `mm` (all bundled dimensions are millimetres).
  final String unit;

  /// `catalogue-verified` — envelope dimension confirmed against the
  /// Phase 02 component catalogue (e.g. 6204: 20×47×14 mm);
  /// `generic-educational` — representative dimension chosen for the
  /// procedural model, not a catalogue part.
  final String certainty;
  final String? note;
}

class ModelComponentInfo {
  const ModelComponentInfo({
    required this.id,
    required this.label,
    this.parentId,
    this.explodeDirection,
    this.explodeDistanceM,
  });

  final String id;
  final String label;
  final String? parentId;
  final List<double>? explodeDirection;
  final double? explodeDistanceM;
}

class ModelAnimationInfo {
  const ModelAnimationInfo({
    required this.name,
    required this.durationSeconds,
    required this.description,
  });

  final String name;
  final double durationSeconds;

  /// What the motion represents (e.g. "inner race and cage spin about
  /// the bearing axis"). Educational playback only.
  final String description;
}

class ModelEntry {
  const ModelEntry({
    required this.id,
    required this.family,
    required this.name,
    required this.path,
    required this.dimensions,
    required this.scaleConvention,
    required this.source,
    required this.licence,
    required this.attribution,
    required this.geometryRevision,
    required this.components,
    required this.animations,
    required this.explodeSupported,
    required this.sectionCapability,
    required this.triangleCount,
    required this.byteSize,
    required this.reviewStatus,
    required this.tags,
    this.description,
  });

  final String id;

  /// One of the eleven families (slug) or `motors` / `assemblies`.
  final String family;
  final String name;
  final String path;
  final List<ModelDimension> dimensions;
  final String scaleConvention;
  final String source;
  final String licence;
  final String attribution;
  final String geometryRevision;
  final List<ModelComponentInfo> components;
  final List<ModelAnimationInfo> animations;
  final bool explodeSupported;

  /// `clip-plane` for every bundled model: a genuine geometric clip
  /// through real triangles — never a painted cutaway.
  final String sectionCapability;
  final int triangleCount;
  final int byteSize;
  final String reviewStatus;
  final List<String> tags;
  final String? description;

  bool get isManufacturerValidated => source == 'manufacturer-validated';
}

class ModelManifest {
  const ModelManifest({required this.schemaVersion, required this.models});

  final int schemaVersion;
  final List<ModelEntry> models;

  static ModelManifest fromJson(Map<String, Object?> json) {
    final int schemaVersion = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    final List<Object?> raw = (json['models'] as List<Object?>?) ??
        const <Object?>[];
    final List<ModelEntry> models = <ModelEntry>[];
    for (final Object? m in raw) {
      final Map<String, Object?> e = m! as Map<String, Object?>;
      models.add(ModelEntry(
        id: e['id']! as String,
        family: e['family']! as String,
        name: e['name']! as String,
        path: e['path']! as String,
        dimensions: ((e['dimensions'] as List<Object?>?) ?? const <Object?>[])
            .map((Object? d) {
          final Map<String, Object?> dm = d! as Map<String, Object?>;
          return ModelDimension(
            label: dm['label']! as String,
            value: (dm['value']! as num).toDouble(),
            unit: dm['unit']! as String,
            certainty: dm['certainty']! as String,
            note: dm['note'] as String?,
          );
        }).toList(growable: false),
        scaleConvention: e['scaleConvention']! as String,
        source: e['source']! as String,
        licence: e['licence']! as String,
        attribution: e['attribution']! as String,
        geometryRevision: e['geometryRevision']! as String,
        components:
            ((e['components'] as List<Object?>?) ?? const <Object?>[])
                .map((Object? c) {
          final Map<String, Object?> cm = c! as Map<String, Object?>;
          final List<Object?>? dir = cm['explodeDirection'] as List<Object?>?;
          return ModelComponentInfo(
            id: cm['id']! as String,
            label: (cm['label'] as String?) ?? cm['id']! as String,
            parentId: cm['parentId'] as String?,
            explodeDirection: dir == null
                ? null
                : dir.map((Object? v) => (v! as num).toDouble()).toList(),
            explodeDistanceM: (cm['explodeDistanceM'] as num?)?.toDouble(),
          );
        }).toList(growable: false),
        animations:
            ((e['animations'] as List<Object?>?) ?? const <Object?>[])
                .map((Object? a) {
          final Map<String, Object?> am = a! as Map<String, Object?>;
          return ModelAnimationInfo(
            name: am['name']! as String,
            durationSeconds: (am['durationSeconds']! as num).toDouble(),
            description: am['description']! as String,
          );
        }).toList(growable: false),
        explodeSupported: (e['explodeSupported'] as bool?) ?? false,
        sectionCapability: e['sectionCapability']! as String,
        triangleCount: (e['triangleCount']! as num).toInt(),
        byteSize: (e['byteSize']! as num).toInt(),
        reviewStatus: e['reviewStatus']! as String,
        tags: ((e['tags'] as List<Object?>?) ?? const <Object?>[])
            .cast<String>(),
        description: e['description'] as String?,
      ));
    }
    return ModelManifest(schemaVersion: schemaVersion, models: models);
  }

  List<ModelEntry> byFamily(String family) => models
      .where((ModelEntry m) => m.family == family)
      .toList(growable: false);

  ModelEntry? byId(String id) {
    for (final ModelEntry m in models) {
      if (m.id == id) {
        return m;
      }
    }
    return null;
  }

  Set<String> get families =>
      models.map((ModelEntry m) => m.family).toSet();
}
