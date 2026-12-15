import 'calculator_spec.dart';

/// C12 — Hydraulic pump power from flow and head.
final CalculatorSpec c12PumpPower = CalculatorSpec(
  id: 'c12-pump-power',
  version: '1.0.0',
  title: 'Pump flow & head power',
  category: 'Thermal & fluids',
  description:
      'Hydraulic (water) power delivered by a pump from volume flow rate, '
      'total head and fluid density.',
  formulaText: 'P = ρ · g · Q · H',
  assumptions: <String>[
    'Total head H includes elevation, pressure and velocity head as the user measured/derived it.',
    'Steady, incompressible flow; Q is at the pump duty point.',
    'g = 9.80665 m/s² (standard gravity) unless overridden.',
    'This is the power imparted to the fluid — shaft power needs pump efficiency, which is not included.',
  ],
  limitations: <String>[
    'Hydraulic power only: motor/driver losses and pump efficiency are excluded.',
    'NPSH, cavitation and system curves are not evaluated.',
  ],
  sources: <String>[
    'Hydraulic power: P = ρ·g·Q·H (SI: kg/m³ × m/s² × m³/s × m = W).',
    'Standard gravity g = 9.80665 m/s² (CGPM definition).',
  ],
  diagram: 'pump',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'flowRate',
      label: 'Volume flow (Q)',
      dimension: 'flowRate',
      units: <String>['L/min', 'm³/h', 'L/s', 'gal/min'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 600,
      exampleUnit: 'L/min',
    ),
    CalcInputSpec(
      key: 'head',
      label: 'Total head (H)',
      dimension: 'length',
      units: <String>['m', 'cm', 'mm', 'ft'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 10,
      exampleUnit: 'm',
    ),
    CalcInputSpec(
      key: 'fluidDensity',
      label: 'Fluid density (ρ)',
      dimension: 'density',
      units: <String>['kg/m³', 'g/cm³', 'lb/ft³'],
      minValue: 0,
      hint: 'Water ≈ 1000 kg/m³. Must be greater than zero.',
      exampleValue: 1000,
      exampleUnit: 'kg/m³',
    ),
    CalcInputSpec(
      key: 'gravity',
      label: 'Gravity (g, optional)',
      dimension: 'acceleration',
      units: <String>['m/s²', 'ft/s²'],
      minValue: 0,
      required: false,
      hint: 'Defaults to standard gravity 9.80665 m/s².',
      exampleValue: 9.80665,
      exampleUnit: 'm/s²',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'hydraulicPower', label: 'Hydraulic power', dimension: 'power', units: <String>['W', 'kW', 'hp'], primary: true),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '10 L/s at 10 m head, water',
      inputs: <String, double>{'flowRate': 0.01, 'head': 10, 'fluidDensity': 1000, 'gravity': 9.80665},
      expectedValues: <String, double>{
        'hydraulicPower': 980.6650000000001,
      },
      tolerance: 1e-9,
      note: 'P = 1000 × 9.80665 × 0.01 × 10 = 980.665 W. Independent check.',
    ),
    CalcFixture(
      name: 'Default gravity when omitted',
      inputs: <String, double>{'flowRate': 0.01, 'head': 10, 'fluidDensity': 1000},
      expectedValues: <String, double>{'hydraulicPower': 980.6650000000001},
      tolerance: 1e-9,
      note: 'Absent gravity input must fall back to 9.80665 m/s² — same result as the explicit case.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Flow rate must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['flowRate'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Head must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['head'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Fluid density must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['fluidDensity'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double Q = c['flowRate']!;
    final double H = c['head']!;
    final double rho = c['fluidDensity']!;
    final double g = c['gravity'] ?? 9.80665;
    assert(Q > 0 && H > 0 && rho > 0 && g > 0, 'inputs must be positive');
    final double power = rho * g * Q * H;
    return CalcOutcome(
      values: <String, double>{'hydraulicPower': power},
      warnings: const <String>[
        'Hydraulic power to the fluid only — divide by pump efficiency for shaft power.',
      ],
    );
  },
);
