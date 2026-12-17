import 'calculator_spec.dart';

/// C03 — Pulley / roller speed from diameters (belt or chain, no slip).
final CalculatorSpec c03PulleySpeed = CalculatorSpec(
  id: 'c03-pulley-speed',
  version: '1.0.0',
  title: 'Pulley speed',
  category: 'Drives',
  description:
      'Output speed of a belt- or chain-driven pulley pair from the two '
      'diameters and the driver speed.',
  formulaText: 'speed factor = D(driver) / D(driven);  n(driven) = n(driver) × factor',
  assumptions: <String>[
    'No slip between belt and sheave (positive traction assumed).',
    'Diameters are pitch diameters for V-belts, outside diameters for flat belts/chain sprockets — pick the one that matches your drive.',
    'Elastic creep of the belt is ignored.',
  ],
  limitations: <String>[
    'Does not model belt slip, creep, catenary sag or chain polygonal action.',
    'Speed-dependent diameter changes (belt wedge, chain wear) are not modelled.',
  ],
  sources: <String>[
    'Standard belt-drive kinematics: with no slip, surface speeds match, so n₂ = n₁ · D₁ / D₂.',
  ],
  diagram: 'pulley',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'driverDiameter',
      label: 'Driver diameter',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 100,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'drivenDiameter',
      label: 'Driven diameter',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 200,
      exampleUnit: 'mm',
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
      name: 'Ø100 driven by Ø200 at 1500 RPM',
      inputs: <String, double>{'driverDiameter': 0.2, 'drivenDiameter': 0.1, 'driverSpeed': 157.07963267948966},
      expectedValues: <String, double>{
        'outputSpeed': 314.1592653589793,
        'speedFactor': 2,
        'idealTorqueMultiplier': 0.5,
        'speedChangePct': 100,
      },
      tolerance: 1e-12,
      note: 'Driver Ø200 mm, driven Ø100 mm at 1500 RPM → 3000 RPM (2× speed, torque halved).',
    ),
    CalcFixture(
      name: 'Equal pulleys preserve speed',
      inputs: <String, double>{'driverDiameter': 0.1, 'drivenDiameter': 0.1, 'driverSpeed': 1000},
      expectedValues: <String, double>{
        'outputSpeed': 1000,
        'speedFactor': 1,
        'idealTorqueMultiplier': 1,
        'speedChangePct': 0,
      },
      tolerance: 1e-12,
      note: 'Identity case: equal diameters must return the driver speed unchanged.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Driver diameter must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['driverDiameter'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Driven diameter must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['drivenDiameter'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double driverDiameter = c['driverDiameter']!;
    final double drivenDiameter = c['drivenDiameter']!;
    final double driverSpeed = c['driverSpeed']!;
    assert(driverDiameter > 0 && drivenDiameter > 0, 'diameters must be positive');
    final double speedFactor = driverDiameter / drivenDiameter;
    final double outputSpeed = driverSpeed * speedFactor;
    final double torqueMultiplier = drivenDiameter / driverDiameter;
    final double speedChangePct = driverSpeed == 0 ? 0 : (outputSpeed - driverSpeed) / driverSpeed * 100;
    return CalcOutcome(
      values: <String, double>{
        'outputSpeed': outputSpeed,
        'speedFactor': speedFactor,
        'idealTorqueMultiplier': torqueMultiplier,
        'speedChangePct': speedChangePct,
      },
      warnings: <String>['Idealised: assumes no slip and no belt creep.'],
    );
  },
);
