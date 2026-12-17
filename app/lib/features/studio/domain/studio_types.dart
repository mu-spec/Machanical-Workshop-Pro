/// Phase 09 studio primitives: component kinds, port and constraint
/// vocabularies, unit helpers and the shared tolerances every domain
/// file agrees on.
///
/// Tolerances are GEOMETRIC compatibility only. Nothing in this file
/// implies a fit class, a bearing rating, a stress limit or any other
/// engineering certification — the studio is a deterministic kinematic
/// workspace, not a CAD or analysis tool.
library;

import 'dart:math' as math;

/// Component families the approved studio supports. Anything else is
/// refused at the door — this is not a general-purpose CAD editor.
enum StudioComponentKind {
  gear,
  shaft,
  bearing,
  pulley,
  belt,
  linkage,
  motor;

  String get label => switch (this) {
        StudioComponentKind.gear => 'Gear',
        StudioComponentKind.shaft => 'Shaft',
        StudioComponentKind.bearing => 'Bearing',
        StudioComponentKind.pulley => 'Pulley',
        StudioComponentKind.belt => 'Belt',
        StudioComponentKind.linkage => 'Four-bar linkage',
        StudioComponentKind.motor => 'Motor',
      };

  static StudioComponentKind? tryParse(String raw) {
    for (final StudioComponentKind k in values) {
      if (k.name == raw) return k;
    }
    return null;
  }
}

/// What a physical connection point on a component is. Ports are DERIVED
/// from component kind and geometry — the derivation is deterministic,
/// so a persisted constraint can never reference a port that does not
/// exist unless its component does not exist either (rejected on load).
enum StudioPortKind {
  /// Rotational axis centre (gears, shafts, bearings, pulleys, motors).
  axis,

  /// Pitch/rim contact (gear mesh, belt run on a pulley).
  rim,

  /// One end of a belt.
  end,

  /// In-plane pivot of a linkage ground frame.
  pivot,
}

/// Supported constraint kinds. Each has an explicit compatibility rule
/// in `constraints.dart`; unsupported combinations are refused with a
/// reason instead of being silently coerced.
enum StudioConstraintKind {
  fixed,
  coaxial,
  bearingSupport,
  gearMesh,
  belt,
  revolute,
  grounded,
  drive;

  String get label => switch (this) {
        StudioConstraintKind.fixed => 'Fixed component',
        StudioConstraintKind.coaxial => 'Coaxial attachment',
        StudioConstraintKind.bearingSupport => 'Bearing-supported shaft',
        StudioConstraintKind.gearMesh => 'Gear mesh',
        StudioConstraintKind.belt => 'Belt connection',
        StudioConstraintKind.revolute => 'Revolute joint',
        StudioConstraintKind.grounded => 'Grounded linkage',
        StudioConstraintKind.drive => 'Input motor drive',
      };

  static StudioConstraintKind? tryParse(String raw) {
    for (final StudioConstraintKind k in values) {
      if (k.name == raw) return k;
    }
    return null;
  }
}

/// Belt wrap configuration. Open belts reverse nothing; crossed belts
/// reverse the driven shaft — both are computed, never assumed.
enum BeltArrangement {
  open,
  crossed;

  String get label => switch (this) {
        BeltArrangement.open => 'Open belt',
        BeltArrangement.crossed => 'Crossed belt',
      };

  static BeltArrangement? tryParse(String raw) {
    for (final BeltArrangement k in values) {
      if (k.name == raw) return k;
    }
    return null;
  }
}

/// Motor rotation sense, viewed from the front (top view, axes pointing
/// at the viewer). Mathematical positive = counter-clockwise.
enum DriveDirection {
  clockwise,
  counterclockwise;

  String get label => switch (this) {
        DriveDirection.clockwise => 'CW',
        DriveDirection.counterclockwise => 'CCW',
      };

  /// +1 for CCW (mathematical positive), -1 for CW.
  double get sign =>
      this == DriveDirection.counterclockwise ? 1.0 : -1.0;

  static DriveDirection? tryParse(String raw) {
    for (final DriveDirection k in values) {
      if (k.name == raw) return k;
    }
    return null;
  }
}

/// Sentinel component id for the world/ground endpoint of `fixed` and
/// `grounded` constraints. Never a real component.
const String kStudioGroundId = '__ground__';

/// Axis-coincidence tolerance for coaxial / bearing / revolute / drive
/// connections: 0.1 mm. Two centres farther apart than this are NOT the
/// same axis, and the studio moves nothing to make them match.
const double kStudioAxisTolM = 1e-4;

/// Gear centre-distance tolerance: 0.5 mm absolute. Beyond it the mesh
/// is refused with the expected and actual distances spelled out — the
/// gears are never nudged into place.
const double kStudioCentreTolM = 5e-4;

/// Bore/shaft geometric compatibility tolerance: 0.2 mm. This says the
/// cylinders coincide; it says nothing about fit class, clearance or
/// interference.
const double kStudioBoreTolM = 2e-4;

/// Module equality tolerance for a gear pair (1 µm).
const double kStudioModuleTolM = 1e-6;

/// Component cap. Bounded so history snapshots and canvas painting stay
/// predictable on the reference device.
const int kMaxAssemblyComponents = 64;

/// Undo/redo depth. Bounded on purpose: the editor never stores a drag
/// frame per pointer move, and playback never writes history at all.
const int kMaxHistoryDepth = 60;

/// Motor input speed bounds (RPM, canonical). Educational range — not a
/// machine rating.
const double kMinMotorRpm = 0.0;
const double kMaxMotorRpm = 20000.0;

/// Fixed single-step of simulation time (seconds).
const double kStudioStepSeconds = 0.05;

/// Assembly JSON format written by this build.
const int kAssemblyFormatVersion = 1;

/// Kinematics engine identifier recorded in every saved assembly.
const String kAssemblyEngineVersion = 'studio-kinematics-1';

/// Thrown when persisted assembly JSON is malformed, dangling or
/// carries an unsupported configuration. [reason] is a short stable
/// code; screens map it to a full sentence.
class AssemblyFormatException implements Exception {
  const AssemblyFormatException(this.reason);

  final String reason;

  @override
  String toString() => 'AssemblyFormatException($reason)';
}

// ── Unit helpers ──────────────────────────────────────────────────────

const double _twoPi = 2 * math.pi;

/// Revolutions per minute → radians per second (canonical).
/// Editable dimension fields recognised by the m72 sheet. The value
/// carries its unit in [unit] ('mm', 'RPM', '' for counts and enums).
enum StudioDimension {
  teeth('Teeth', ''),
  module('Module', 'mm'),
  pitchDiameter('Pitch diameter', 'mm'),
  diameter('Diameter', 'mm'),
  bore('Bore', 'mm'),
  outer('Outside diameter', 'mm'),
  width('Width', 'mm'),
  length('Length', 'mm'),
  bodyDiameter('Body diameter', 'mm'),
  crank('Crank', 'mm'),
  coupler('Coupler', 'mm'),
  rocker('Rocker', 'mm'),
  ground('Ground link', 'mm'),
  rpm('Input speed', 'RPM'),
  arrangement('Belt arrangement', '');

  const StudioDimension(this.label, this.unit);

  final String label;
  final String unit;
}

double rpmToRadPerSec(double rpm) => rpm * _twoPi / 60.0;

/// Radians per second → revolutions per minute.
double radPerSecToRpm(double radPerSec) => radPerSec * 60.0 / _twoPi;

/// Millimetres → metres (the DTO's canonical length unit).
double mmToM(double mm) => mm / 1000.0;

/// Metres → millimetres (display).
double mToMm(double m) => m * 1000.0;

/// Normalises an angle to (-π, π].
double normaliseAngle(double rad) {
  double a = rad % _twoPi;
  if (a > math.pi) a -= _twoPi;
  if (a <= -math.pi) a += _twoPi;
  return a;
}

/// Formats a ratio magnitude as an ideal integer pair when the tooth
/// counts reduce cleanly, e.g. `2:1`. Falls back to one decimal.
String formatRatio(double magnitude) {
  if (!magnitude.isFinite || magnitude <= 0) return '—';
  // Try small integer pairs (1:1 … 40:1).
  for (int den = 1; den <= 40; den++) {
    final double num = magnitude * den;
    if ((num - num.roundToDouble()).abs() < 1e-9 &&
        num.round() >= 1 &&
        num.round() <= 400) {
      return '${num.round()}:$den';
    }
  }
  return '${magnitude.toStringAsFixed(2)}:1';
}
