/// CSV exports for the assembly workspace (Phase 09 §18): component
/// list, bill of materials and motion summary.
///
/// All rows are derived from persisted data or evaluated from the
/// kinematics model at explicit times — no example values, no
/// fabricated measurements. RFC 4180 quoting with the spreadsheet
/// formula-injection guard (a cell starting = + - @ gets a leading
/// tick), matching the app's existing CSV convention.
library;

import 'dart:math' as math;

import '../domain/assembly_dto.dart';
import '../domain/bom.dart';
import '../domain/component_geometry.dart';
import '../domain/constraints.dart';
import '../domain/kinematics_engine.dart';
import '../domain/studio_types.dart';

String _cell(String v) {
  String s = v;
  if (s.isNotEmpty &&
      (s.startsWith('=') ||
          s.startsWith('+') ||
          s.startsWith('-') ||
          s.startsWith('@'))) {
    s = "'$s";
  }
  if (s.contains(',') || s.contains('"') || s.contains('\n')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String _csv(List<List<String>> rows) =>
    rows.map((List<String> r) => r.map(_cell).join(',')).join('\r\n');

/// One row per component: identity, pose, dimensions, references.
String componentListCsv(MechanicalAssembly assembly) {
  final List<List<String>> rows = <List<String>>[
    <String>[
      'id',
      'type',
      'name',
      'x_mm',
      'y_mm',
      'rotation_deg',
      'dimensions',
      'catalogue_ref',
      'material_ref',
      'provenance',
    ],
  ];
  for (final StudioComponent c in assembly.components) {
    rows.add(<String>[
      c.id,
      c.kind.label,
      c.name,
      (c.xM * 1000).toStringAsFixed(2),
      (c.yM * 1000).toStringAsFixed(2),
      (c.rotationRad * 180 / math.pi).toStringAsFixed(1),
      dimensionLabel(c),
      c.catalogRef ?? '',
      c.materialRef ?? '',
      c.provenance,
    ]);
  }
  return _csv(rows);
}

/// BOM CSV using the shared [buildBom] grouping.
String bomCsv(MechanicalAssembly assembly) {
  final List<List<String>> rows = <List<String>>[List<String>.from(kBomHeader)];
  for (final BomRow row in buildBom(assembly)) {
    rows.add(row.toCsvRow());
  }
  return _csv(rows);
}

/// Motion summary: a header block of the calculated drive facts plus a
/// bounded time series of angular positions for every rotational
/// component (evaluated with [frameAt] — real results, not samples of
/// anything else).
String motionSummaryCsv({
  required MechanicalAssembly assembly,
  required KinematicsModel model,
  double horizonSeconds = 4.0,
  int samples = 41,
}) {
  final List<List<String>> rows = <List<String>>[
    <String>['# MWP assembly motion summary'],
    <String>['# engine', model.supported ? kAssemblyEngineVersion : 'unsupported'],
    <String>[
      '# input_speed_rpm',
      model.inputSpeedRpm.toStringAsFixed(0),
    ],
    <String>['# input_direction', model.inputDirection.label],
    <String>[
      '# assumptions',
      'ideal no-slip kinematics; no friction losses, torque, stress or '
          'efficiency are computed',
    ],
    <String>[],
    <String>['time_s', 'component', 'type', 'angle_deg', 'speed_rpm'],
  ];
  if (!model.supported) {
    rows.add(<String>['', 'unsupported', '', '', '']);
    for (final ValidationIssue issue in model.issues) {
      if (issue.isBlocking) {
        rows.add(<String>['# blocked', issue.code, issue.message, '', '']);
      }
    }
    return _csv(rows);
  }
  final int n = samples.clamp(2, 401).toInt();
  for (int i = 0; i < n; i++) {
    final double t = horizonSeconds * i / (n - 1);
    final MotionFrame frame = frameAt(assembly, model, t);
    if (frame.blocked) {
      rows.add(<String>[t.toStringAsFixed(3), 'blocked', frame.blockReason ?? 'unreachable', '', '']);
      break;
    }
    for (final StudioComponent c in assembly.components) {
      if (c.kind != StudioComponentKind.gear &&
          c.kind != StudioComponentKind.shaft &&
          c.kind != StudioComponentKind.pulley &&
          c.kind != StudioComponentKind.motor) {
        continue;
      }
      final double angle =
          (frame.angles[c.id] ?? 0) * 180 / math.pi;
      rows.add(<String>[
        t.toStringAsFixed(3),
        c.id,
        c.kind.label,
        angle.toStringAsFixed(2),
        radPerSecToRpm(model.componentSpeedRad[c.id] ?? 0)
            .toStringAsFixed(1),
      ]);
    }
  }
  return _csv(rows);
}
