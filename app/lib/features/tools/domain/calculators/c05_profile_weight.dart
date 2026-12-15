import 'calculator_spec.dart';

/// C05 — Steel/profile weight from section × length × density.
final CalculatorSpec c05ProfileWeight = CalculatorSpec(
  id: 'c05-profile-weight',
  version: '1.0.0',
  title: 'Steel / profile weight',
  category: 'Materials & structure',
  description:
      'Mass of a plate, bar, extrusion or custom-section length from its '
      'cross-section, length and material density.',
  formulaText: 'A = area (or width × height);  V = A × L;  m = ρ × V',
  assumptions: <String>[
    'Constant cross-section along the whole length (no taper, no holes, no weld buildup).',
    'Density is uniform and entered by the user — the calculator does not assume a material.',
    'Mass is of the solid section only; coatings, paint and attachments are not included.',
  ],
  limitations: <String>[
    'Does not subtract cut-outs, bolt holes or copes.',
    'Section-property tables (I, Z, r) are not included — weight only.',
  ],
  sources: <String>[
    'Mass = density × volume, with volume = cross-sectional area × length for a prismatic body.',
  ],
  diagram: 'profile',
  inputs: <CalcInputSpec>[
    CalcInputSpec(
      key: 'length',
      label: 'Length',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      hint: 'Must be greater than zero.',
      exampleValue: 1000,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'crossSectionArea',
      label: 'Cross-section area (optional)',
      dimension: 'area',
      units: <String>['mm²', 'cm²', 'm²', 'in²'],
      minValue: 0,
      required: false,
      hint: 'Use this for channels, angles or custom sections — otherwise enter width and height.',
      exampleValue: 1000,
      exampleUnit: 'mm²',
    ),
    CalcInputSpec(
      key: 'width',
      label: 'Width (optional)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      required: false,
      hint: 'Rectangular sections: width and height both required.',
      exampleValue: 100,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'height',
      label: 'Height (optional)',
      dimension: 'length',
      units: <String>['mm', 'cm', 'm', 'in'],
      minValue: 0,
      required: false,
      hint: 'Rectangular sections: width and height both required.',
      exampleValue: 10,
      exampleUnit: 'mm',
    ),
    CalcInputSpec(
      key: 'density',
      label: 'Density',
      dimension: 'density',
      units: <String>['kg/m³', 'g/cm³', 'lb/ft³', 'lb/in³'],
      minValue: 0,
      hint: 'Must be greater than zero — check the materials library for your grade.',
      exampleValue: 7850,
      exampleUnit: 'kg/m³',
    ),
  ],
  outputs: <CalcOutputSpec>[
    CalcOutputSpec(key: 'mass', label: 'Mass', dimension: 'mass', units: <String>['kg', 'g', 'lb', 'oz'], primary: true),
    CalcOutputSpec(key: 'volume', label: 'Volume', dimension: 'volume', units: <String>['m³', 'L', 'cm³', 'in³']),
    CalcOutputSpec(key: 'area', label: 'Cross-section area', dimension: 'area', units: <String>['mm²', 'cm²', 'm²', 'in²']),
  ],
  fixtures: <CalcFixture>[
    CalcFixture(
      name: 'Plate 1000 × 100 × 10 mm, steel 7850 kg/m³',
      inputs: <String, double>{'length': 1.0, 'width': 0.1, 'height': 0.01, 'density': 7850},
      expectedValues: <String, double>{
        'mass': 7.85,
        'volume': 0.001,
        'area': 0.001,
      },
      tolerance: 1e-12,
      note: 'V = 1 × 0.1 × 0.01 = 0.001 m³; m = 7850 × 0.001 = 7.85 kg. Independent check.',
    ),
    CalcFixture(
      name: 'Custom section 1000 mm² × 2 m, steel',
      inputs: <String, double>{'length': 2.0, 'crossSectionArea': 0.001, 'density': 7850},
      expectedValues: <String, double>{
        'mass': 15.7,
        'volume': 0.002,
        'area': 0.001,
      },
      tolerance: 1e-12,
      note: 'Area-first path: V = 0.001 × 2 = 0.002 m³; m = 15.7 kg.',
    ),
  ],
  crossFieldChecks: <CrossFieldCheck>[
    CrossFieldCheck(
      message: 'Length must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['length'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Density must be greater than zero.',
      ok: (Map<String, double> c, Map<String, String> s) => (c['density'] ?? 0) > 0,
    ),
    CrossFieldCheck(
      message: 'Enter a cross-section area, or both width and height.',
      ok: (Map<String, double> c, Map<String, String> s) {
        if (c.containsKey('crossSectionArea')) return true;
        return c.containsKey('width') && c.containsKey('height');
      },
    ),
  ],
  compute: (Map<String, double> c, Map<String, String> s) {
    final double length = c['length']!;
    final double density = c['density']!;
    final double area;
    if (c.containsKey('crossSectionArea')) {
      area = c['crossSectionArea']!;
      assert(area > 0, 'area must be positive');
    } else {
      final double width = c['width']!;
      final double height = c['height']!;
      assert(width > 0 && height > 0, 'width and height must be positive');
      area = width * height;
    }
    assert(length > 0 && density > 0, 'length and density must be positive');
    final double volume = area * length;
    final double mass = density * volume;
    return CalcOutcome(
      values: <String, double>{'mass': mass, 'volume': volume, 'area': area},
      warnings: const <String>[
        'Solid section only: holes, cut-outs and coatings are not deducted.',
      ],
    );
  },
);
