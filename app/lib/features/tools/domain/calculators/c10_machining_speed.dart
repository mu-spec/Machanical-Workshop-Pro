import 'dart:math' as math;

import 'calculator_spec.dart';

/// C10 — Machining speed & feed: spindle speed from surface speed (or the
/// reverse), plus table feed from feed-per-revolution.
final CalculatorSpec c10MachiningSpeed = CalculatorSpec(
  id: 'c10-machining-speed',
  version: '1.0.0',
  title: 'Machining speed & feed',
  category: 'Machining',
  description:
      'Spindle speed from cutting speed and diameter, or cutting speed '
      'from spindle speed, with table feed from feed-per-revolution.',
  formulaText: 'N = v / (π · D)   [rev/s];  ω = 2πN = 2v / D;  '
      'v_table = f · N',
  assumptions: <String>[
    'D is the actual cutting diameter (tool diameter for drilling, work diameter for turning).',
    'No chip-load, tool-life or power constraints are evaluated — this is kinematics only.',
    'Speed and feed are steady-state commanded values.',
  ],
  limitations: <String>[
    'Does not recommend speeds: no material-specific cutting data tables are included.',
    'RPM shown may exceed the machine’s spindle range — check your machine.',
  ],
  sources: <String>[
    'Cutting-speed definition: v = π·D·N (surface speed equals circumference × rotational speed).',
  ],
  diagram: 'machining',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'mode',
      label: 'Calculate',
      dimension: 'dimensionless',
      units: <String>['1'],
      selectOptions: <String>['Spindle speed from surface speed', 'Surface speed from spindle speed'],
      hint: 'Pick which direction to convert.',
    ),
    CalcInputSpec(
      key: 'diameter',
      label: 'Cutting diameter (D)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 20,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'surfaceSpeed',
      label: 'Surface speed (v)',
      dimension: 'linearSpeed',
      units: <String>['m/min', 'mm/min', 'm/s', 'm/h', 'km/h', 'ft/min'],
      minValue: 0,
      required: false,
      hint: 'Required in forward mode.',
      exampleValue: 100,
      exampleUnit: 'm/min',
    ),
    CalcInputSpec(
      key: 'spindleSpeed',
      label: 'Spindle speed (N)',
      dimension: 'rotationalSpeed',
      units: <String>['RPM', 'rad/s', 'Hz'],
      minValue: 0,
      required: false,
      hint: 'Required in reverse mode.',
      exampleValue: 1592,
      exampleUnit: 'RPM',
    ),
    CalcInputSpec(
      key: 'feedPerRevolution',
      label: 'Feed per revolution (f)',
      dimension: 'length',
      units: <String>['mm', 'µm', 'cm', 'm', 'in'],
      minValue: 0,
      required: false,
      hint: 'Optional. When entered, table feed is also calculated.',
      exampleValue: 0.1,
      exampleUnit: 'mm',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'spindleSpeed', label: 'Spindle speed (N)', dimension: 'rotationalSpeed', units: <String>['RPM', 'rad/s', 'Hz'], primary: true),
    CalcOutputSpec(key: 'surfaceSpeed', label: 'Surface speed (v)', dimension: 'linearSpeed', units: <String>['m/min', 'mm/min', 'm/s', 'ft/min'], primary: true),
    CalcOutputSpec(key: 'feedPerMinute', label: 'Table feed', dimension: 'linearSpeed', units: <String>['mm/min', 'm/min', 'm/s', 'ft/min']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'Ø20 mm at 100 m/min, f = 0.1 mm/rev',
      inputs: <String, double>{
        'diameter': 0.02,
        'surfaceSpeed': 1.6666666666666667,
        'feedPerRevolution': 0.0001,
      },
      selects: <String, String>{'mode': 'Spindle speed from surface speed'},
      expectedValues: <String, double>{
        'spindleSpeed': 166.66666666666666,
        'surfaceSpeed': 1.6666666666666667,
        'feedPerMinute': 0.0026525823848649224,
      },
      tolerance: 1e-9,
      note: 'N = 100 m/min / (π × 0.02 m) = 1591.55 RPM = 166.667 rad/s; '
          'table feed = 0.1 mm × 1591.55 /min = 159.15 mm/min = 0.0026526 m/s.',
    ),
    CalcFixture(
      name: 'Ø20 mm at 166.667 rad/s → surface speed',
      inputs: <String, double>{'diameter': 0.02, 'spindleSpeed': 166.66666666666666},
      selects: <String, String>{'mode': 'Surface speed from spindle speed'},
      expectedValues: <String, double>{
        'surfaceSpeed': 1.6666666666666667,
        'spindleSpeed': 166.66666666666666,
      },
      tolerance: 1e-9,
      note: 'v = ω·D/2 = 166.667 × 0.01 = 1.66667 m/s = 100 m/min (round trip).',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Cutting diameter must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['diameter'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Forward mode needs a surface speed value.',
      ok: (Map<String, double> c, Map<String, String> s) =>
          (s['mode'] ?? 'Spindle speed from surface speed') != 'Spindle speed from surface speed' ||
          c.containsKey('surfaceSpeed'),
    ),
    CrossFieldCheck(
      message: 'Reverse mode needs a spindle speed value.',
      ok: (Map<String, double> c, Map<String, String> s) =>
          (s['mode'] ?? 'Spindle speed from surface speed') != 'Surface speed from spindle speed' ||
          c.containsKey('spindleSpeed'),
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final String mode = s['mode'] ?? 'Spindle speed from surface speed';
    final double diameter = c['diameter']!;
    assert(diameter > 0, 'diameter must be positive');
    final double? feedPerRev = c['feedPerRevolution'];
    double spindleSpeed;
    double surfaceSpeed;
    if (mode == 'Surface speed from spindle speed') {
      spindleSpeed = c['spindleSpeed']!;
      surfaceSpeed = spindleSpeed * diameter / 2;
    } else {
      surfaceSpeed = c['surfaceSpeed']!;
      spindleSpeed = 2 * surfaceSpeed / diameter; // rad/s
    }
    final double feedPerMinute = feedPerRev == null
        ? 0
        : feedPerRev * spindleSpeed / (2 * math.pi); // m/s (feed per rev × rev/s)
    return CalcOutcome(
      values: <String, double>{
        'spindleSpeed': spindleSpeed,
        'surfaceSpeed': surfaceSpeed,
        'feedPerMinute': feedPerMinute,
      },
      warnings: feedPerRev == null
          ? const <String>['Kinematics only: no tool-life or power limits are checked.']
          : const <String>['Kinematics only: no tool-life or power limits are checked.'],
    );
  },
);
