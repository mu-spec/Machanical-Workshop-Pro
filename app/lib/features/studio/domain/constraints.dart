/// Connection compatibility and assembly-level validation (m71
/// constraints).
///
/// Two layers:
///  1. [validateConnection] — can this ONE connection be made? Runs at
///     edit time so the user gets an immediate, specific refusal.
///  2. [validateAssembly] — re-checks every persisted constraint against
///     the CURRENT geometry (positions move!) and detects duplicate,
///     contradictory and overconstrained states.
///
/// Rule: physical dimensions are NEVER adjusted to make a check pass.
/// Every refusal states the numbers involved so the user can fix them.
library;

import 'dart:math' as math;

import 'assembly_dto.dart';
import 'studio_types.dart';

/// Verdict for a single connection attempt.
class ConnectionVerdict {
  const ConnectionVerdict.ok()
      : ok = true,
        refusal = null;
  const ConnectionVerdict.refused(this.refusal) : ok = false;

  final bool ok;

  /// Stable refusal sentence (null when [ok]).
  final String? refusal;
}

double _dist(double x1, double y1, double x2, double y2) =>
    math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));

/// Validates one proposed connection against the assembly it would join.
ConnectionVerdict validateConnection(
  MechanicalAssembly assembly, {
  required StudioConstraintKind kind,
  required String fromComponentId,
  required String fromPortId,
  required String toComponentId,
  required String toPortId,
}) {
  // Ground endpoints are only legal for world-anchored kinds.
  final bool toGround = toComponentId == kStudioGroundId;
  if (toGround &&
      kind != StudioConstraintKind.fixed &&
      kind != StudioConstraintKind.grounded) {
    return const ConnectionVerdict.refused(
        'Only fixed or grounded connections may attach to the world.');
  }
  if (!toGround && fromComponentId == toComponentId) {
    return const ConnectionVerdict.refused(
        'A component cannot be connected to itself.');
  }

  final StudioComponent? from = assembly.componentById(fromComponentId);
  if (from == null) {
    return const ConnectionVerdict.refused(
        'The source component no longer exists.');
  }
  final StudioComponent? to = toGround
      ? null
      : assembly.componentById(toComponentId);
  if (!toGround && to == null) {
    return const ConnectionVerdict.refused(
        'The target component no longer exists.');
  }

  // Ports must exist on their components.
  if (!portsOf(from).any((StudioPort p) => p.id == fromPortId)) {
    return ConnectionVerdict.refused(
        'Port "$fromPortId" does not exist on the ${from.kind.label}.');
  }
  if (to != null &&
      !portsOf(to).any((StudioPort p) => p.id == toPortId)) {
    return ConnectionVerdict.refused(
        'Port "$toPortId" does not exist on the ${to.kind.label}.');
  }

  // Already connected? Same pair + same kind is a duplicate.
  for (final StudioConstraint c in assembly.constraints) {
    final bool samePair = (c.fromComponentId == fromComponentId &&
            c.toComponentId == toComponentId) ||
        (c.fromComponentId == toComponentId &&
            c.toComponentId == fromComponentId);
    if (samePair && c.kind == kind) {
      return ConnectionVerdict.refused(
          'These components already have a ${c.kind.label} connection.');
    }
  }

  switch (kind) {
    case StudioConstraintKind.fixed:
      if (!toGround) {
        return const ConnectionVerdict.refused(
            'Fixed attachments between moving components are not supported; use a compatible axis connection.');
      }
      if (from.kind == StudioComponentKind.belt ||
          from.kind == StudioComponentKind.linkage) {
        return const ConnectionVerdict.refused(
            'Use grounded for a linkage; belts connect by their pulley ends.');
      }
      return const ConnectionVerdict.ok();

    case StudioConstraintKind.grounded:
      if (!toGround) {
        return const ConnectionVerdict.refused('A grounded linkage must connect to the world.');
      }
      if (from.kind != StudioComponentKind.linkage) {
        return ConnectionVerdict.refused(
            'Grounding applies to a four-bar linkage, not a '
            '${from.kind.label}.');
      }
      return const ConnectionVerdict.ok();

    case StudioConstraintKind.coaxial:
    case StudioConstraintKind.drive:
    case StudioConstraintKind.revolute:
      if (fromPortId != 'axis' && fromPortId != 'crank' ||
          toPortId != 'axis' && toPortId != 'crank') {
        return const ConnectionVerdict.refused('This connection requires rotational axis or crank ports.');
      }
      if (from.kind == StudioComponentKind.bearing ||
          to!.kind == StudioComponentKind.bearing) {
        return const ConnectionVerdict.refused(
            'Bearings support shafts through a bearing-support connection, not a rigid drive.');
      }
      if (kind == StudioConstraintKind.drive &&
          from.kind != StudioComponentKind.motor && to.kind != StudioComponentKind.motor) {
        return const ConnectionVerdict.refused('A motor drive requires a motor.');
      }
      return _coincidentCheck(kind, from, to!, toPortId);

    case StudioConstraintKind.bearingSupport:
      if (from.kind != StudioComponentKind.bearing ||
          to!.kind != StudioComponentKind.shaft ||
          fromPortId != 'axis' || toPortId != 'axis') {
        return const ConnectionVerdict.refused(
            'A bearing-supported shaft connects a Bearing to a Shaft.');
      }
      final ConnectionVerdict coax =
          _coincidentCheck(kind, from, to, toPortId);
      if (!coax.ok) return coax;
      // Geometric bore/shaft compatibility ONLY — never a fit claim.
      final double bore = from.dims.boreM ?? 0;
      final double shaft = to.dims.diameterM ?? 0;
      if ((bore - shaft).abs() > kStudioBoreTolM) {
        return ConnectionVerdict.refused(
            'Bearing bore ${(bore * 1000).toStringAsFixed(2)} mm vs shaft '
            '⌀${(shaft * 1000).toStringAsFixed(2)} mm — geometrically '
            'incompatible. Dimensions are not changed for you; edit one '
            'to match. (Geometric compatibility only: no fit class, '
            'clearance or bearing life is inferred.)');
      }
      return const ConnectionVerdict.ok();

    case StudioConstraintKind.gearMesh:
      if (from.kind != StudioComponentKind.gear ||
          to!.kind != StudioComponentKind.gear ||
          fromPortId != 'rim' || toPortId != 'rim') {
        return const ConnectionVerdict.refused(
            'A gear mesh connects two Gears.');
      }
      final double? m1 = from.dims.moduleM;
      final double? m2 = to.dims.moduleM;
      if (m1 == null || m2 == null) {
        return const ConnectionVerdict.refused(
            'Both gears need a module before they can mesh.');
      }
      if ((m1 - m2).abs() > kStudioModuleTolM) {
        return ConnectionVerdict.refused(
            'Modules differ: ${(m1 * 1000).toStringAsFixed(3)} mm vs '
            '${(m2 * 1000).toStringAsFixed(3)} mm. Meshing gears must '
            'share one module — the studio will not alter either gear.');
      }
      final double expected = (m1 * ((from.dims.teeth ?? 0) +
                  (to.dims.teeth ?? 0))) /
              2.0;
      final double actual =
          _dist(from.xM, from.yM, to.xM, to.yM);
      if ((expected - actual).abs() > kStudioCentreTolM) {
        return ConnectionVerdict.refused(
            'Centre distance is ${(actual * 1000).toStringAsFixed(2)} mm; '
            'z₁+z₂ at module m needs '
            '${(expected * 1000).toStringAsFixed(2)} mm. Move the gears '
            'apart/together yourself — nothing is nudged automatically.');
      }
      return const ConnectionVerdict.ok();

    case StudioConstraintKind.belt:
      final bool fromIsBeltEnd =
          from.kind == StudioComponentKind.belt && fromPortId == 'endA' ||
              from.kind == StudioComponentKind.belt && fromPortId == 'endB';
      final StudioComponent? pulley = to;
      if (!fromIsBeltEnd || pulley == null) {
        return const ConnectionVerdict.refused(
            'A belt connection joins a Belt end to a Pulley rim.');
      }
      if (pulley.kind != StudioComponentKind.pulley ||
          toPortId != 'rim') {
        return const ConnectionVerdict.refused(
            'A belt end must attach to a Pulley rim port.');
      }
      // This end must be free.
      for (final StudioConstraint c in assembly.constraints) {
        if (c.kind == StudioConstraintKind.belt &&
            c.fromComponentId == from.id &&
            c.fromPortId == fromPortId) {
          return ConnectionVerdict.refused(
              'Belt end ${fromPortId == 'endA' ? 'A' : 'B'} is already '
              'connected.');
        }
      }
      // Reach check against the OTHER end's pulley if already connected.
      final StudioComponent? otherPulley =
          _otherBeltEndPulley(assembly, from, fromPortId == 'endA'
              ? 'endB'
              : 'endA');
      final double d1 = pulley.dims.pitchDiameterM ?? 0;
      if (otherPulley != null) {
        final double d2 = otherPulley.dims.pitchDiameterM ?? 0;
        final double cDist =
            _dist(pulley.xM, pulley.yM, otherPulley.xM, otherPulley.yM);
        if (cDist <= (d1 + d2) / 2.0) {
          return ConnectionVerdict.refused(
              'Belt cannot reach: centre distance '
              '${(cDist * 1000).toStringAsFixed(1)} mm must exceed '
              '${((d1 + d2) / 2.0 * 1000).toStringAsFixed(1)} mm '
              '(half the sum of the diameters).');
        }
      }
      return const ConnectionVerdict.ok();
  }
}

ConnectionVerdict _coincidentCheck(StudioConstraintKind kind,
    StudioComponent from, StudioComponent to, String toPortId) {
  final double dist = _dist(from.xM, from.yM, to.xM, to.yM);
  if (dist > kStudioAxisTolM) {
    return ConnectionVerdict.refused(
        '${kind.label}: the two axes are '
        '${(dist * 1000).toStringAsFixed(2)} mm apart (tolerance '
        '${(kStudioAxisTolM * 1000).toStringAsFixed(2)} mm). Move them '
        'into coincidence — positions are never adjusted silently.');
  }
  return const ConnectionVerdict.ok();
}

StudioComponent? _otherBeltEndPulley(MechanicalAssembly assembly,
    StudioComponent belt, String otherEnd) {
  for (final StudioConstraint c in assembly.constraints) {
    if (c.kind == StudioConstraintKind.belt &&
        c.fromComponentId == belt.id &&
        c.fromPortId == otherEnd) {
      return assembly.componentById(c.toComponentId);
    }
  }
  return null;
}

// ── Assembly-level validation ─────────────────────────────────────────

enum ValidationSeverity { error, warning }

class ValidationIssue {
  const ValidationIssue({
    required this.severity,
    required this.code,
    required this.message,
    this.componentIds = const <String>[],
  });

  final ValidationSeverity severity;

  /// Stable code for tests and search.
  final String code;

  /// Full sentence shown to the user.
  final String message;

  final List<String> componentIds;

  bool get isBlocking => severity == ValidationSeverity.error;
}

/// Re-validates the whole document: every stored constraint against the
/// current geometry, duplicate couplings between the same shafts,
/// conflicting drives, and belt/linkage completeness. Errors block the
/// simulation; warnings inform without stopping it.
List<ValidationIssue> validateAssembly(MechanicalAssembly assembly) {
  final List<ValidationIssue> issues = <ValidationIssue>[];

  // 1. Stored constraints must still hold where positions can drift.
  for (final StudioConstraint c in assembly.constraints) {
    final ConnectionVerdict v = validateConnection(
      _withoutConstraint(assembly, c),
      kind: c.kind,
      fromComponentId: c.fromComponentId,
      fromPortId: c.fromPortId,
      toComponentId: c.toComponentId,
      toPortId: c.toPortId,
    );
    if (!v.ok) {
      issues.add(ValidationIssue(
        severity: ValidationSeverity.error,
        code: 'constraint-no-longer-valid:${c.id}',
        message: v.refusal!,
        componentIds: <String>[c.fromComponentId, c.toComponentId],
      ));
    }
  }

  // 2. Two different couplings between the same pair of components are
  //    contradictory (e.g. a gear mesh AND a belt between one pair).
  final Set<String> pairKinds = <String>{};
  for (final StudioConstraint c in assembly.constraints) {
    if (c.toComponentId == kStudioGroundId) continue;
    final String pair = c.fromComponentId.compareTo(c.toComponentId) <= 0
        ? '${c.fromComponentId}|${c.toComponentId}'
        : '${c.toComponentId}|${c.fromComponentId}';
    // Coaxial + drive + revolute on one pair all mean "same axis" and
    // compose; a ratio coupling (gearMesh/belt) with another coupling
    // type on the same pair is the contradiction we flag.
    final bool ratioKind = c.kind == StudioConstraintKind.gearMesh ||
        c.kind == StudioConstraintKind.belt;
    final String key = '$pair:${ratioKind ? 'ratio' : 'axis'}';
    if (ratioKind && pairKinds.contains('$pair:axis')) {
      issues.add(ValidationIssue(
        severity: ValidationSeverity.error,
        code: 'contradictory-coupling:$pair',
        message: 'These components are rigidly coaxial AND coupled by a '
            'ratio — a contradiction. Remove one connection.',
        componentIds: <String>[c.fromComponentId, c.toComponentId],
      ));
    }
    if (ratioKind && pairKinds.contains('$pair:ratio')) {
      issues.add(ValidationIssue(
        severity: ValidationSeverity.error,
        code: 'double-coupling:$pair',
        message: 'These components are connected twice by ratio '
            'couplings — remove one.',
        componentIds: <String>[c.fromComponentId, c.toComponentId],
      ));
    }
    pairKinds.add(key);
  }

  // 3. Conflicting input drives: two motors on the same shaft group at
  //    different speeds. Union-find over rigid rotation links.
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
      // Bearings never rotate with the shaft in this model.
      final StudioComponent? a = assembly.componentById(c.fromComponentId);
      final StudioComponent? b = assembly.componentById(c.toComponentId);
      if (a?.kind == StudioComponentKind.bearing ||
          b?.kind == StudioComponentKind.bearing) {
        continue;
      }
      union(c.fromComponentId, c.toComponentId);
    }
  }

  final Map<String, List<StudioComponent>> motorsByGroup =
      <String, List<StudioComponent>>{};
  for (final StudioComponent c in assembly.components) {
    if (c.kind == StudioComponentKind.motor) {
      motorsByGroup
          .putIfAbsent(find(c.id), () => <StudioComponent>[])
          .add(c);
    }
  }
  for (final List<StudioComponent> motors in motorsByGroup.values) {
    if (motors.length < 2) continue;
    final StudioComponent first = motors.first;
    final double rpm = first.dims.rpm ?? 0;
    final String dir = first.dims.direction ?? 'counterclockwise';
    for (final StudioComponent other in motors.skip(1)) {
      final double otherRpm = other.dims.rpm ?? 0;
      final String otherDir = other.dims.direction ?? 'counterclockwise';
      if ((otherRpm - rpm).abs() > 1e-6 || otherDir != dir) {
        issues.add(ValidationIssue(
          severity: ValidationSeverity.error,
          code: 'conflicting-drives:${first.id}:${other.id}',
          message: 'Two input drives share one shaft at different '
              'settings (${rpm.toStringAsFixed(0)} RPM $dir vs '
              '${otherRpm.toStringAsFixed(0)} RPM $otherDir). The '
              'simulation cannot choose — make them agree or remove one '
              'drive.',
          componentIds: <String>[first.id, other.id],
        ));
      }
    }
  }

  // 4. Belt completeness: each belt needs both ends connected to pulleys.
  for (final StudioComponent c in assembly.components) {
    if (c.kind != StudioComponentKind.belt) continue;
    final Set<String> ends = <String>{};
    for (final StudioConstraint con in assembly.constraints) {
      if (con.kind == StudioConstraintKind.belt &&
          con.fromComponentId == c.id) {
        ends.add(con.fromPortId);
      }
    }
    if (ends.length < 2) {
      issues.add(ValidationIssue(
        severity: ValidationSeverity.warning,
        code: 'belt-ends-free:${c.id}',
        message: 'Belt "${c.name}" has a free end — connect both ends '
            'to pulley rims to give it a drive.',
        componentIds: <String>[c.id],
      ));
    }
  }

  // 5. A four-bar that is neither grounded nor attached is honest
  //    geometry but cannot move with the machine — warn, don't block.
  for (final StudioComponent c in assembly.components) {
    if (c.kind != StudioComponentKind.linkage) continue;
    bool anchored = false;
    for (final StudioConstraint con in assembly.constraints) {
      if ((con.fromComponentId == c.id ||
              con.toComponentId == c.id) &&
          (con.kind == StudioConstraintKind.grounded ||
              con.kind == StudioConstraintKind.revolute ||
              con.kind == StudioConstraintKind.drive)) {
        anchored = true;
        break;
      }
    }
    if (!anchored) {
      issues.add(ValidationIssue(
        severity: ValidationSeverity.warning,
        code: 'linkage-free:${c.id}',
        message: 'Linkage "${c.name}" has no ground or drive connection '
            '— it stays static during playback.',
        componentIds: <String>[c.id],
      ));
    }
  }

  return issues;
}

/// Copy of the assembly without [remove], so a stored constraint can be
/// re-checked as if newly proposed (the duplicate rule must not refuse
/// the constraint with itself).
MechanicalAssembly _withoutConstraint(
    MechanicalAssembly assembly, StudioConstraint remove) =>
    assembly.copyWith(
      constraints: assembly.constraints
          .where((StudioConstraint c) => c.id != remove.id)
          .toList(),
    );
