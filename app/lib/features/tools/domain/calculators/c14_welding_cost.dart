import 'calculator_spec.dart';

/// C14 — Welding cost estimate from labour rate, deposition rate and
/// consumable price.
///
/// No currency conversion, no productivity tables: pure arithmetic on the
/// rates the user enters.
final CalculatorSpec c14WeldingCost = CalculatorSpec(
  id: 'c14-welding-cost',
  version: '1.0.0',
  title: 'Welding cost',
  category: 'Fabrication',
  description:
      'Labour and consumable cost of a weld run from its length, your '
      'deposition rate, labour rate and consumable price.',
  formulaText: 'hours = L / deposition_rate\n'
      'labour = hours × labour_rate\n'
      'consumables = L × consumable_per_length × price\n'
      'total = labour + consumables',
  assumptions: <String>[
    'All rates are yours — the app contains no standard productivity or price tables.',
    'One currency throughout; no conversion between currencies is performed.',
    'Consumable use is per unit length of weld (wire/electrode + gas share, however you account it).',
    'Setup, preheat, grinding, NDT and overhead are NOT included unless you fold them into your rates.',
  ],
  limitations: <String>[
    'Order-of-magnitude estimate: real quotes include joint preparation, fixtures, rework and inspection.',
    'Does not compute heat input or deposition efficiency.',
  ],
  sources: <String>[
    'Cost = time × rate + quantity × price, with time = length ÷ deposition rate. Arithmetic only.',
  ],
  diagram: 'weld',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'weldLength',
      label: 'Weld length',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Total run length. Must be greater than zero.',
      exampleValue: 10,
      exampleUnit: 'm',
    ),
    CalcInputSpec(
      key: 'depositionRate',
      label: 'Deposition rate',
      dimension: 'linearSpeed',
      units: <String>['m/h', 'm/min', 'mm/min', 'ft/min'],
      minValue: 0,
      hint: 'How fast you lay a run (length per time). Must be greater than zero.',
      exampleValue: 2,
      exampleUnit: 'm/h',
    ),
    CalcInputSpec(
      key: 'labourRate',
      label: 'Labour rate',
      dimension: 'currencyRate',
      units: <String>['C/h'],
      minValue: 0,
      hint: 'Your hourly cost (welder + machine). Must be greater than zero.',
      exampleValue: 30,
      exampleUnit: 'C/h',
    ),
    CalcInputSpec(
      key: 'consumablePrice',
      label: 'Consumable price',
      dimension: 'currencyRate',
      units: <String>['C/kg'],
      minValue: 0,
      hint: 'Price per kilogram of consumable. Must be greater than zero.',
      exampleValue: 20,
      exampleUnit: 'C/kg',
    ),
    CalcInputSpec(
      key: 'consumableUse',
      label: 'Consumable use',
      dimension: 'linearDensity',
      units: <String>['kg/m', 'lb/ft'],
      minValue: 0,
      hint: 'Consumable mass per metre of weld. Must be greater than zero.',
      exampleValue: 0.2,
      exampleUnit: 'kg/m',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'totalCost', label: 'Total cost', dimension: 'currency', units: <String>['C'], primary: true),
    CalcOutputSpec(key: 'labourCost', label: 'Labour cost', dimension: 'currency', units: <String>['C']),
    CalcOutputSpec(key: 'materialCost', label: 'Consumable cost', dimension: 'currency', units: <String>['C']),
    CalcOutputSpec(key: 'weldHours', label: 'Weld time', dimension: 'time', units: <String>['h', 'min', 's']),
    CalcOutputSpec(key: 'consumableMass', label: 'Consumable mass', dimension: 'mass', units: <String>['kg', 'g', 'lb']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: '10 m run, 2 m/h, 30 C/h, 20 C/kg, 0.2 kg/m',
      inputs: <String, double>{
        'weldLength': 10,
        'depositionRate': 0.0005555555555555556, // 2 m/h in m/s
        'labourRate': 30,
        'consumablePrice': 20,
        'consumableUse': 0.2,
      },
      expectedValues: <String, double>{
        'totalCost': 190,
        'labourCost': 150,
        'materialCost': 40,
        'weldHours': 18000, // seconds = 5 h
        'consumableMass': 2,
      },
      tolerance: 1e-9,
      note: 'Hours = 10 / 2 = 5 h = 18 000 s; labour = 5 × 30 = 150; consumables = '
          '10 × 0.2 × 20 = 40; total = 190. Deposition rate given in canonical m/s (2 m/h).',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Weld length must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['weldLength'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Deposition rate must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['depositionRate'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Labour rate must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['labourRate'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Consumable price must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['consumablePrice'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Consumable use must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['consumableUse'] ?? 0) > 0,
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double length = c['weldLength']!;
    final double rate = c['depositionRate']!; // m/s
    final double labourRate = c['labourRate']!;
    final double price = c['consumablePrice']!;
    final double use = c['consumableUse']!;
    assert(length > 0 && rate > 0 && labourRate > 0 && price > 0 && use > 0,
        'rates must be positive');
    final double seconds = length / rate;
    final double hours = seconds / 3600;
    final double labourCost = hours * labourRate;
    final double materialCost = length * use * price;
    return CalcOutcome(
      values: <String, double>{
        'totalCost': labourCost + materialCost,
        'labourCost': labourCost,
        'materialCost': materialCost,
        'weldHours': seconds,
        'consumableMass': length * use,
      },
      warnings: const <String>[
        'Estimate only: setup, preheat, grinding, inspection and overhead are not included.',
      ],
    );
  },
);
