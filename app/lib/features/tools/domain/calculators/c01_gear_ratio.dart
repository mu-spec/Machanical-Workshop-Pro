import 'calculator_spec.dart';

/// C01 — Gear ratio and output speed (spur/helical gear train, no slip).
///
/// The acceptance example lives here as the primary fixture:
/// 20 / 40 teeth at 1500 RPM → 750 RPM, ideal torque multiplier 2.
final CalculatorSpec c01GearRatio = CalculatorSpec(
  id: 'c01-gear-ratio',
  version: '1.0.0',
  title: 'Gear ratio & output speed',
  category: 'Drives',
  description:
      'Speed ratio, output speed and ideal torque multiplier for a two-shaft '
      'gear pair from tooth counts and driver speed.',
  formulaText: 'speed factor = N(driver) / N(driven);  n(driven) = n(driver) × factor;  '
      'ideal torque multiplier = N(driven) / N(driver) = 1 / factor',
  assumptions: <String>[
    'Rigid teeth, no slip: the ratio is exactly the tooth ratio.',
    'Both shafts are parallel (spur or helical pair, same helix hand).',
    'No mesh losses, no windage, no tooth deflection — the torque figure is an ideal multiplier, not a deliverable torque.',
  ],
  limitations: <String>[
    'Does not model efficiency, backlash, contact stress or tooth bending.',
    'A multi-stage train must be calculated stage by stage and combined.',
  ],
  sources: <String>[
    'Standard gear-train kinematics: for a pair without slip the angular-velocity ratio equals the inverse tooth ratio.',
    'Ideal torque multiplication is the inverse of the speed ratio (power conservation, loss-free).',
  ],
  diagram: 'gear',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'driverTeeth',
      label: 'Driver teeth (pinion)',
      dimension: 'dimensionless',
      units: <String>['1'],
      minValue: 1,
      hint: 'Teeth on the input gear.',
      exampleValue: 20,
      exampleUnit: '1',
    ),
    CalcInputSpec(
      key: 'drivenTeeth',
      label: 'Driven teeth (wheel)',
      dimension: 'dimensionless',
      units: <String>['1'],
      minValue: 1,
      hint: 'Teeth on the output gear.',
      exampleValue: 40,
      exampleUnit: '1',
    ),
    CalcInputSpec(
      key: 'driverSpeed',
      label: 'Driver speed',
      dimension: 'rotationalSpeed',
      units: <String>['RPM', 'rad/s', 'Hz'],
      minValue: 0,
      exampleValue: 1500,
      exampleUnit: 'RPM',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'outputSpeed', label: 'Output speed', dimension: 'rotationalSpeed', units: <String>['RPM', 'rad/s', 'Hz'], primary: true),
    CalcOutputSpec(key: 'speedFactor', label: 'Speed factor (driver/driven)', dimension: 'dimensionless', units: <String>['1']),
    CalcOutputSpec(key: 'idealTorqueMultiplier', label: 'Ideal torque multiplier', dimension: 'dimensionless', units: <String>['1']),
    CalcOutputSpec(key: 'speedChangePct', label: 'Speed change', dimension: 'percent', units: <String>['%']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '20/40 teeth at 1500 RPM',
      inputs: <String, double>{'driverTeeth': 20, 'drivenTeeth': 40, 'driverSpeed': 157.07963267948966},
      expectedValues: <String, double>{
        'outputSpeed': 78.53981633974483,
        'speedFactor': 0.5,
        'idealTorqueMultiplier': 2,
        'speedChangePct': -50,
      },
      tolerance: 1e-12,
      note: 'Acceptance example from the task: 20/40 t at 1500 RPM → 750 RPM, torque ×2. '
          'Speed given in canonical rad/s (1500 RPM = 1500 × 2π/60).',
    ),
    CalcFixture(
      name: 'Equal gears preserve speed',
      inputs: <String, double>{'driverTeeth': 30, 'drivenTeeth': 30, 'driverSpeed': 1000},
      expectedValues: <String, double>{
        'outputSpeed': 1000,
        'speedFactor': 1,
        'idealTorqueMultiplier': 1,
        'speedChangePct': 0,
      },
      tolerance: 1e-12,
      note: 'Identity case: equal tooth counts must return speed unchanged, multiplier 1.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double driverTeeth = c['driverTeeth']!;
    final double drivenTeeth = c['drivenTeeth']!;
    final double driverSpeed = c['driverSpeed']!;
    assert(driverTeeth > 0 && drivenTeeth > 0, 'tooth counts must be positive');
    final double speedFactor = driverTeeth / drivenTeeth;
    final double outputSpeed = driverSpeed * speedFactor;
    final double torqueMultiplier = drivenTeeth / driverTeeth;
    final double speedChangePct = driverSpeed == 0 ? 0 : (outputSpeed - driverSpeed) / driverSpeed * 100;
    return CalcOutcome(
      values: <String, double>{
        'outputSpeed': outputSpeed,
        'speedFactor': speedFactor,
        'idealTorqueMultiplier': torqueMultiplier,
        'speedChangePct': speedChangePct,
      },
      warnings: <String>[
        'Idealised: no slip and no losses — a real pair delivers less torque than the multiplier suggests.',
      ],
    );
  },
);
