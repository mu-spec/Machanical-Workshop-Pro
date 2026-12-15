import 'calculator_spec.dart';

/// C13 — Fits & tolerances from user-entered deviations.
///
/// Deliberately NO ISO tolerance tables: deviations are typed in by the
/// user (the "user-entered deviation mode" from the task). The calculator
/// does the arithmetic and classifies the resulting fit honestly.
final CalculatorSpec c13FitsTolerances = CalculatorSpec(
  id: 'c13-fits-tolerances',
  version: '1.0.0',
  title: 'Fits & tolerances',
  category: 'Tolerances',
  description:
      'Clearance/transition/interference classification from nominal size '
      'and the four limit deviations you enter — no built-in tolerance '
      'tables.',
  formulaText: 'c_max = hole_upper − shaft_lower\n'
      'c_min = hole_lower − shaft_upper\n'
      'hole band = hole_upper − hole_lower;  shaft band = shaft_upper − shaft_lower',
  assumptions: <String>[
    'All deviations are relative to the nominal size, signed: plus above nominal, minus below.',
    'Hole and shaft are a parallel, cylindrical pair at the same temperature (20 °C convention unless stated otherwise).',
    'The calculator does not verify that your deviations follow any standard — they are your data.',
  ],
  limitations: <String>[
    'No ISO system tables are embedded: nothing here is a standard tolerance grade.',
    'Geometric tolerances (form, orientation, runout) and surface finish are out of scope.',
  ],
  sources: <String>[
    'Fundamental fit arithmetic: clearance = hole size − shaft size, evaluated at both limit pairs.',
    'Fit classification: clearance everywhere → clearance fit; overlap → transition; interference everywhere → interference fit.',
  ],
  diagram: 'fit',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'nominalSize',
      label: 'Nominal size',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Reference size the deviations are applied to. Must be greater than zero.',
      exampleValue: 30,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'holeUpperDev',
      label: 'Hole upper deviation',
      dimension: 'length',
      units: <String>['mm', 'µm', 'in'],
      hint: 'Signed: above nominal = positive. Example: 0.030 mm.',
      exampleValue: 0.02,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'holeLowerDev',
      label: 'Hole lower deviation',
      dimension: 'length',
      units: <String>['mm', 'µm', 'in'],
      hint: 'Signed. Must be ≤ the upper deviation.',
      exampleValue: 0.005,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'shaftUpperDev',
      label: 'Shaft upper deviation',
      dimension: 'length',
      units: <String>['mm', 'µm', 'in'],
      hint: 'Signed. Example: 0.003 mm.',
      exampleValue: 0.003,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'shaftLowerDev',
      label: 'Shaft lower deviation',
      dimension: 'length',
      units: <String>['mm', 'µm', 'in'],
      hint: 'Signed. Must be ≤ the upper deviation.',
      exampleValue: 0,
      exampleUnit: 'mm',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'clearanceMax', label: 'Max clearance', dimension: 'length', units: <String>['mm', 'µm', 'in'], primary: true),
    CalcOutputSpec(key: 'clearanceMin', label: 'Min clearance', dimension: 'length', units: <String>['mm', 'µm', 'in'], primary: true),
    CalcOutputSpec(key: 'holeTolerance', label: 'Hole tolerance band', dimension: 'length', units: <String>['mm', 'µm', 'in']),
    CalcOutputSpec(key: 'shaftTolerance', label: 'Shaft tolerance band', dimension: 'length', units: <String>['mm', 'µm', 'in']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'Clearance fit: hole +20/+5, shaft +3/0 µm',
      inputs: <String, double>{
        'nominalSize': 0.03,
        'holeUpperDev': 0.00002,
        'holeLowerDev': 0.000005,
        'shaftUpperDev': 0.000003,
        'shaftLowerDev': 0,
      },
      expectedValues: <String, double>{
        'clearanceMax': 0.00002,
        'clearanceMin': 0.000002,
        'holeTolerance': 0.000015,
        'shaftTolerance': 0.000003,
      },
      tolerance: 1e-12,
      note: 'c_max = 20 − 0 = 20 µm; c_min = 5 − 3 = 2 µm — both positive: clearance fit.',
    ),
    CalcFixture(
      name: 'Transition fit: hole +30/+5, shaft +8/+2 µm',
      inputs: <String, double>{
        'nominalSize': 0.03,
        'holeUpperDev': 0.00003,
        'holeLowerDev': 0.000005,
        'shaftUpperDev': 0.000008,
        'shaftLowerDev': 0.000002,
      },
      expectedValues: <String, double>{
        'clearanceMax': 0.000028,
        'clearanceMin': -0.000003,
        'holeTolerance': 0.000025,
        'shaftTolerance': 0.000006,
      },
      tolerance: 1e-12,
      note: 'c_max = 30 − 2 = 28 µm, c_min = 5 − 8 = −3 µm — signs differ: transition fit.',
    ),
    CalcFixture(
      name: 'Interference fit: hole 0/−21, shaft +48/+35 µm',
      inputs: <String, double>{
        'nominalSize': 0.03,
        'holeUpperDev': 0,
        'holeLowerDev': -0.000021,
        'shaftUpperDev': 0.000048,
        'shaftLowerDev': 0.000035,
      },
      expectedValues: <String, double>{
        'clearanceMax': -0.000035,
        'clearanceMin': -0.000069,
        'holeTolerance': 0.000021,
        'shaftTolerance': 0.000013,
      },
      tolerance: 1e-12,
      note: 'c_max = 0 − 35 = −35 µm; c_min = −21 − 48 = −69 µm — both negative: interference fit.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Nominal size must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['nominalSize'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Hole lower deviation must not exceed the hole upper deviation.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final double? hi = c['holeUpperDev'];
        final double? lo = c['holeLowerDev'];
        if (hi == null || lo == null) return true;
        return lo <= hi;
      },
    ),
    CrossFieldCheck(
      message: 'Shaft lower deviation must not exceed the shaft upper deviation.',
      ok: (Map<String, double> c, Map<String, String> s) {
        final double? hi = c['shaftUpperDev'];
        final double? lo = c['shaftLowerDev'];
        if (hi == null || lo == null) return true;
        return lo <= hi;
      },
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double holeUpper = c['holeUpperDev']!;
    final double holeLower = c['holeLowerDev']!;
    final double shaftUpper = c['shaftUpperDev']!;
    final double shaftLower = c['shaftLowerDev']!;
    assert(holeLower <= holeUpper && shaftLower <= shaftUpper, 'deviation order violated');
    final double clearanceMax = holeUpper - shaftLower;
    final double clearanceMin = holeLower - shaftUpper;
    final String fitType;
    if (clearanceMin > 0) {
      fitType = 'Clearance fit: positive clearance in the whole tolerance field.';
    } else if (clearanceMax < 0) {
      fitType = 'Interference fit: negative clearance (metal overlap) in the whole field.';
    } else {
      fitType = 'Transition fit: the field spans both clearance and interference.';
    }
    return CalcOutcome(
      values: <String, double>{
        'clearanceMax': clearanceMax,
        'clearanceMin': clearanceMin,
        'holeTolerance': holeUpper - holeLower,
        'shaftTolerance': shaftUpper - shaftLower,
      },
      notes: <String>[fitType],
      warnings: const <String>[
        'Deviations are user-entered: this is arithmetic, not a standard tolerance lookup.',
      ],
    );
  },
);
