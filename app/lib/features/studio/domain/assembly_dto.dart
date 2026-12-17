/// Versioned mechanical assembly DTO (format 1) — the single persisted
/// representation of an m71 workspace.
///
/// Separation of concerns, enforced here:
///  * THIS file holds geometry, topology, constraints, drive
///    configuration and unit provenance — everything a save/reopen must
///    restore byte for byte.
///  * Transient simulation state (clock time, playing, playback speed,
///    selection, viewport) never appears in the DTO.
///
/// Parsing is strict: malformed JSON, unsupported versions, duplicate
/// ids, dangling connections and impossible component dimensions are
/// rejected with [AssemblyFormatException] rather than repaired
/// silently. Nothing here rewrites a stored dimension to make a
/// constraint look valid.
library;

import 'dart:math' as math;

import 'studio_types.dart';

/// Kind-specific dimensions in canonical units (metres, radians, RPM).
/// Only the fields relevant to the component's kind are set; validation
/// is per-kind via [MechanicalAssembly.componentDimsError].
class StudioDims {
  const StudioDims({
    this.teeth,
    this.moduleM,
    this.boreM,
    this.outerM,
    this.widthM,
    this.lengthM,
    this.diameterM,
    this.pitchDiameterM,
    this.bodyDiameterM,
    this.crankM,
    this.couplerM,
    this.rockerM,
    this.groundM,
    this.arrangement,
    this.branch,
    this.crankAngle0,
    this.rpm,
    this.direction,
  });

  /// Gear: tooth count (positive integer).
  final int? teeth;

  /// Gear: module in metres (pitch convention shared by the pair).
  final double? moduleM;

  /// Bearing / pulley / shaft: bore or shaft diameter in metres.
  final double? boreM;

  /// Bearing: outside diameter in metres.
  final double? outerM;

  /// Bearing: width in metres (axial extent — label only in top view).
  final double? widthM;

  /// Shaft: length in metres (axial extent — label only in top view).
  final double? lengthM;

  /// Shaft: diameter in metres.
  final double? diameterM;

  /// Pulley: pitch/effective diameter in metres.
  final double? pitchDiameterM;

  /// Motor: body diameter in metres (canvas scale only).
  final double? bodyDiameterM;

  /// Four-bar link lengths, metres: crank (a), coupler (b), rocker (c),
  /// ground pivot distance (d).
  final double? crankM;
  final double? couplerM;
  final double? rockerM;
  final double? groundM;

  /// Belt: 'open' | 'crossed'.
  final String? arrangement;

  /// Four-bar: assembly branch, +1 or -1 (preserved while valid).
  final int? branch;

  /// Four-bar: initial crank angle, radians in the linkage local frame.
  final double? crankAngle0;

  /// Motor: input speed in RPM (the mechanical input — not playback).
  final double? rpm;

  /// Motor: 'clockwise' | 'counterclockwise'.
  final String? direction;

  Map<String, Object?> toJson() => <String, Object?>{
        if (teeth != null) 'teeth': teeth,
        if (moduleM != null) 'moduleM': moduleM,
        if (boreM != null) 'boreM': boreM,
        if (outerM != null) 'outerM': outerM,
        if (widthM != null) 'widthM': widthM,
        if (lengthM != null) 'lengthM': lengthM,
        if (diameterM != null) 'diameterM': diameterM,
        if (pitchDiameterM != null) 'pitchDiameterM': pitchDiameterM,
        if (bodyDiameterM != null) 'bodyDiameterM': bodyDiameterM,
        if (crankM != null) 'crankM': crankM,
        if (couplerM != null) 'couplerM': couplerM,
        if (rockerM != null) 'rockerM': rockerM,
        if (groundM != null) 'groundM': groundM,
        if (arrangement != null) 'arrangement': arrangement,
        if (branch != null) 'branch': branch,
        if (crankAngle0 != null) 'crankAngle0': crankAngle0,
        if (rpm != null) 'rpm': rpm,
        if (direction != null) 'direction': direction,
      };

  /// Same dims with the belt arrangement replaced (open/crossed).
  StudioDims copyWithArrangement(String value) => StudioDims(
        teeth: teeth,
        moduleM: moduleM,
        boreM: boreM,
        outerM: outerM,
        widthM: widthM,
        lengthM: lengthM,
        diameterM: diameterM,
        pitchDiameterM: pitchDiameterM,
        bodyDiameterM: bodyDiameterM,
        crankM: crankM,
        couplerM: couplerM,
        rockerM: rockerM,
        groundM: groundM,
        arrangement: value,
        branch: branch,
        crankAngle0: crankAngle0,
        rpm: rpm,
        direction: direction,
      );

  factory StudioDims.fromJson(Map<String, Object?> raw) => StudioDims(
        teeth: _asInt(raw['teeth']),
        moduleM: _asDouble(raw['moduleM']),
        boreM: _asDouble(raw['boreM']),
        outerM: _asDouble(raw['outerM']),
        widthM: _asDouble(raw['widthM']),
        lengthM: _asDouble(raw['lengthM']),
        diameterM: _asDouble(raw['diameterM']),
        pitchDiameterM: _asDouble(raw['pitchDiameterM']),
        bodyDiameterM: _asDouble(raw['bodyDiameterM']),
        crankM: _asDouble(raw['crankM']),
        couplerM: _asDouble(raw['couplerM']),
        rockerM: _asDouble(raw['rockerM']),
        groundM: _asDouble(raw['groundM']),
        arrangement: raw['arrangement'] as String?,
        branch: _asInt(raw['branch']),
        crankAngle0: _asDouble(raw['crankAngle0']),
        rpm: _asDouble(raw['rpm']),
        direction: raw['direction'] as String?,
      );

  static int? _asInt(Object? v) => v is int ? v : null;
  static double? _asDouble(Object? v) =>
      v is num ? v.toDouble() : null;
}

/// One component: stable id, kind, world position (metres, top view —
/// rotation axes point at the viewer), orientation, dimensions and
/// optional provenance references.
class StudioComponent {
  const StudioComponent({
    required this.id,
    required this.kind,
    required this.name,
    required this.xM,
    required this.yM,
    required this.rotationRad,
    required this.dims,
    this.materialRef,
    this.catalogRef,
    this.provenance = 'generic-educational',
  });

  final String id;
  final StudioComponentKind kind;
  final String name;

  /// World position of the component's axis/pivot, metres.
  final double xM;
  final double yM;

  /// Orientation, radians. For rotational components this is the
  /// persisted initial display angle; for a linkage it is the ground
  /// direction from pivot A to pivot B.
  final double rotationRad;

  final StudioDims dims;

  /// Optional material reference — a snapshot designation the user
  /// attached, never a derived property.
  final String? materialRef;

  /// Optional verified catalogue designation (Phase 02 record) — only
  /// set when the user linked a real record.
  final String? catalogRef;

  /// 'generic-educational' (default, schematic component) or
  /// 'catalogue-verified' (dimensions taken from a linked verified
  /// record). The palette and properties sheet show this distinction.
  final String provenance;

  StudioComponent copyWith({
    String? name,
    double? xM,
    double? yM,
    double? rotationRad,
    StudioDims? dims,
    String? materialRef,
    String? catalogRef,
    String? provenance,
    bool clearMaterial = false,
    bool clearCatalog = false,
  }) =>
      StudioComponent(
        id: id,
        kind: kind,
        name: name ?? this.name,
        xM: xM ?? this.xM,
        yM: yM ?? this.yM,
        rotationRad: rotationRad ?? this.rotationRad,
        dims: dims ?? this.dims,
        materialRef: clearMaterial ? null : (materialRef ?? this.materialRef),
        catalogRef: clearCatalog ? null : (catalogRef ?? this.catalogRef),
        provenance: provenance ?? this.provenance,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.name,
        'name': name,
        'xM': xM,
        'yM': yM,
        'rotationRad': rotationRad,
        'dims': dims.toJson(),
        if (materialRef != null) 'materialRef': materialRef,
        if (catalogRef != null) 'catalogRef': catalogRef,
        'provenance': provenance,
      };

  factory StudioComponent.fromJson(Map<String, Object?> raw) {
    final Object? idRaw = raw['id'];
    if (idRaw is! String || idRaw.isEmpty) {
      throw const AssemblyFormatException('missing-component-id');
    }
    final Object? kindRaw = raw['kind'];
    final StudioComponentKind? kind = kindRaw is String
        ? StudioComponentKind.tryParse(kindRaw)
        : null;
    if (kind == null) {
      throw AssemblyFormatException('unknown-component-kind:$idRaw');
    }
    final Object? xRaw = raw['xM'];
    final Object? yRaw = raw['yM'];
    final Object? rotRaw = raw['rotationRad'];
    if (xRaw is! num || yRaw is! num || rotRaw is! num) {
      throw AssemblyFormatException('missing-component-pose:$idRaw');
    }
    final double x = xRaw.toDouble();
    final double y = yRaw.toDouble();
    final double rot = rotRaw.toDouble();
    if (!x.isFinite || !y.isFinite || !rot.isFinite) {
      throw AssemblyFormatException('non-finite-pose:$idRaw');
    }
    final Object? dimsRaw = raw['dims'];
    if (dimsRaw is! Map<String, Object?>) {
      throw AssemblyFormatException('missing-component-dims:$idRaw');
    }
    final StudioDims dims = StudioDims.fromJson(dimsRaw);
    final String? dimsError = MechanicalAssembly.componentDimsError(kind, dims);
    if (dimsError != null) {
      throw AssemblyFormatException('$dimsError:$idRaw');
    }
    final Object? provenanceRaw = raw['provenance'];
    final String provenance = provenanceRaw == 'catalogue-verified'
        ? 'catalogue-verified'
        : 'generic-educational';
    return StudioComponent(
      id: idRaw,
      kind: kind,
      name: raw['name'] is String && (raw['name'] as String).isNotEmpty
          ? raw['name'] as String
          : kind.label,
      xM: x,
      yM: y,
      rotationRad: rot,
      dims: dims,
      materialRef:
          raw['materialRef'] is String ? raw['materialRef'] as String : null,
      catalogRef:
          raw['catalogRef'] is String ? raw['catalogRef'] as String : null,
      provenance: provenance,
    );
  }
}

/// One physical connection between two ports (or a port and ground).
class StudioConstraint {
  const StudioConstraint({
    required this.id,
    required this.kind,
    required this.fromComponentId,
    required this.fromPortId,
    required this.toComponentId,
    required this.toPortId,
  });

  final String id;
  final StudioConstraintKind kind;
  final String fromComponentId;
  final String fromPortId;

  /// [kStudioGroundId] for world-anchored `fixed` / `grounded`.
  final String toComponentId;
  final String toPortId;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.name,
        'fromComponentId': fromComponentId,
        'fromPortId': fromPortId,
        'toComponentId': toComponentId,
        'toPortId': toPortId,
      };

  factory StudioConstraint.fromJson(Map<String, Object?> raw) {
    final Object? idRaw = raw['id'];
    final Object? kindRaw = raw['kind'];
    final Object? fromC = raw['fromComponentId'];
    final Object? fromP = raw['fromPortId'];
    final Object? toC = raw['toComponentId'];
    final Object? toP = raw['toPortId'];
    if (idRaw is! String ||
        idRaw.isEmpty ||
        kindRaw is! String ||
        fromC is! String ||
        fromP is! String ||
        toC is! String ||
        toP is! String) {
      throw const AssemblyFormatException('malformed-constraint');
    }
    final StudioConstraintKind? kind =
        StudioConstraintKind.tryParse(kindRaw);
    if (kind == null) {
      throw AssemblyFormatException('unknown-constraint-kind:$idRaw');
    }
    return StudioConstraint(
      id: idRaw,
      kind: kind,
      fromComponentId: fromC,
      fromPortId: fromP,
      toComponentId: toC,
      toPortId: toP,
    );
  }
}

/// The versioned assembly document.
class MechanicalAssembly {
  const MechanicalAssembly({
    required this.id,
    required this.name,
    required this.revision,
    required this.projectId,
    required this.components,
    required this.constraints,
    required this.enteredUnits,
    required this.engineVersion,
  });

  final String id;
  final String name;
  final int revision;
  final String? projectId;
  final List<StudioComponent> components;
  final List<StudioConstraint> constraints;

  /// Unit the user originally typed dimensions in. Canonical values in
  /// [components] are always metres regardless of this field.
  final String enteredUnits;

  final String engineVersion;

  MechanicalAssembly copyWith({
    String? id,
    String? name,
    int? revision,
    String? projectId,
    bool clearProject = false,
    List<StudioComponent>? components,
    List<StudioConstraint>? constraints,
  }) =>
      MechanicalAssembly(
        id: id ?? this.id,
        name: name ?? this.name,
        revision: revision ?? this.revision,
        projectId: clearProject ? null : (projectId ?? this.projectId),
        components: components ?? this.components,
        constraints: constraints ?? this.constraints,
        enteredUnits: enteredUnits,
        engineVersion: engineVersion,
      );

  StudioComponent? componentById(String id) {
    for (final StudioComponent c in components) {
      if (c.id == id) return c;
    }
    return null;
  }

  StudioConstraint? constraintById(String id) {
    for (final StudioConstraint c in constraints) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The declared input drive: the first motor's speed and sense. The
  /// motor COMPONENTS own the values (they are editable in properties);
  /// this summary exists so the DTO carries an explicit drive
  /// configuration as required, and [fromJson] re-derives it from the
  /// motors rather than trusting a stale mirror.
  Map<String, Object?> get driveConfiguration {
    for (final StudioComponent c in components) {
      if (c.kind == StudioComponentKind.motor) {
        return <String, Object?>{
          'motorId': c.id,
          'rpm': c.dims.rpm ?? 0.0,
          'direction': c.dims.direction ?? 'counterclockwise',
        };
      }
    }
    return <String, Object?>{'motorId': null, 'rpm': 0.0};
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'formatVersion': kAssemblyFormatVersion,
        'id': id,
        'name': name,
        'revision': revision,
        if (projectId != null) 'projectId': projectId,
        'enteredUnits': enteredUnits,
        'engineVersion': engineVersion,
        'driveConfiguration': driveConfiguration,
        'components':
            components.map((StudioComponent c) => c.toJson()).toList(),
        'constraints':
            constraints.map((StudioConstraint c) => c.toJson()).toList(),
      };

  /// Strict parse. Every rejection reason is a stable code; screens map
  /// codes to sentences that tell the user what to fix.
  factory MechanicalAssembly.fromJson(Map<String, Object?> raw) {
    final Object? format = raw['formatVersion'];
    if (format is! int || format != kAssemblyFormatVersion) {
      throw AssemblyFormatException(
          'unsupported-format-version:${format ?? 'missing'}');
    }
    final Object? engine = raw['engineVersion'];
    if (engine is! String || engine != kAssemblyEngineVersion) {
      throw AssemblyFormatException(
          'unsupported-engine-version:${engine ?? 'missing'}');
    }
    final Object? idRaw = raw['id'];
    if (idRaw is! String || idRaw.isEmpty) {
      throw const AssemblyFormatException('missing-assembly-id');
    }
    final Object? nameRaw = raw['name'];
    final Object? revisionRaw = raw['revision'];
    if (nameRaw is! String || revisionRaw is! int) {
      throw const AssemblyFormatException('missing-assembly-meta');
    }
    final Object? projectRaw = raw['projectId'];
    if (projectRaw != null && projectRaw is! String) {
      throw const AssemblyFormatException('malformed-project-ref');
    }

    final Object? compsRaw = raw['components'];
    if (compsRaw is! List<Object?>) {
      throw const AssemblyFormatException('missing-components');
    }
    if (compsRaw.length > kMaxAssemblyComponents) {
      throw const AssemblyFormatException('too-many-components');
    }
    final List<StudioComponent> components = <StudioComponent>[];
    final Set<String> seenIds = <String>{};
    for (final Object? entry in compsRaw) {
      if (entry is! Map<String, Object?>) {
        throw const AssemblyFormatException('malformed-component');
      }
      final StudioComponent c = StudioComponent.fromJson(entry);
      if (!seenIds.add(c.id)) {
        throw AssemblyFormatException('duplicate-component-id:${c.id}');
      }
      components.add(c);
    }

    final Object? consRaw = raw['constraints'];
    if (consRaw is! List<Object?>) {
      throw const AssemblyFormatException('missing-constraints');
    }
    final List<StudioConstraint> constraints = <StudioConstraint>[];
    final Set<String> seenConstraintIds = <String>{};
    final Set<String> seenPairs = <String>{};
    for (final Object? entry in consRaw) {
      if (entry is! Map<String, Object?>) {
        throw const AssemblyFormatException('malformed-constraint');
      }
      final StudioConstraint c = StudioConstraint.fromJson(entry);
      if (!seenConstraintIds.add(c.id)) {
        throw AssemblyFormatException('duplicate-constraint-id:${c.id}');
      }
      // Dangling connections are rejected here — a constraint may only
      // reference components and ports that exist in THIS document.
      if (c.toComponentId != kStudioGroundId) {
        if (!seenIds.contains(c.toComponentId)) {
          throw AssemblyFormatException(
              'dangling-connection:${c.id}:${c.toComponentId}');
        }
      }
      if (!seenIds.contains(c.fromComponentId)) {
        throw AssemblyFormatException(
            'dangling-connection:${c.id}:${c.fromComponentId}');
      }
      final StudioComponent from = components
          .firstWhere((StudioComponent s) => s.id == c.fromComponentId);
      final StudioComponent? to = c.toComponentId == kStudioGroundId
          ? null
          : components
              .firstWhere((StudioComponent s) => s.id == c.toComponentId);
      if (!portsOf(from).any((StudioPort p) => p.id == c.fromPortId)) {
        throw AssemblyFormatException(
            'dangling-port:${c.id}:${c.fromPortId}');
      }
      if (to != null &&
          !portsOf(to).any((StudioPort p) => p.id == c.toPortId)) {
        throw AssemblyFormatException('dangling-port:${c.id}:${c.toPortId}');
      }
      // Exact duplicates are malformed (same pair, same kind).
      final String pairKey = c.kind.name +
          ':' +
          (c.fromComponentId.compareTo(c.toComponentId) <= 0
              ? '${c.fromComponentId}|${c.toComponentId}'
              : '${c.toComponentId}|${c.fromComponentId}');
      if (!seenPairs.add(pairKey)) {
        throw AssemblyFormatException('duplicate-constraint:${c.id}');
      }
      constraints.add(c);
    }

    final Object? unitsRaw = raw['enteredUnits'];
    return MechanicalAssembly(
      id: idRaw,
      name: nameRaw,
      revision: revisionRaw,
      projectId: projectRaw is String ? projectRaw : null,
      components: components,
      constraints: constraints,
      enteredUnits:
          unitsRaw is String && unitsRaw.isNotEmpty ? unitsRaw : 'mm',
      engineVersion: engine as String,
    );
  }

  // ── Per-kind dimension validation ──────────────────────────────────

  /// Returns a stable rejection code when [dims] cannot belong to a
  /// component of [kind], else null. Used by BOTH the parser and the
  /// properties editor, so an invalid edit is refused before it can be
  /// persisted. Never mutates [dims].
  static String? componentDimsError(
      StudioComponentKind kind, StudioDims dims) {
    switch (kind) {
      case StudioComponentKind.gear:
        final int? z = dims.teeth;
        final double? m = dims.moduleM;
        if (z == null || z < 5 || z > 400) return 'gear-teeth-out-of-range';
        if (m == null || !m.isFinite || m <= 0 || m > 0.02) {
          return 'gear-module-out-of-range';
        }
        final double? bore = dims.boreM;
        if (bore != null &&
            (!bore.isFinite || bore <= 0 || bore >= m * z)) {
          return 'gear-bore-exceeds-pitch';
        }
        return null;
      case StudioComponentKind.shaft:
        final double? d = dims.diameterM;
        final double? l = dims.lengthM;
        if (d == null || !d.isFinite || d <= 0 || d > 0.5) {
          return 'shaft-diameter-out-of-range';
        }
        if (l == null || !l.isFinite || l <= 0 || l > 2) {
          return 'shaft-length-out-of-range';
        }
        return null;
      case StudioComponentKind.bearing:
        final double? bore = dims.boreM;
        final double? outer = dims.outerM;
        final double? width = dims.widthM;
        if (bore == null || !bore.isFinite || bore <= 0 || bore > 0.5) {
          return 'bearing-bore-out-of-range';
        }
        if (outer == null || !outer.isFinite || outer <= bore) {
          return 'bearing-outer-not-greater-than-bore';
        }
        if (width == null || !width.isFinite || width <= 0) {
          return 'bearing-width-out-of-range';
        }
        return null;
      case StudioComponentKind.pulley:
        final double? d = dims.pitchDiameterM;
        if (d == null || !d.isFinite || d <= 0 || d > 2) {
          return 'pulley-diameter-out-of-range';
        }
        final double? bore = dims.boreM;
        if (bore != null &&
            (!bore.isFinite || bore <= 0 || bore >= d)) {
          return 'pulley-bore-exceeds-diameter';
        }
        return null;
      case StudioComponentKind.belt:
        final BeltArrangement? arr = dims.arrangement == null
            ? null
            : BeltArrangement.tryParse(dims.arrangement!);
        if (arr == null) return 'belt-arrangement-required';
        return null;
      case StudioComponentKind.linkage:
        final double? a = dims.crankM;
        final double? b = dims.couplerM;
        final double? c = dims.rockerM;
        final double? d = dims.groundM;
        final List<double?> values = <double?>[a, b, c, d];
        for (final double? v in values) {
          if (v == null || !v.isFinite || v <= 0 || v > 5) {
            return 'linkage-length-out-of-range';
          }
        }
        // A closed chain exists only if the longest side does not
        // exceed the sum of the other three — checked without touching
        // the user's numbers.
        final double longest =
            <double>[a!, b!, c!, d!].reduce(math.max);
        final double sum = a! + b! + c! + d!;
        if (longest * 2 > sum) return 'linkage-cannot-close';
        final int? branch = dims.branch;
        if (branch != null && branch != 1 && branch != -1) {
          return 'linkage-branch-invalid';
        }
        if (dims.crankAngle0 != null && !dims.crankAngle0!.isFinite) {
          return 'linkage-crank-angle-invalid';
        }
        return null;
      case StudioComponentKind.motor:
        final double? rpm = dims.rpm;
        if (rpm == null ||
            !rpm.isFinite ||
            rpm < kMinMotorRpm ||
            rpm > kMaxMotorRpm) {
          return 'motor-rpm-out-of-range';
        }
        if (dims.direction != null &&
            DriveDirection.tryParse(dims.direction!) == null) {
          return 'motor-direction-invalid';
        }
        if (dims.bodyDiameterM != null) {
          final double? body = dims.bodyDiameterM;
          if (body == null || !body.isFinite || body <= 0 || body > 1) {
            return 'motor-body-out-of-range';
          }
        }
        return null;
    }
  }
}

/// A derived physical connection point in world coordinates.
class StudioPort {
  const StudioPort({
    required this.id,
    required this.kind,
    required this.xM,
    required this.yM,
  });

  final String id;
  final StudioPortKind kind;
  final double xM;
  final double yM;
}

/// Deterministic port derivation. Port IDs are stable per kind, so a
/// persisted constraint keeps meaning across dimension edits; only the
/// world positions move.
List<StudioPort> portsOf(StudioComponent c) {
  switch (c.kind) {
    case StudioComponentKind.gear:
      return <StudioPort>[
        StudioPort(
            id: 'axis',
            kind: StudioPortKind.axis,
            xM: c.xM,
            yM: c.yM),
        StudioPort(
            id: 'rim', kind: StudioPortKind.rim, xM: c.xM, yM: c.yM),
      ];
    case StudioComponentKind.shaft:
    case StudioComponentKind.motor:
      return <StudioPort>[
        StudioPort(
            id: 'axis',
            kind: StudioPortKind.axis,
            xM: c.xM,
            yM: c.yM),
      ];
    case StudioComponentKind.bearing:
      return <StudioPort>[
        StudioPort(
            id: 'axis',
            kind: StudioPortKind.axis,
            xM: c.xM,
            yM: c.yM),
      ];
    case StudioComponentKind.pulley:
      return <StudioPort>[
        StudioPort(
            id: 'axis',
            kind: StudioPortKind.axis,
            xM: c.xM,
            yM: c.yM),
        StudioPort(
            id: 'rim', kind: StudioPortKind.rim, xM: c.xM, yM: c.yM),
      ];
    case StudioComponentKind.belt:
      return <StudioPort>[
        StudioPort(
            id: 'endA', kind: StudioPortKind.end, xM: c.xM, yM: c.yM),
        StudioPort(
            id: 'endB', kind: StudioPortKind.end, xM: c.xM, yM: c.yM),
      ];
    case StudioComponentKind.linkage:
      // Pivot B sits along the ground direction at distance d.
      final double d = c.dims.groundM ?? 0;
      return <StudioPort>[
        StudioPort(
            id: 'pivotA',
            kind: StudioPortKind.pivot,
            xM: c.xM,
            yM: c.yM),
        StudioPort(
          id: 'pivotB',
          kind: StudioPortKind.pivot,
          xM: c.xM + d * math.cos(c.rotationRad),
          yM: c.yM + d * math.sin(c.rotationRad),
        ),
        StudioPort(
            id: 'crank',
            kind: StudioPortKind.axis,
            xM: c.xM,
            yM: c.yM),
      ];
  }
}
