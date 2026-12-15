import 'dart:math' as math;

import 'calculator_spec.dart';

/// C04 — Open and crossed belt length between two parallel pulleys.
///
/// Wrap angles are derived from the same tangent construction as the
/// length: open — π ± 2·asin((D − d)/2C); crossed — π + 2·asin((D + d)/2C)
/// on both pulleys (equal wrap on each).
final CalculatorSpec c04BeltLength = CalculatorSpec(
  id: 'c04-belt-length',
  version: '1.0.0',
  title: 'Belt length',
  category: 'Drives',
  description:
      'Centre-distance belt length for an open or crossed flat/V belt '
      'between two parallel pulleys, with wrap angles for both sheaves.',
  formulaText: 'open:    L = 2C + (π/2)(D + d) + (D − d)² / (4C)\n'
      'crossed: L = 2C + (π/2)(D + d) − (D − d)² / (4C)',
  assumptions: <String>[
    'Pulleys are parallel and rigid; the belt is inextensible (no elastic stretch).',
    'D and d are the diameters the belt actually runs on (pitch diameters for V-belts).',
    'Centre distance C must exceed (D + d)/2 — otherwise the belt cannot reach.',
    'Length excludes laced joints, splice allowance and tensioner take-up travel.',
  ],
  limitations: <String>[
    'Geometric length only: it does not select a catalogued belt size.',
    'Wrap angles are geometric; minimum recommended wrap and idler positions are not evaluated.',
  ],
  sources: <String>[
    'Standard open/crossed belt geometry: tangent-plus-arc construction between two circles — the (D ∓ d)²/4C term is the tangent-length correction.',
  ],
  diagram: 'belt',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'arrangement',
      label: 'Arrangement',
      dimension: 'dimensionless',
      units: <String>['1'],
      selectOptions: <String>['Open belt', 'Crossed belt'],
      hint: 'A crossed belt reverses the driven shaft direction.',
    ),
    CalcInputSpec(
      key: 'driverDiameter',
      label: 'Driver diameter (D)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 200,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'drivenDiameter',
      label: 'Driven diameter (d)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 100,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'centreDistance',
      label: 'Centre distance (C)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must exceed half the sum of the diameters.',
      exampleValue: 300,
      exampleUnit: 'mm',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'beltLength', label: 'Belt length', dimension: 'length', units: <String>['mm', 'cm', 'm', 'in'], primary: true),
    CalcOutputSpec(key: 'arcWrapDriver', label: 'Wrap angle, driver', dimension: 'angle', units: <String>['°', 'rad']),
    CalcOutputSpec(key: 'arcWrapDriven', label: 'Wrap angle, driven', dimension: 'angle', units: <String>['°', 'rad']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'Open belt: D=200, d=100, C=300 mm',
      inputs: <String, double>{'driverDiameter': 0.2, 'drivenDiameter': 0.1, 'centreDistance': 0.3},
      selects: <String, String>{'arrangement': 'Open belt'},
      expectedValues: <String, double>{
        'beltLength': 1.0795722313718024,
        'arcWrapDriver': 3.4764888120291717,
        'arcWrapDriven': 2.8066964951504145,
      },
      tolerance: 1e-9,
      note: 'L = 0.6 + (π/2)(0.3) + 0.01/1.2 = 1.0795722… m; wraps π ± 2·asin(0.1/0.6). '
          'The two wraps sum to 2π (open-belt identity).',
    ),
    CalcFixture(
      name: 'Crossed belt: D=200, d=100, C=300 mm',
      inputs: <String, double>{'driverDiameter': 0.2, 'drivenDiameter': 0.1, 'centreDistance': 0.3},
      selects: <String, String>{'arrangement': 'Crossed belt'},
      expectedValues: <String, double>{
        'beltLength': 1.0629055647051358,
        'arcWrapDriver': 4.188790204786391,
        'arcWrapDriven': 4.188790204786391,
      },
      tolerance: 1e-9,
      note: 'L = 0.6 + (π/2)(0.3) − 0.01/1.2 = 1.0629055… m; both wraps = '
          'π + 2·asin(0.3/0.6) = π + π/3 = 4π/3 (equal on both pulleys).',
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
    CrossFieldCheck(
      message: 'Centre distance must exceed half the sum of the diameters.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final double? D = c['driverDiameter'];
        final double? d = c['drivenDiameter'];
        final double? C = c['centreDistance'];
        if (D == null || d == null || C == null || D <= 0 || d <= 0) return true;
        return C > (D + d) / 2;
      },
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final String arrangement = s['arrangement'] ?? 'Open belt';
    final double D = c['driverDiameter']!;
    final double d = c['drivenDiameter']!;
    final double C = c['centreDistance']!;
    assert(D > 0 && d > 0 && C > (D + d) / 2, 'invalid belt geometry');
    final bool crossed = arrangement == 'Crossed belt';
    final double correction = (D - d) * (D - d) / (4 * C);
    final double length =
        2 * C + (math.pi / 2) * (D + d) + (crossed ? -correction : correction);
    final double wrapDriver;
    final double wrapDriven;
    if (crossed) {
      final double beta = math.asin((D + d) / (2 * C));
      wrapDriver = math.pi + 2 * beta;
      wrapDriven = math.pi + 2 * beta;
    } else {
      final double alpha = math.asin((D - d) / (2 * C));
      // The larger sheave (driver here, D ≥ d is not required — wrap follows
      // the diameter) gets the larger arc: π + 2α on the bigger circle.
      final bool driverIsBigger = D >= d;
      wrapDriver = driverIsBigger ? math.pi + 2 * alpha : math.pi - 2 * alpha;
      wrapDriven = driverIsBigger ? math.pi - 2 * alpha : math.pi + 2 * alpha;
    }
    return CalcOutcome(
      values: <String, double>{
        'beltLength': length,
        'arcWrapDriver': wrapDriver,
        'arcWrapDriven': wrapDriven,
      },
      warnings: const <String>[
        'Geometric length only: excludes joint/splice allowance and take-up travel.',
      ],
    );
  },
);
