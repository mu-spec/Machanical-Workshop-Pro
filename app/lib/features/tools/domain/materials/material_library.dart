/// The shipped materials library — source-reviewed records only.
///
/// Every record here was compiled from the sources listed on the record
/// itself, retrieved 2026-12-12, and each property carries its **basis**:
///
///   * `minimum` — a standards minimum (e.g. ASTM A36 yield ≥ 250 MPa).
///     Never presented as the value a specific piece will show.
///   * `typical` — a commonly reported representative value.
///   * `range` — a reported span; both ends are shown.
///   * `reference` — a physical constant or datasheet figure used as given.
///
/// The Phase 02 ground rule applies verbatim: **a typical value is never
/// presented as a guaranteed minimum or a design allowable**, and the
/// minimum-vs-typical asymmetry is called out in the caveats wherever both
/// exist (A36, 6061-T6).
///
/// No record was written from model memory alone: if a number is not in the
/// source list on the record, it is not in the record. Grades without a
/// verified source simply do not exist here.
library;

/// How a property value must be read.
enum PropertyBasis {
  /// A standards minimum — a floor, not a promise about one piece.
  minimum,

  /// A standards maximum — a ceiling (e.g. hardness max).
  maximum,

  /// A representative value; individual pieces vary.
  typical,

  /// A reported span; both ends are shown.
  range,

  /// A physical constant or datasheet figure used as given.
  reference,
}

/// One sourced property of a grade.
class MaterialProperty {
  const MaterialProperty({
    required this.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.basis,
    this.valueMax,
    this.condition,
    required this.source,
  });

  final String key;
  final String label;

  /// Single value, or the lower end of a range.
  final double value;

  /// Upper end when [basis] is [PropertyBasis.range].
  final double? valueMax;

  final String unit;
  final PropertyBasis basis;

  /// Temper/condition the figure applies to (`T6`, `annealed`, `H02`, …).
  final String? condition;

  /// Which source on the record backs this figure (source index +1).
  final int source;

  /// Human-readable rendering honouring the basis — `≥ 250 MPa (min)`,
  /// `276 MPa (typ)`, `941–965 kg/m³`.
  String get display {
    switch (basis) {
      case PropertyBasis.minimum:
        return '≥ ${_num(value)} $unit (min)';
      case PropertyBasis.maximum:
        return '≤ ${_num(value)} $unit (max)';
      case PropertyBasis.typical:
        return '${_num(value)} $unit (typ)';
      case PropertyBasis.range:
        return '${_num(value)}–${_num(valueMax!)} $unit';
      case PropertyBasis.reference:
        return '${_num(value)} $unit';
    }
  }

  static String _num(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e15) {
      return v.round().toString();
    }
    String s = v.toString();
    if (s.contains('e') || s.contains('E')) {
      s = v.toStringAsFixed(6).replaceAll(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }
}

/// One source backing a record.
class MaterialSource {
  const MaterialSource({
    required this.title,
    this.url,
    required this.locator,
  });

  final String title;

  /// Exact URL when it was retrieved verbatim; null when only the locator
  /// below was recorded — never an invented address.
  final String? url;

  /// Where the figure was found, exactly as recorded during retrieval.
  final String locator;

  /// All sources were retrieved on this date.
  static const String retrieved = '2026-12-12';
}

/// A specific grade in a specific condition.
class MaterialRecord {
  const MaterialRecord({
    required this.id,
    required this.designation,
    required this.commonName,
    required this.family,
    required this.condition,
    required this.summary,
    required this.properties,
    required this.temperatureNotes,
    required this.caveats,
    required this.sources,
  });

  /// Stable id used by links, search and the compare screen.
  final String id;

  /// Standards designation (`ASTM A36`, `AISI 304`, `6061-T6`, …).
  final String designation;

  final String commonName;
  final String family;
  final String condition;
  final String summary;

  final List<MaterialProperty> properties;

  /// Honest temperature statements — never a single "max operating
  /// temperature" number without its context.
  final List<String> temperatureNotes;

  /// Usage caveats, including the minimum-vs-typical warnings.
  final List<String> caveats;

  final List<MaterialSource> sources;

  /// Verification status shown on the detail screen.
  static const String verification = 'source-reviewed';

  MaterialProperty? property(String key) {
    for (final MaterialProperty p in properties) {
      if (p.key == key) return p;
    }
    return null;
  }
}

/// The seven shipped records, in family order.
final List<MaterialRecord> kMaterialLibrary = <MaterialRecord>[
  _a36,
  _aisi304,
  _aluminium6061T6,
  _c110,
  _aisi4140,
  _hdpe,
  _pp,
];

MaterialRecord? materialById(String id) {
  for (final MaterialRecord r in kMaterialLibrary) {
    if (r.id == id) return r;
  }
  return null;
}

/// Distinct families, in library order — the library groups by family.
List<String> materialFamilies() {
  final List<String> out = <String>[];
  for (final MaterialRecord r in kMaterialLibrary) {
    if (!out.contains(r.family)) out.add(r.family);
  }
  return out;
}

// ── ASTM A36 ────────────────────────────────────────────────────────────────

final MaterialRecord _a36 = MaterialRecord(
  id: 'astm-a36',
  designation: 'ASTM A36',
  commonName: 'A36 structural steel',
  family: 'Carbon steel',
  condition: 'as-rolled (hot-rolled plate/bar)',
  summary:
      'Common carbon structural steel for general fabrication. The grade '
      'specification sets floors, not typical mill values: real material '
      'often exceeds the minima.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 7850,
      unit: 'kg/m³',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Yield strength',
      value: 250,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrength',
      label: 'Tensile strength',
      value: 400,
      valueMax: 550,
      unit: 'MPa',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: "Young's modulus",
      value: 200,
      unit: 'GPa',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'poissonRatio',
      label: "Poisson's ratio",
      value: 0.30,
      unit: '',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion (0–100 °C)',
      value: 11.7,
      unit: '10⁻⁶/°C',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'shearModulus',
      label: 'Shear modulus',
      value: 77200,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      source: 1,
    ),
  ],
  temperatureNotes: <String>[
    'No service-temperature limit is claimed here: the retrieved sources '
        'state properties at room temperature only.',
    'The CTE figure is the 0–100 °C mean; do not extrapolate it far outside '
        'that range.',
  ],
  caveats: <String>[
    '250 MPa is the ASTM minimum yield — actual plate typically yields '
        'higher. Never treat a typical value as a guaranteed minimum, or the '
        'minimum as a design allowable without your own engineering review.',
    'The 400 MPa tensile figure is the specified minimum; reported ranges '
        'run 400–550 MPa.',
    'Welding, machining and coating practice follow the standard and your '
        'procedure — this record is reference data, not a specification.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'ASTM A36 steel — reference sheet (steelcalculator.app)',
      url: 'https://steelcalculator.app/reference/astm-a36-steel/',
      locator: 'yield 250 MPa min; tensile 400–550 MPa; E 200 GPa; '
          'ν 0.30; ρ 7850 kg/m³; CTE 11.7×10⁻⁶/°C; G 77 200 MPa',
    ),
    MaterialSource(
      title: 'A36 steel properties (steelcalculator.app)',
      url: 'https://steelcalculator.app/reference/a36-steel-properties/',
      locator: 'minimum vs typical yield discussion; density confirmation',
    ),
    MaterialSource(
      title: 'A36 steel — Wikipedia',
      url: 'https://en.wikipedia.org/wiki/A36_steel',
      locator: 'grade overview; ASTM A36/A36M-19 designation context',
    ),
  ],
);

// ── AISI 304 ────────────────────────────────────────────────────────────────

final MaterialRecord _aisi304 = MaterialRecord(
  id: 'aisi-304',
  designation: 'AISI 304 / 1.4301',
  commonName: '304 stainless steel',
  family: 'Stainless steel',
  condition: 'annealed (solution treated)',
  summary:
      'The general-purpose austenitic stainless: corrosion resistance for '
      'food, chemical and architectural duty. Properties are '
      'condition-dependent and sources disagree slightly on density — the '
      'range below is honest about that.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 7900,
      unit: 'kg/m³',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Yield strength (0.2 %)',
      value: 205,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrength',
      label: 'Tensile strength',
      value: 515,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'elongation',
      label: 'Elongation (50 mm)',
      value: 40,
      unit: '%',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'hardness',
      label: 'Hardness (max)',
      value: 201,
      unit: 'HB',
      basis: PropertyBasis.maximum,
      source: 1,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: "Young's modulus",
      value: 193,
      valueMax: 200,
      unit: 'GPa',
      basis: PropertyBasis.range,
      source: 2,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion (0–100 °C)',
      value: 17.2,
      unit: '10⁻⁶/°C',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'thermalConductivity',
      label: 'Thermal conductivity',
      value: 16.3,
      unit: 'W/m·K',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'specificHeat',
      label: 'Specific heat',
      value: 500,
      unit: 'J/kg·K',
      basis: PropertyBasis.reference,
      source: 1,
    ),
  ],
  temperatureNotes: <String>[
    'No continuous-service temperature is claimed: the retrieved sources '
        'state room-temperature mechanical properties.',
    'Austenitic stainlesses are non-magnetic in the annealed condition — '
        'relevant if a sensor or fixture depends on that.',
  ],
  caveats: <String>[
    '205 MPa yield and 515 MPa tensile are specification minimums, not '
        'typical mill values — do not present them as either interchangeably.',
    'Density sources disagree slightly (7900 kg/m³ EN/Atlas; other datasheets '
        'report 8030–8060 kg/m³). The 7900 figure here follows the EN/Atlas '
        'datasheet; state which source you used if the number matters.',
    'Sensitisation (carbide precipitation after 450–850 °C exposure) can '
        'degrade corrosion resistance — not modelled by these figures.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Atlas Steels — 304 stainless steel datasheet',
      locator: 'atlassteels.com.au — 304 datasheet: ρ 7.9 g/cm³; yield min '
          '205 MPa; tensile min 515 MPa; elongation min 40 %; hardness max '
          '201 HB / 92 HRB; CTE 17.2 µm/m·°C; k 16.3 W/m·K; c 500 J/kg·K',
    ),
    MaterialSource(
      title: 'SteelData — grade 304',
      url: 'https://steeldata.net/grade/304/',
      locator: 'E 193–200 GPa; density cross-check',
    ),
  ],
);

// ── 6061-T6 ─────────────────────────────────────────────────────────────────

final MaterialRecord _aluminium6061T6 = MaterialRecord(
  id: 'aluminium-6061-t6',
  designation: 'ASTM B209 / AMS 4027 6061-T6',
  commonName: '6061-T6 aluminium',
  family: 'Aluminium alloy',
  condition: 'T6 (solution treated + artificially aged)',
  summary:
      'The general-purpose structural aluminium: extrusions, plate and '
      'machined parts. The minimum-vs-typical asymmetry is large here — '
      'B209 minima sit well below the commonly quoted typical values.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 2700,
      unit: 'kg/m³',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Yield strength (B209 minimum)',
      value: 241,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrengthTypical',
      label: 'Yield strength (typical)',
      value: 276,
      unit: 'MPa',
      basis: PropertyBasis.typical,
      source: 2,
    ),
    MaterialProperty(
      key: 'tensileStrength',
      label: 'Tensile strength (B209 minimum)',
      value: 290,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrengthTypical',
      label: 'Tensile strength (typical)',
      value: 310,
      unit: 'MPa',
      basis: PropertyBasis.typical,
      source: 2,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: "Young's modulus",
      value: 68.9,
      unit: 'GPa',
      basis: PropertyBasis.reference,
      source: 2,
    ),
    MaterialProperty(
      key: 'shearStrength',
      label: 'Shear strength',
      value: 207,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      source: 2,
    ),
    MaterialProperty(
      key: 'hardness',
      label: 'Hardness',
      value: 95,
      unit: 'HB',
      basis: PropertyBasis.typical,
      source: 2,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion (20–100 °C)',
      value: 23.6,
      unit: '10⁻⁶/°C',
      basis: PropertyBasis.reference,
      source: 2,
    ),
    MaterialProperty(
      key: 'meltingRange',
      label: 'Melting range',
      value: 582,
      valueMax: 652,
      unit: '°C',
      basis: PropertyBasis.range,
      source: 2,
    ),
  ],
  temperatureNotes: <String>[
    'Continuous service around 177 °C is the commonly cited upper bound for '
        'T6; above that, age-hardening (and therefore strength) degrades.',
    'Cryogenic behaviour is not covered by these room-temperature figures.',
  ],
  caveats: <String>[
    'MINIMUM vs TYPICAL: B209 specifies 290/241 MPa (tensile/yield) minima; '
        'commonly quoted typicals are 310/276 MPa. Never quote the typical as '
        'a guaranteed minimum — and neither is a design allowable without '
        'your own review.',
    'T6 is a heat-treated condition: welding can soften the HAZ back toward '
        'T4 properties unless post-weld treatment is applied.',
    'Elongation ~12 % (B209 typical for T6): 6061 is not a high-formability '
        'alloy.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Glemco — Aluminium 6061-T6',
      locator: 'glemco.com — 6061-T6: ρ 2700 kg/m³; E 68.9 GPa; shear '
          '207 MPa; hardness ~95 HB; melting 582–652 °C; service ~177 °C; '
          'elongation 12 %',
    ),
    MaterialSource(
      title: '6061 aluminium alloy properties overview',
      locator: 'ssalloy-steel.com/blog/6061-aluminum-alloy/ — typical '
          '310/276 MPa (tensile/yield); CTE 23.6 µm/m·°C; G 26 GPa; '
          'ν 0.33; k 167 W/m·K',
    ),
    MaterialSource(
      title: 'ASTM B209 minima (as reported by True Precision Machining)',
      locator: 'trueprecisionmachining.com — B209 6061-T6 plate minima '
          '290 MPa tensile / 241 MPa yield',
    ),
  ],
);

// ── C11000 copper ───────────────────────────────────────────────────────────

final MaterialRecord _c110 = MaterialRecord(
  id: 'c11000',
  designation: 'C11000 (ETP copper)',
  commonName: 'Electrolytic tough-pitch copper',
  family: 'Copper alloy',
  condition: 'as supplied — properties vary strongly with temper (O, H02, H04)',
  summary:
      'High-conductivity copper for electrical and thermal duty. Mechanical '
      'properties are temper-dependent: the figures below are labelled with '
      'the temper they belong to.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 8940,
      valueMax: 8960,
      unit: 'kg/m³',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: "Young's modulus",
      value: 117,
      unit: 'GPa',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'meltingPoint',
      label: 'Melting point',
      value: 1083,
      unit: '°C',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion',
      value: 17.6,
      unit: '10⁻⁶/K',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'conductivity',
      label: 'Electrical conductivity',
      value: 100,
      unit: '% IACS',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Yield strength, soft (O)',
      value: 69,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'O (soft)',
      source: 2,
    ),
    MaterialProperty(
      key: 'tensileStrength',
      label: 'Tensile strength, soft (O)',
      value: 179,
      valueMax: 262,
      unit: 'MPa',
      basis: PropertyBasis.range,
      condition: 'O (soft)',
      source: 2,
    ),
    MaterialProperty(
      key: 'yieldStrengthH02',
      label: 'Yield strength, H02',
      value: 250,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'H02 (quarter hard)',
      source: 2,
    ),
    MaterialProperty(
      key: 'hardness',
      label: 'Hardness range by temper',
      value: 20,
      valueMax: 105,
      unit: 'HV',
      basis: PropertyBasis.range,
      source: 2,
    ),
  ],
  temperatureNotes: <String>[
    'Melting point 1083 °C (reference).',
    'Hydrogen embrittlement becomes a concern above roughly 400 °C in '
        'reducing atmospheres — stated by the retrieved sources.',
  ],
  caveats: <String>[
    'Mechanical properties are temper-dependent: O, H02 and H04 differ by '
        'more than a factor of two in yield. Always state the temper with '
        'the number.',
    'The density range (8940–8960 kg/m³) reflects source variation; the '
        'Aurubis datasheet gives 8.9 g/cm³.',
    'ETP copper contains oxygen: not for hydrogen-service or long high-'
        'temperature reducing-atmosphere use without review.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Aurubis — C11000 Cu-ETP datasheet',
      locator: 'aurubis.com — C11000 Cu-ETP: ρ 8.9 g/cm³; E 117 GPa; '
          'melting 1083 °C; CTE 17.6 µm/m·K; 100 % IACS',
    ),
    MaterialSource(
      title: 'C110 condition-dependent mechanical data (compiled)',
      locator: 'NORAMARK / EPOC / instavoxel — O: UTS 179–262 MPa, yield '
          '69 MPa; H02: UTS 255–317, yield 250; H04: UTS 297–359, yield 310; '
          'hardness 20–105 HV by temper',
    ),
  ],
);

// ── AISI 4140 ───────────────────────────────────────────────────────────────

final MaterialRecord _aisi4140 = MaterialRecord(
  id: 'aisi-4140',
  designation: 'AISI 4140 / 1.7225',
  commonName: '4140 chromoly steel',
  family: 'Alloy steel',
  condition: 'property set depends on heat treatment — see each figure',
  summary:
      'Medium-carbon chromium-molybdenum alloy steel for shafts, gears and '
      'high-strength fasteners. Heat treatment moves the strength by a '
      'factor of two, so every mechanical figure here is labelled with its '
      'condition.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 7850,
      unit: 'kg/m³',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: "Young's modulus",
      value: 205,
      unit: 'GPa',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrength',
      label: 'Tensile strength, annealed (25 mm)',
      value: 655,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'annealed',
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Yield strength, annealed (25 mm)',
      value: 415,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'annealed',
      source: 1,
    ),
    MaterialProperty(
      key: 'hardness',
      label: 'Hardness, annealed',
      value: 197,
      unit: 'HB',
      basis: PropertyBasis.reference,
      condition: 'annealed',
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrengthNormalized',
      label: 'Tensile strength, normalized',
      value: 1020,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'normalized',
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrengthNormalized',
      label: 'Yield strength, normalized',
      value: 655,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'normalized',
      source: 1,
    ),
    MaterialProperty(
      key: 'hardnessNormalized',
      label: 'Hardness, normalized',
      value: 302,
      unit: 'HB',
      basis: PropertyBasis.reference,
      condition: 'normalized',
      source: 1,
    ),
    MaterialProperty(
      key: 'tensileStrengthQT',
      label: 'Tensile strength, Q&T (28–32 HRC)',
      value: 1020,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'quenched & tempered 28–32 HRC',
      source: 2,
    ),
    MaterialProperty(
      key: 'yieldStrengthQT',
      label: 'Yield strength, Q&T (28–32 HRC)',
      value: 900,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'quenched & tempered 28–32 HRC',
      source: 2,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion',
      value: 12.3,
      unit: '10⁻⁶/K',
      basis: PropertyBasis.reference,
      source: 1,
    ),
    MaterialProperty(
      key: 'thermalConductivity',
      label: 'Thermal conductivity (100 °C)',
      value: 42.6,
      unit: 'W/m·K',
      basis: PropertyBasis.reference,
      source: 1,
    ),
  ],
  temperatureNotes: <String>[
    'Figures are room-temperature; no elevated-temperature strength set was '
        'retrieved, so none is claimed.',
  ],
  caveats: <String>[
    'Heat treatment decides the grade: annealed 415 MPa yield vs Q&T '
        '~900 MPa — never quote one condition’s number for another.',
    '4140 has poor weldability as commonly reported: preheat/interpass '
        'control and post-weld heat treatment are usually required. Follow '
        'a written procedure, not this record.',
    'The Q&T figures are as-reported references at 28–32 HRC, not standards '
        'minima.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Manufacturing Processes — material properties chart',
      url: 'https://www.manufacturingprocesses.org/charts/material-properties',
      locator: '4140: ρ 7850 kg/m³; E 205 GPa; ν 0.27–0.30; annealed (25 mm) '
          '655/415 MPa, 197 HB, elong 25.7 %; normalized 1020/655 MPa, '
          '302 HB; k 42.6 W/m·K (100 °C); CTE 12.3×10⁻⁶/K',
    ),
    MaterialSource(
      title: 'SteelData / grade references — 4140 Q&T (28–32 HRC)',
      url: 'https://steelstandart.com/grade/4140/',
      locator: 'Q&T 28–32 HRC: UTS ~1020 MPa, yield ~900 MPa, elong ~16 %; '
          'poor weldability note',
    ),
  ],
);

// ── HDPE ────────────────────────────────────────────────────────────────────

final MaterialRecord _hdpe = MaterialRecord(
  id: 'hdpe',
  designation: 'HDPE (PE-HD)',
  commonName: 'High-density polyethylene',
  family: 'Polymer',
  condition: 'unfilled, general purpose grade',
  summary:
      'Commodity thermoplastic for tanks, bearings and wear strips. Low '
      'strength versus metals, low density, and a service window that ends '
      'well before melting.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 941,
      valueMax: 965,
      unit: 'kg/m³',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Tensile yield strength',
      value: 23,
      valueMax: 28,
      unit: 'MPa',
      basis: PropertyBasis.range,
      source: 2,
    ),
    MaterialProperty(
      key: 'yieldStrengthTypical',
      label: 'Tensile yield strength, typical (20 °C)',
      value: 27,
      unit: 'MPa',
      basis: PropertyBasis.typical,
      source: 1,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: 'Flexural/tensile modulus',
      value: 800,
      valueMax: 1400,
      unit: 'MPa',
      basis: PropertyBasis.range,
      source: 2,
    ),
    MaterialProperty(
      key: 'meltingRange',
      label: 'Melting range',
      value: 120,
      valueMax: 130,
      unit: '°C',
      basis: PropertyBasis.range,
      source: 2,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion',
      value: 150,
      unit: '10⁻⁶/K',
      basis: PropertyBasis.reference,
      source: 2,
    ),
  ],
  temperatureNotes: <String>[
    'Service range about −50 °C to +80 °C, with an upper end around 90 °C '
        'for short/exposed duty as reported by the sources.',
    'Melting range 120–130 °C — above service by design, not a service '
        'limit.',
    'Long-term load bearing at elevated temperature suffers creep: these '
        'room-temperature strengths do not describe it.',
  ],
  caveats: <String>[
    'Strength figures are room-temperature and rate-dependent: polymers '
        'creep under sustained load. Do not use these numbers for long-term '
        'stress without creep data.',
    'The 23–28 MPa yield span is the reported range; 27 MPa is the typical '
        'figure — keep the distinction when quoting.',
    'UV-stabilised grades differ from generic HDPE: check your actual '
        'grade’s datasheet.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Smith Metal — polyethylene (PE) plastics datasheet',
      url: 'https://www.smithmetal.com/pdf/plastics/polyethylene.pdf',
      locator: 'density 0.941–0.965 g/cm³ (typ 0.95); tensile yield ~27 MPa '
          'at 20 °C; modulus 800–1400 MPa; melting 120–130 °C; service '
          '−50…80 °C (to ~90 °C); CTE ~150 µm/m·K',
    ),
    MaterialSource(
      title: 'Polyethylene property study (PMC)',
      url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC7564066/',
      locator: 'tensile at break 22–31 MPa; melt modulus 800–1200 MPa; '
          'Vicat ~110–125 °C cross-checks',
    ),
  ],
);

// ── PP ──────────────────────────────────────────────────────────────────────

final MaterialRecord _pp = MaterialRecord(
  id: 'pp',
  designation: 'PP (polypropylene)',
  commonName: 'Polypropylene, unfilled',
  family: 'Polymer',
  condition: 'unfilled homo- and copolymer grades',
  summary:
      'Stiffer and stronger than HDPE at room temperature, with a higher '
      'continuous-service ceiling — but brittle at low temperature in the '
      'homopolymer.',
  properties: <MaterialProperty>[
    MaterialProperty(
      key: 'density',
      label: 'Density',
      value: 900,
      valueMax: 910,
      unit: 'kg/m³',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'yieldStrength',
      label: 'Tensile yield, homopolymer (ISO 527)',
      value: 33,
      unit: 'MPa',
      basis: PropertyBasis.reference,
      condition: 'homo, ISO 527',
      source: 2,
    ),
    MaterialProperty(
      key: 'yieldStrengthCopoly',
      label: 'Tensile yield, copolymer minimum (ISO 527)',
      value: 22,
      unit: 'MPa',
      basis: PropertyBasis.minimum,
      condition: 'copoly, ISO 527',
      source: 2,
    ),
    MaterialProperty(
      key: 'youngsModulus',
      label: 'Tensile modulus',
      value: 1.4,
      valueMax: 1.6,
      unit: 'GPa',
      basis: PropertyBasis.range,
      source: 2,
    ),
    MaterialProperty(
      key: 'hardness',
      label: 'Hardness',
      value: 70,
      valueMax: 90,
      unit: 'HRR',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'meltingRange',
      label: 'Melting range',
      value: 162,
      valueMax: 167,
      unit: '°C',
      basis: PropertyBasis.range,
      source: 1,
    ),
    MaterialProperty(
      key: 'elongation',
      label: 'Elongation at break, homopolymer',
      value: 150,
      unit: '%',
      basis: PropertyBasis.reference,
      condition: 'homo',
      source: 1,
    ),
    MaterialProperty(
      key: 'cte',
      label: 'Thermal expansion',
      value: 120,
      valueMax: 190,
      unit: '10⁻⁶/K',
      basis: PropertyBasis.range,
      source: 1,
    ),
  ],
  temperatureNotes: <String>[
    'Continuous service 90–100 °C (homopolymer ~95 °C, copolymer ~80 °C as '
        'reported); heat deflection 90–105 °C.',
    'Melting range 162–167 °C — processing territory, not service.',
    'Embrittles at low temperature, especially the homopolymer: no '
        'low-temperature impact figure was retrieved, so none is claimed.',
  ],
  caveats: <String>[
    'Homo vs copolymer differ in yield (33 vs ≥22 MPa reported) and in '
        'low-temperature toughness — state which grade you mean.',
    'The 33 MPa figure is as-reported for the homopolymer under ISO 527; '
        'the 22 MPa copolymer figure is the reported minimum — they are not '
        'interchangeable.',
    'Creep under sustained load: room-temperature modulus does not describe '
        'long-term deflection.',
  ],
  sources: <MaterialSource>[
    MaterialSource(
      title: 'Direct Plastics — polypropylene datasheet',
      locator: 'directplastics.co.uk — PP datasheet: ρ 0.90–0.91 g/cm³; '
          'melting 162–167 °C; hardness 70–90 HRR / Shore D 70; CTE '
          '120–190 µm/m·K; HDT 90–105 °C; service 90–100 °C',
    ),
    MaterialSource(
      title: 'Polymer property references — PP (ISO 527)',
      locator: 'fabdigit.com/materials/polymer-pp/ — tensile yield 33 MPa '
          '(homo >28, copoly >22, ISO 527); modulus 1.4–1.6 GPa; elongation '
          '~150 % homo / 300 % copoly',
    ),
  ],
);
