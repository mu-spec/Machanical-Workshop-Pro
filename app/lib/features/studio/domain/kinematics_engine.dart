/// Deterministic kinematics engine and simulation clock (Phase 09
/// §11–§12).
///
/// The engine is pure Dart and independent of Flutter: it turns a
/// validated assembly into per-shaft angular speeds, gear/belt ratios
/// and driven linkage inputs, then evaluates MotionFrame(t) as an exact
/// function of simulation TIME — never of render frames. Same t, same
/// frame, always (bounded, replayable).
///
/// Scope guards, honoured here and disclosed on-screen:
///  * blocking validation errors (conflicting drives, contradictory
///    couplings, invalid stored constraints) ⇒ the model is UNSUPPORTED
///    and no motion is calculated at all;
///  * a linkage whose crank leaves its reachable range ⇒ the frame is
///    blocked with the reason — the simulation stops instead of
///    forcing a revolution the mechanism cannot make;
///  * no physics, no collision, no stress, no efficiency — ratios are
///    ideal no-slip kinematics only.
library;

import 'dart:math' as math;

import 'assembly_dto.dart';
import 'belt_kinematics.dart';
import 'constraints.dart';
import 'gear_kinematics.dart';
import 'linkage_kinematics.dart';
import 'studio_types.dart';

/// Built once per assembly revision: topology, groups, speeds.
class KinematicsModel {
  const KinematicsModel._({
    required this.supported,
    required this.issues,
    required this.componentSpeedRad,
    required this.componentSign,
    required this.primaryMotorId,
    required this.inputSpeedRpm,
    required this.inputDirection,
    required this.linkageInputs,
    required this.ratioToInput,
  });

  /// False ⇒ blocking issues; [componentSpeedRad] is empty and no
  /// frame may be produced.
  final bool supported;

  /// All validation issues (errors and warnings).
  final List<ValidationIssue> issues;

  /// ω per rotational component (rad/s, signed: + = CCW). Bearings are
  /// static by model definition (they support, they do not drive).
  final Map<String, double> componentSpeedRad;

  /// +1 / −1 rotation sense relative to the world frame (sign of ω).
  final Map<String, int> componentSign;

  final String? primaryMotorId;
  final double inputSpeedRpm;
  final DriveDirection inputDirection;

  /// linkage component id → component id of the shaft/motor/gear whose
  /// angle drives its crank (null ⇒ linkage not driven).
  final Map<String, String?> linkageInputs;

  /// component id → signed ratio ω(component)/ω(input). For the input
  /// itself: +1.
  final Map<String, double> ratioToInput;

  static const KinematicsModel unsupportedEmpty = KinematicsModel._(
    supported: false,
    issues: <ValidationIssue>[],
    componentSpeedRad: <String, double>{},
    componentSign: <String, int>{},
    primaryMotorId: null,
    inputSpeedRpm: 0,
    inputDirection: DriveDirection.counterclockwise,
    linkageInputs: <String, String?>{},
    ratioToInput: <String, double>{},
  );
}

/// Builds the kinematic model for [assembly]. Never throws — refusals
/// come back as issues with `supported: false`.
class _Edge {
  _Edge(this.a, this.b, this.ratio);
  final String a;
  final String b;
  final double ratio;
}

KinematicsModel buildKinematics(MechanicalAssembly assembly) {
  final List<ValidationIssue> issues = validateAssembly(assembly);
  final bool hasBlocking =
      issues.any((ValidationIssue i) => i.isBlocking);
  if (hasBlocking) {
    return KinematicsModel._(
      supported: false,
      issues: issues,
      componentSpeedRad: const <String, double>{},
      componentSign: const <String, int>{},
      primaryMotorId: null,
      inputSpeedRpm: 0,
      inputDirection: DriveDirection.counterclockwise,
      linkageInputs: const <String, String?>{},
      ratioToInput: const <String, double>{},
    );
  }

  // ── Union-find: rigid rotation groups ───────────────────────────────
  final Map<String, String> parent = <String, String>{};
  String find(String id) {
    parent.putIfAbsent(id, () => id);
    String r = id;
    while (parent[r] != r) {
      r = parent[r]!;
    }
    while (parent[id] != id) {
      final String next = parent[id]!;
      parent[id] = r;
      id = next;
    }
    return r;
  }

  void union(String a, String b) {
    final String ra = find(a);
    final String rb = find(b);
    if (ra != rb) parent[ra] = rb;
  }

  for (final StudioComponent c in assembly.components) {
    find(c.id);
  }
  for (final StudioConstraint c in assembly.constraints) {
    if (c.toComponentId == kStudioGroundId) continue;
    if (c.kind == StudioConstraintKind.coaxial ||
        c.kind == StudioConstraintKind.drive ||
        c.kind == StudioConstraintKind.revolute) {
      final StudioComponent? a = assembly.componentById(c.fromComponentId);
      final StudioComponent? b = assembly.componentById(c.toComponentId);
      if (a?.kind == StudioComponentKind.bearing ||
          b?.kind == StudioComponentKind.bearing) {
        continue; // bearings never join a rotating group here
      }
      union(c.fromComponentId, c.toComponentId);
    }
  }

  // ── Group input speeds from motors ─────────────────────────────────
  final Map<String, double> groupOmega = <String, double>{};
  String? primaryMotorId;
  double inputSpeedRpm = 0;
  DriveDirection inputDirection = DriveDirection.counterclockwise;
  for (final StudioComponent c in assembly.components) {
    if (c.kind != StudioComponentKind.motor) continue;
    final String g = find(c.id);
    final double rpm = c.dims.rpm ?? 0;
    final DriveDirection dir = c.dims.direction == null
        ? DriveDirection.counterclockwise
        : DriveDirection.tryParse(c.dims.direction!) ??
            DriveDirection.counterclockwise;
    final double omega = rpmToRadPerSec(rpm) * dir.sign;
    groupOmega.putIfAbsent(g, () => omega);
    if (primaryMotorId == null) {
      primaryMotorId = c.id;
      inputSpeedRpm = rpm;
      inputDirection = dir;
    }
  }

  // ── Ratio edges between groups (gear meshes and belts) ─────────────
  // Edge: groupA --signedRatio--> groupB meaning ωB = ratio · ωA.

  final List<_Edge> edges = <_Edge>[];
  for (final StudioConstraint c in assembly.constraints) {
    if (c.toComponentId == kStudioGroundId) continue;
    final StudioComponent? from = assembly.componentById(c.fromComponentId);
    final StudioComponent? to = assembly.componentById(c.toComponentId);
    if (from == null || to == null) continue;
    if (c.kind == StudioConstraintKind.gearMesh) {
      final int z1 = from.dims.teeth ?? 0;
      final int z2 = to.dims.teeth ?? 0;
      if (z1 <= 0 || z2 <= 0) continue;
      edges.add(_Edge(find(from.id), find(to.id),
          externalGearRatio(driverTeeth: z1, drivenTeeth: z2)));
    } else if (c.kind == StudioConstraintKind.belt) {
      // from = belt; find its two pulleys via the belt constraints.
      final StudioComponent? p1 =
          _beltPulley(assembly, from.id, 'endA');
      final StudioComponent? p2 =
          _beltPulley(assembly, from.id, 'endB');
      if (p1 == null || p2 == null) continue;
      final double d1 = p1.dims.pitchDiameterM ?? 0;
      final double d2 = p2.dims.pitchDiameterM ?? 0;
      if (d1 <= 0 || d2 <= 0) continue;
      final BeltArrangement arr = from.dims.arrangement == null
          ? BeltArrangement.open
          : BeltArrangement.tryParse(from.dims.arrangement!) ??
              BeltArrangement.open;
      final double magnitude = d1 / d2;
      final double signed =
          arr == BeltArrangement.open ? magnitude : -magnitude;
      edges.add(_Edge(find(p1.id), find(p2.id), signed));
    }
  }

  // ── BFS from motor groups; detect inconsistent loops ────────────────
  final Map<String, List<_Edge>> adjacency = <String, List<_Edge>>{};
  for (final _Edge e in edges) {
    adjacency.putIfAbsent(e.a, () => <_Edge>[]).add(e);
    adjacency.putIfAbsent(e.b, () => <_Edge>[]).add(e);
  }

  // Check topology even with no motor or a stopped motor: zero angular
  // speeds must not conceal an impossible cycle of signed ratios.
  bool inconsistent = false;
  final Map<String, double> factors = <String, double>{};
  for (final String start in adjacency.keys) {
    if (factors.containsKey(start)) continue;
    factors[start] = 1;
    final List<String> pending = <String>[start];
    while (pending.isNotEmpty) {
      final String node = pending.removeLast();
      for (final _Edge edge in adjacency[node] ?? const <_Edge>[]) {
        final String other = edge.a == node ? edge.b : edge.a;
        final double candidate = factors[node]! *
            (edge.a == node ? edge.ratio : 1 / edge.ratio);
        final double? previous = factors[other];
        if (previous == null) {
          factors[other] = candidate;
          pending.add(other);
        } else if ((previous - candidate).abs() >
            1e-8 * math.max(1, candidate.abs())) {
          inconsistent = true;
        }
      }
    }
  }
  final Set<String> visited = <String>{};
  for (final String start in groupOmega.keys.toList()) {
    if (visited.contains(start)) continue;
    final List<(String, double)> queue = <(String, double)>[
      (start, groupOmega[start]!)
    ];
    visited.add(start);
    while (queue.isNotEmpty) {
      final (String g, double omega) = queue.removeLast();
      for (final _Edge e in adjacency[g] ?? const <_Edge>[]) {
        final String other = e.a == g ? e.b : e.a;
        // ωOther = ±ratio · ωG. Traversing a→b uses e.ratio; b→a uses
        // the inverse (the sign inverts too —1/r of a signed ratio).
        final double step = e.a == g ? e.ratio : (1.0 / e.ratio);
        final double expected = omega * step;
        if (visited.contains(other)) {
          final double? known = groupOmega[other];
          if (known != null && (known - expected).abs() > 1e-6) {
            inconsistent = true;
          }
          continue;
        }
        final double? preset = groupOmega[other];
        if (preset != null && (preset - expected).abs() > 1e-6) {
          inconsistent = true;
        }
        visited.add(other);
        groupOmega[other] = expected;
        queue.add((other, expected));
      }
    }
  }

  for (final StudioConstraint c in assembly.constraints) {
    if (c.kind == StudioConstraintKind.fixed &&
        c.toComponentId == kStudioGroundId &&
        (groupOmega[find(c.fromComponentId)] ?? 0).abs() > 1e-9) {
      inconsistent = true;
    }
  }
  if (inconsistent) {
    issues.add(const ValidationIssue(
      severity: ValidationSeverity.error,
      code: 'inconsistent-ratio-loop',
      message: 'The drive, fixed support or ratio loop is inconsistent. '
          'Remove a conflicting connection or correct the drive or dimensions.',
    ));
    return KinematicsModel._(
      supported: false,
      issues: issues,
      componentSpeedRad: const <String, double>{},
      componentSign: const <String, int>{},
      primaryMotorId: null,
      inputSpeedRpm: 0,
      inputDirection: inputDirection,
      linkageInputs: const <String, String?>{},
      ratioToInput: const <String, double>{},
    );
  }

  // ── Undriven groups: honest zero with a warning ─────────────────────
  final Set<String> drivenGroups = <String>{};
  for (final StudioConstraint c in assembly.constraints) {
    if (c.kind == StudioConstraintKind.drive &&
        c.toComponentId != kStudioGroundId) {
      drivenGroups.add(find(c.toComponentId));
    }
  }
  for (final StudioComponent c in assembly.components) {
    if (c.kind == StudioComponentKind.motor) {
      drivenGroups.add(find(c.id));
    }
  }
  for (final String g in groupOmega.keys) {
    if (!drivenGroups.contains(g) &&
        (groupOmega[g] ?? 0).abs() == 0 &&
        _groupHasRotationalBody(assembly, g, find)) {
      // A rotating body with no motor: leave ω = 0 (static) — warn.
      issues.add(ValidationIssue(
        severity: ValidationSeverity.warning,
        code: 'group-undriven:$g',
        message: 'A shaft group has no input drive — it stays static '
            'during playback.',
      ));
    }
  }

  // ── Per-component speeds ───────────────────────────────────────────
  final double inputOmega =
      primaryMotorId == null ? 0 : (groupOmega[find(primaryMotorId!)] ?? 0);
  final Map<String, double> componentSpeedRad = <String, double>{};
  final Map<String, int> componentSign = <String, int>{};
  final Map<String, double> ratioToInput = <String, double>{};
  for (final StudioComponent c in assembly.components) {
    switch (c.kind) {
      case StudioComponentKind.gear:
      case StudioComponentKind.shaft:
      case StudioComponentKind.pulley:
      case StudioComponentKind.motor:
        final double omega = groupOmega[find(c.id)] ?? 0;
        componentSpeedRad[c.id] = omega;
        componentSign[c.id] = omega >= 0 ? 1 : -1;
        ratioToInput[c.id] =
            inputOmega == 0 ? 0 : omega / inputOmega;
      case StudioComponentKind.bearing:
        // Supported, not driven: static by model definition.
        componentSpeedRad[c.id] = 0;
        componentSign[c.id] = 0;
        ratioToInput[c.id] = 0;
      case StudioComponentKind.belt:
      case StudioComponentKind.linkage:
        componentSpeedRad[c.id] = 0;
        componentSign[c.id] = 0;
        ratioToInput[c.id] = 0;
    }
  }

  // ── Linkage inputs: a revolute/drive to a rotating body ────────────
  final Map<String, String?> linkageInputs = <String, String?>{};
  for (final StudioComponent c in assembly.components) {
    if (c.kind != StudioComponentKind.linkage) continue;
    String? driver;
    for (final StudioConstraint con in assembly.constraints) {
      if (con.kind != StudioConstraintKind.revolute &&
          con.kind != StudioConstraintKind.drive) {
        continue;
      }
      if (con.fromComponentId != c.id && con.toComponentId != c.id) {
        continue;
      }
      final String otherId = con.fromComponentId == c.id
          ? con.toComponentId
          : con.fromComponentId;
      if (otherId == c.id || otherId == kStudioGroundId) continue;
      final StudioComponent? other = assembly.componentById(otherId);
      if (other == null) continue;
      if (other.kind == StudioComponentKind.shaft ||
          other.kind == StudioComponentKind.gear ||
          other.kind == StudioComponentKind.motor ||
          other.kind == StudioComponentKind.pulley) {
        driver = otherId;
        break;
      }
    }
    linkageInputs[c.id] = driver;
  }

  return KinematicsModel._(
    supported: true,
    issues: issues,
    componentSpeedRad: componentSpeedRad,
    componentSign: componentSign,
    primaryMotorId: primaryMotorId,
    inputSpeedRpm: inputSpeedRpm,
    inputDirection: inputDirection,
    linkageInputs: linkageInputs,
    ratioToInput: ratioToInput,
  );
}

StudioComponent? _beltPulley(
    MechanicalAssembly assembly, String beltId, String end) {
  for (final StudioConstraint c in assembly.constraints) {
    if (c.kind == StudioConstraintKind.belt &&
        c.fromComponentId == beltId &&
        c.fromPortId == end) {
      return assembly.componentById(c.toComponentId);
    }
  }
  return null;
}

bool _groupHasRotationalBody(MechanicalAssembly assembly, String group,
    String Function(String) find) {
  for (final StudioComponent c in assembly.components) {
    if (find(c.id) == group &&
        (c.kind == StudioComponentKind.gear ||
            c.kind == StudioComponentKind.shaft ||
            c.kind == StudioComponentKind.pulley)) {
      return true;
    }
  }
  return false;
}

/// One evaluated instant of the mechanism.
class MotionFrame {
  const MotionFrame({
    required this.time,
    required this.angles,
    required this.linkagePoses,
    required this.blocked,
    this.blockReason,
  });

  final double time;

  /// component id → absolute angle (rad). Persisted initial angle +
  /// ω·t. Never written back to the assembly.
  final Map<String, double> angles;

  /// linkage id → solved local pose (rigid-transformed to world by the
  /// caller/painter using the component's position and ground angle).
  final Map<String, LinkagePose> linkagePoses;

  /// True when a linkage cannot reach the current crank angle (or the
  /// model is unsupported): playback must stop with [blockReason].
  final bool blocked;
  final String? blockReason;
}

/// Pure evaluation of the model at simulation time [t].
MotionFrame frameAt(MechanicalAssembly assembly, KinematicsModel model,
    double t) {
  if (!model.supported) {
    return MotionFrame(
      time: t,
      angles: const <String, double>{},
      linkagePoses: const <String, LinkagePose>{},
      blocked: true,
      blockReason: 'unsupported-assembly',
    );
  }
  final Map<String, double> angles = <String, double>{};
  for (final StudioComponent c in assembly.components) {
    final double omega = model.componentSpeedRad[c.id] ?? 0;
    angles[c.id] = c.rotationRad + omega * t;
  }

  final Map<String, LinkagePose> poses = <String, LinkagePose>{};
  for (final StudioComponent c in assembly.components) {
    if (c.kind != StudioComponentKind.linkage) continue;
    final String? driverId = model.linkageInputs[c.id];
    final double omega =
        driverId == null ? 0 : (model.componentSpeedRad[driverId] ?? 0);
    final double theta = (c.dims.crankAngle0 ?? 0) + omega * t;
    final LinkagePose pose = solveLinkage(
      crankM: c.dims.crankM ?? 0.04,
      couplerM: c.dims.couplerM ?? 0.08,
      rockerM: c.dims.rockerM ?? 0.06,
      groundM: c.dims.groundM ?? 0.09,
      theta: theta,
      branch: c.dims.branch ?? 1,
    );
    if (!pose.reachable) {
      return MotionFrame(
        time: t,
        angles: angles,
        linkagePoses: poses,
        blocked: true,
        blockReason: 'linkage-unreachable:${c.name}:'
            '${pose.blockReason ?? ''}',
      );
    }
    poses[c.id] = pose;
  }
  return MotionFrame(
    time: t,
    angles: angles,
    linkagePoses: poses,
    blocked: false,
  );
}

/// Stable simulation clock. Motion depends on [time] only; playback
/// speed scales how fast wall-clock advances it, never the geometry.
class SimulationClock {
  double time = 0;
  bool playing = false;

  /// Visual playback multiplier — DISTINCT from the mechanical input
  /// speed stored on the motor.
  double playbackSpeed = 1.0;

  /// Advances the clock by [wallSeconds] of real time while playing.
  void advance(double wallSeconds) {
    if (!playing || wallSeconds <= 0) return;
    // Bound a single advance so a backgrounded app cannot jump the
    // simulation minutes forward on resume.
    final double capped = math.min(wallSeconds, 0.1);
    time += capped * playbackSpeed;
  }

  /// One fixed simulation step, independent of playback speed.
  void singleStep() {
    time += kStudioStepSeconds;
  }

  /// Back to t = 0. Geometry (persisted angles) is untouched — reset
  /// restores the configured state, it never mutates it.
  void reset() {
    time = 0;
  }

  void setPlaying(bool value) => playing = value;

  void setPlayback(double value) {
    if (value > 0 && value.isFinite) playbackSpeed = value;
  }
}
