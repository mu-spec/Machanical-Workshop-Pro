import 'calculator_spec.dart';

/// C02 — Torque ↔ power at a given shaft speed.
///
/// Reverse mode included; the efficiency input (optional) reduces the
/// derived quantity only, and is stated as an assumption wherever it is
/// applied.
final CalculatorSpec c02TorquePower = CalculatorSpec(
  id: 'c02-torque-power',
  version: '1.0.0',
  title: 'Torque & power',
  category: 'Drives',
  description:
      'Convert between torque, rotational speed and shaft power — either '
      'direction, with an optional efficiency factor.',
  formulaText: 'P = T × ω   and   T = P / ω   (ω = 2π·n/60);  with efficiency η: the '
      'derived quantity is multiplied by η',
  assumptions: <String>[
    'Torque and speed are steady values on the same shaft (no ripple, no transient).',
    'ω is the angular speed in rad/s: 1500 RPM = 157.08 rad/s exactly by 2π/60.',
    'When efficiency is entered it applies once, to the derived quantity only.',
  ],
  limitations: <String>[
    'Power is mechanical shaft power; electrical motor ratings include their own losses and must not be mixed in blindly.',
    'Does not model torque curves, overload margin or service factors.',
  ],
  sources: <String>[
    'Definition of mechanical power: P = T·ω (watts, newton-metres, radians per second).',
    '1 hp = 745.699872 W exactly (mechanical horsepower, 550 ft·lbf/s).',
  ],
  diagram: 'shaft',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'mode',
      label: 'Calculate',
      dimension: 'dimensionless',
      units: <String>['1'],
      selectOptions: <String>['Torque → power', 'Power → torque'],
      hint: 'Pick which quantity you know.',
    ),
    CalcInputSpec(
      key: 'torque',
      label: 'Torque',
      dimension: 'torque',
      units: <String>['N·m', 'kgf·m', 'lbf·ft'],
      minValue: 0,
      required: false,
      hint: 'Required in forward (torque → power) mode.',
      exampleValue: 100,
      exampleUnit: 'N·m',
    ),
    CalcInputSpec(
      key: 'power',
      label: 'Power',
      dimension: 'power',
      units: <String>['kW', 'W', 'hp'],
      minValue: 0,
      required: false,
      hint: 'Required in reverse (power → torque) mode.',
      exampleValue: 10,
      exampleUnit: 'kW',
    ),
    CalcInputSpec(
      key: 'speed',
      label: 'Shaft speed',
      dimension: 'rotationalSpeed',
      units: <String>['RPM', 'rad/s', 'Hz'],
      minValue: 0,
      exampleValue: 1500,
      exampleUnit: 'RPM',
    ),
    CalcInputSpec(
      key: 'efficiency',
      label: 'Efficiency (optional)',
      dimension: 'dimensionless',
      units: <String>['1'],
      minValue: 0,
      maxValue: 1,
      required: false,
      hint: 'Fraction 0–1 applied to the derived quantity. Leave empty for ideal.',
      exampleValue: 0.9,
      exampleUnit: '1',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'power', label: 'Power', dimension: 'power', units: <String>['kW', 'W', 'hp'], primary: true),
    CalcOutputSpec(key: 'torque', label: 'Torque', dimension: 'torque', units: <String>['N·m', 'kgf·m', 'lbf·ft'], primary: true),
    CalcOutputSpec(key: 'angularSpeed', label: 'Angular speed', dimension: 'rotationalSpeed', units: <String>['rad/s', 'RPM']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '100 N·m at 1500 RPM → power',
      inputs: <String, double>{'torque': 100, 'speed': 157.07963267948966},
      selects: <String, String>{'mode': 'Torque → power'},
      expectedValues: <String, double>{'power': 15707.963267948966, 'torque': 100, 'angularSpeed': 157.07963267948966},
      tolerance: 1e-12,
      note: 'P = 100 × (1500 × 2π/60) = 15 707.963… W. Forward mode, no efficiency.',
    ),
    CalcFixture(
      name: '10 kW at 1500 RPM → torque',
      inputs: <String, double>{'power': 10000, 'speed': 157.07963267948966},
      selects: <String, String>{'mode': 'Power → torque'},
      expectedValues: <String, double>{'power': 10000, 'torque': 63.66197723675813, 'angularSpeed': 157.07963267948966},
      tolerance: 1e-12,
      note: 'T = 10 000 / 157.0796… = 63.661977… N·m. Reverse mode, no efficiency.',
    ),
    CalcFixture(
      name: '100 N·m at 1500 RPM with η = 0.9',
      inputs: <String, double>{'torque': 100, 'speed': 157.07963267948966, 'efficiency': 0.9},
      selects: <String, String>{'mode': 'Torque → power'},
      expectedValues: <String, double>{'power': 14137.16694115407, 'torque': 100, 'angularSpeed': 157.07963267948966},
      tolerance: 1e-12,
      note: '15 707.963… × 0.9 = 14 137.167… W — efficiency applied to the derived quantity only.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Enter a shaft speed greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['speed'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Forward mode needs a torque value.',
      ok: (Map<String, double> c, Map<String, String> s) =>
          (s['mode'] ?? 'Torque → power') != 'Torque → power' || c.containsKey('torque'),
    ),
    CrossFieldCheck(
      message: 'Reverse mode needs a power value.',
      ok: (Map<String, double> c, Map<String, String> s) =>
          (s['mode'] ?? 'Torque → power') != 'Power → torque' || c.containsKey('power'),
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final String mode = s['mode'] ?? 'Torque → power';
    final double speed = c['speed']!;
    assert(speed > 0, 'speed must be positive');
    final double? efficiency = c['efficiency'];
    final double eta = efficiency ?? 1.0;
    assert(eta >= 0 && eta <= 1, 'efficiency must be within 0–1');
    if (mode == 'Power → torque') {
      final double power = c['power']!;
      final double torque = power * eta / speed;
      return CalcOutcome(
        values: <String, double>{'power': power, 'torque': torque, 'angularSpeed': speed},
        warnings: efficiency == null
            ? <String>['Ideal conversion: no losses included.']
            : <String>['Efficiency applied to the derived torque.'],
      );
    }
    final double torque = c['torque']!;
    final double power = torque * speed * eta;
    return CalcOutcome(
      values: <String, double>{'power': power, 'torque': torque, 'angularSpeed': speed},
      warnings: efficiency == null
          ? <String>['Ideal conversion: no losses included.']
          : <String>['Efficiency applied to the derived power.'],
    );
  },
);
