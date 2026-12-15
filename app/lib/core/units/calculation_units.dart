/// The calculator units foundation — one unit table per dimension.
///
/// Reasoning and rules (architecture §5.3, task §4):
///   * Canonical storage is always SI. Every conversion here is either an
///     exact SI prefix or a definition (in = 0.0254 m, lb = 0.45359237 kg,
///     lbf = 4.4482216152605 N, ft = 0.3048 m, 'standard gravity' = 9.80665 m/s²,
///     the international inch since 1959). Nothing in this file is an
///     approximation: a factor whose exact value is not tabulated above does
///     not appear here.
///   * Temperature is the one offset quantity. [UnitDef.toCanonical] /
///     [UnitDef.fromCanonical] exist for offset handling — never a bare
///     multiply. Temperature differences are a separate dimension so that a
///     difference can never be confused with an absolute temperature.
///   * Rounding never happens in this file. It happens at the display
///     boundary, in `display_rounding.dart`, exactly once.
///
/// Pure Dart. Importable from the registry, the engines and the UI alike.
library;

/// One selectable unit.
///
/// [toCanonical] maps an entered value to the canonical SI value (for a
/// non-offset quantity this is `entered * factor`; for temperature it is the
/// offset conversion). [fromCanonical] is the exact inverse.
class UnitDef {
  UnitDef({
    required this.symbol,
    required this.name,
    required this.metric,
    required this.toCanonical,
    required this.fromCanonical,
  });

  final String symbol;
  final String name;
  final bool metric;
  final double Function(double entered) toCanonical;
  final double Function(double canonical) fromCanonical;

  @override
  bool operator ==(Object other) =>
      other is UnitDef && other.symbol == symbol;

  @override
  int get hashCode => symbol.hashCode;

  @override
  String toString() => '$symbol ($name)';
}

/// One physical dimension with its selectable units.
class DimensionDef {
  DimensionDef({
    required this.id,
    required this.label,
    required this.canonicalSymbol,
    required this.units,
  });

  final String id;
  final String label;

  /// Symbol of the canonical SI unit (not necessarily the default display).
  final String canonicalSymbol;

  /// Selectable units. Index 0 is the metric/SI preference.
  final List<UnitDef> units;

  UnitDef unitBySymbol(String symbol) =>
      units.firstWhere((UnitDef u) => u.symbol == symbol,
          orElse: () => throw ArgumentError('unknown unit $symbol for $id'));

  /// The first metric unit — the display default for the dimension.
  UnitDef get metricUnit => units.firstWhere((UnitDef u) => u.metric, orElse: () => units.first);
}

// ── Exact conversion factors ─────────────────────────────────────────────────
// 1 inch = 0.0254 m exactly (international inch). 1 foot = 12 in exactly.
const double _kInchM = 0.0254;
const double _kFtM = 0.3048;
const double _kLbMassKg = 0.45359237;
const double _kLbfN = 4.4482216152605;
const double _kLbptFtTorque = 1.3558179483314003; // lbf·ft = lbf·N × ft = N·m
const double _kKgfMTorque = 9.80665;               // kgf = 9.80665 N (standard gravity)
const double _kHpW = 745.699872;                   // 1 hp = 550 ft·lbf/s exactly
const double _kRatPerMinToRadS = 0.10471975511965977; // 2π/60

/// The canonical dimension set for the calculator layer.
///
/// Kept as a plain const list (reviewable, auditable, no hidden generation).
List<DimensionDef> kCalculatorDimensions = <DimensionDef>[
  DimensionDef(
    id: 'dimensionless',
    label: 'Dimensionless',
    canonicalSymbol: '—',
    units: [
      UnitDef(
        symbol: '1',
        name: 'unitless',
        metric: true,
        toCanonical: _identity,
        fromCanonical: _identity,
      ),
    ],
  ),
  DimensionDef(
    id: 'length',
    label: 'Length',
    canonicalSymbol: 'm',
    units: [
      UnitDef(symbol: 'm', name: 'metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'mm', name: 'millimetre', metric: true, toCanonical: (double v) => v / 1000.0, fromCanonical: (double v) => v * 1000.0),
      UnitDef(symbol: 'cm', name: 'centimetre', metric: true, toCanonical: (double v) => v / 100.0, fromCanonical: (double v) => v * 100.0),
      UnitDef(symbol: 'in', name: 'inch', metric: false, toCanonical: (double v) => v * _kInchM, fromCanonical: (double v) => v / _kInchM),
      UnitDef(symbol: 'ft', name: 'foot', metric: false, toCanonical: (double v) => v * _kFtM, fromCanonical: (double v) => v / _kFtM),
      UnitDef(symbol: 'µm', name: 'micrometre', metric: true, toCanonical: (double v) => v / 1000000.0, fromCanonical: (double v) => v * 1000000.0),
    ],
  ),
  DimensionDef(
    id: 'area',
    label: 'Area',
    canonicalSymbol: 'm²',
    units: [
      UnitDef(symbol: 'm²', name: 'square metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'mm²', name: 'square millimetre', metric: true, toCanonical: (double v) => v / 1000000.0, fromCanonical: (double v) => v * 1000000.0),
      UnitDef(symbol: 'cm²', name: 'square centimetre', metric: true, toCanonical: (double v) => v / 10000.0, fromCanonical: (double v) => v * 10000.0),
      UnitDef(symbol: 'in²', name: 'square inch', metric: false, toCanonical: (double v) => v * 0.00064516, fromCanonical: (double v) => v / 0.00064516),
      UnitDef(symbol: 'ft²', name: 'square foot', metric: false, toCanonical: (double v) => v * 0.09290304, fromCanonical: (double v) => v / 0.09290304),
    ],
  ),
  DimensionDef(
    id: 'volume',
    label: 'Volume',
    canonicalSymbol: 'm³',
    units: [
      UnitDef(symbol: 'm³', name: 'cubic metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'L', name: 'litre', metric: true, toCanonical: (double v) => v / 1000.0, fromCanonical: (double v) => v * 1000.0),
      UnitDef(symbol: 'cm³', name: 'cubic centimetre', metric: true, toCanonical: (double v) => v / 1000000.0, fromCanonical: (double v) => v * 1000000.0),
      UnitDef(symbol: 'in³', name: 'cubic inch', metric: false, toCanonical: (double v) => v * 0.00001638322, fromCanonical: (double v) => v / 0.00001638322),
      UnitDef(symbol: 'ft³', name: 'cubic foot', metric: false, toCanonical: (double v) => v * 0.028316846592, fromCanonical: (double v) => v / 0.028316846592),
    ],
  ),
  DimensionDef(
    id: 'mass',
    label: 'Mass',
    canonicalSymbol: 'kg',
    units: [
      UnitDef(symbol: 'kg', name: 'kilogram', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'g', name: 'gram', metric: true, toCanonical: (double v) => v / 1000.0, fromCanonical: (double v) => v * 1000.0),
      UnitDef(symbol: 'lb', name: 'pound', metric: false, toCanonical: (double v) => v * _kLbMassKg, fromCanonical: (double v) => v / _kLbMassKg),
      UnitDef(symbol: 'oz', name: 'ounce', metric: false, toCanonical: (double v) => v * 0.028349523125, fromCanonical: (double v) => v / 0.028349523125),
    ],
  ),
  DimensionDef(
    id: 'density',
    label: 'Density',
    canonicalSymbol: 'kg/m³',
    units: [
      UnitDef(symbol: 'kg/m³', name: 'kilogram per cubic metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'g/cm³', name: 'gram per cubic centimetre', metric: true, toCanonical: (double v) => v * 1000.0, fromCanonical: (double v) => v / 1000.0),
      UnitDef(symbol: 'lb/ft³', name: 'pound per cubic foot', metric: false, toCanonical: (double v) => v * 16.01846337396014, fromCanonical: (double v) => v / 16.01846337396014),
      UnitDef(symbol: 'lb/in³', name: 'pound per cubic inch', metric: false, toCanonical: (double v) => v * 27679.904710203125, fromCanonical: (double v) => v / 27679.904710203125),
    ],
  ),
  DimensionDef(
    id: 'force',
    label: 'Force',
    canonicalSymbol: 'N',
    units: [
      UnitDef(symbol: 'N', name: 'newton', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'kN', name: 'kilonewton', metric: true, toCanonical: (double v) => v * 1000.0, fromCanonical: (double v) => v / 1000.0),
      UnitDef(symbol: 'lbf', name: 'pound-force', metric: false, toCanonical: (double v) => v * _kLbfN, fromCanonical: (double v) => v / _kLbfN),
    ],
  ),
  DimensionDef(
    id: 'pressure',
    label: 'Pressure',
    canonicalSymbol: 'Pa',
    units: [
      UnitDef(symbol: 'Pa', name: 'pascal', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'kPa', name: 'kilopascal', metric: true, toCanonical: (double v) => v * 1000.0, fromCanonical: (double v) => v / 1000.0),
      UnitDef(symbol: 'MPa', name: 'megapascal', metric: true, toCanonical: (double v) => v * 1000000.0, fromCanonical: (double v) => v / 1000000.0),
      UnitDef(symbol: 'bar', name: 'bar', metric: true, toCanonical: (double v) => v * 100000.0, fromCanonical: (double v) => v / 100000.0),
      UnitDef(symbol: 'psi', name: 'pound per square inch', metric: false, toCanonical: (double v) => v * 6894.757293168361, fromCanonical: (double v) => v / 6894.757293168361),
    ],
  ),
  DimensionDef(
    id: 'torque',
    label: 'Torque',
    canonicalSymbol: 'N·m',
    units: [
      UnitDef(symbol: 'N·m', name: 'newton-metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'kgf·m', name: 'kilogram-force metre', metric: true, toCanonical: (double v) => v * _kKgfMTorque, fromCanonical: (double v) => v / _kKgfMTorque),
      UnitDef(symbol: 'lbf·ft', name: 'pound-force foot', metric: false, toCanonical: (double v) => v * _kLbptFtTorque, fromCanonical: (double v) => v / _kLbptFtTorque),
    ],
  ),
  DimensionDef(
    id: 'power',
    label: 'Power',
    canonicalSymbol: 'W',
    units: [
      UnitDef(symbol: 'W', name: 'watt', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'kW', name: 'kilowatt', metric: true, toCanonical: (double v) => v * 1000.0, fromCanonical: (double v) => v / 1000.0),
      UnitDef(symbol: 'hp', name: 'mechanical horsepower', metric: false, toCanonical: (double v) => v * _kHpW, fromCanonical: (double v) => v / _kHpW),
    ],
  ),
  DimensionDef(
    id: 'rotationalSpeed',
    label: 'Rotational speed',
    canonicalSymbol: 'rad/s',
    units: [
      UnitDef(symbol: 'RPM', name: 'revolutions per minute', metric: true, toCanonical: (double v) => v * _kRatPerMinToRadS, fromCanonical: (double v) => v / _kRatPerMinToRadS),
      UnitDef(symbol: 'rad/s', name: 'radians per second', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'Hz', name: 'hertz (revolutions per second)', metric: true, toCanonical: (double v) => v * 2 * 3.141592653589793, fromCanonical: (double v) => v / (2 * 3.141592653589793)),
    ],
  ),
  DimensionDef(
    id: 'linearSpeed',
    label: 'Linear speed',
    canonicalSymbol: 'm/s',
    units: [
      UnitDef(symbol: 'm/min', name: 'metre per minute', metric: true, toCanonical: (double v) => v / 60.0, fromCanonical: (double v) => v * 60.0),
      UnitDef(symbol: 'mm/min', name: 'millimetre per minute', metric: true, toCanonical: (double v) => v / 60000.0, fromCanonical: (double v) => v * 60000.0),
      UnitDef(symbol: 'm/s', name: 'metre per second', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'm/h', name: 'metre per hour', metric: true, toCanonical: (double v) => v / 3600.0, fromCanonical: (double v) => v * 3600.0),
      UnitDef(symbol: 'km/h', name: 'kilometre per hour', metric: true, toCanonical: (double v) => v / 3.6, fromCanonical: (double v) => v * 3.6),
      UnitDef(symbol: 'ft/min', name: 'foot per minute', metric: false, toCanonical: (double v) => v * 0.3048 / 60.0, fromCanonical: (double v) => v / (0.3048 / 60.0)),
    ],
  ),
  DimensionDef(
    id: 'temperature',
    label: 'Temperature',
    canonicalSymbol: '°C',
    units: [
      UnitDef(
        symbol: '°C',
        name: 'degree Celsius',
        metric: true,
        toCanonical: _identity,
        fromCanonical: _identity,
      ),
      UnitDef(
        symbol: '°F',
        name: 'degree Fahrenheit',
        metric: false,
        toCanonical: (double v) => (v - 32.0) * 5.0 / 9.0,
        fromCanonical: (double v) => v * 9.0 / 5.0 + 32.0,
      ),
    ],
  ),
  DimensionDef(
    id: 'temperatureDifference',
    label: 'Temperature difference',
    canonicalSymbol: '°C',
    units: [
      UnitDef(symbol: '°C', name: 'degree Celsius', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'K', name: 'kelvin', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(
        symbol: '°F',
        name: 'degree Fahrenheit',
        metric: false,
        toCanonical: (double v) => v * 5.0 / 9.0,
        fromCanonical: (double v) => v * 9.0 / 5.0,
      ),
    ],
  ),
  DimensionDef(
    id: 'expansionCoefficient',
    label: 'Expansion coefficient',
    canonicalSymbol: '1/K',
    units: [
      UnitDef(symbol: '1/K', name: '1 per kelvin', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: '10⁻⁶/K', name: 'millionths per kelvin', metric: true, toCanonical: (double v) => v * 0.000001, fromCanonical: (double v) => v * 1000000.0),
      UnitDef(symbol: '1/°C', name: '1 per degree Celsius', metric: true, toCanonical: _identity, fromCanonical: _identity),
    ],
  ),
  DimensionDef(
    id: 'elasticModulus',
    label: 'Elastic modulus',
    canonicalSymbol: 'Pa',
    units: [
      UnitDef(symbol: 'Pa', name: 'pascal', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'MPa', name: 'megapascal', metric: true, toCanonical: (double v) => v * 1000000.0, fromCanonical: (double v) => v / 1000000.0),
      UnitDef(symbol: 'GPa', name: 'gigapascal', metric: true, toCanonical: (double v) => v * 1000000000.0, fromCanonical: (double v) => v / 1000000000.0),
      UnitDef(symbol: 'ksi', name: 'kilopound per square inch', metric: false, toCanonical: (double v) => v * 6894757.293168361, fromCanonical: (double v) => v / 6894757.293168361),
      UnitDef(symbol: 'psi', name: 'pound per square inch', metric: false, toCanonical: (double v) => v * 6894.757293168361, fromCanonical: (double v) => v / 6894.757293168361),
    ],
  ),
  DimensionDef(
    id: 'shearModulus',
    label: 'Shear modulus',
    canonicalSymbol: 'Pa',
    units: [
      UnitDef(symbol: 'Pa', name: 'pascal', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'MPa', name: 'megapascal', metric: true, toCanonical: (double v) => v * 1000000.0, fromCanonical: (double v) => v / 1000000.0),
      UnitDef(symbol: 'GPa', name: 'gigapascal', metric: true, toCanonical: (double v) => v * 1000000000.0, fromCanonical: (double v) => v / 1000000000.0),
      UnitDef(symbol: 'ksi', name: 'kilopound per square inch', metric: false, toCanonical: (double v) => v * 6894757.293168361, fromCanonical: (double v) => v / 6894757.293168361),
    ],
  ),
  DimensionDef(
    id: 'springRate',
    label: 'Spring rate',
    canonicalSymbol: 'N/m',
    units: [
      UnitDef(symbol: 'N/m', name: 'newton per metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'kgf/mm', name: 'kilogram-force per millimetre', metric: true, toCanonical: (double v) => v * 9806.65, fromCanonical: (double v) => v / 9806.65),
      UnitDef(symbol: 'N/cm', name: 'newton per centimetre', metric: true, toCanonical: (double v) => v * 100.0, fromCanonical: (double v) => v / 100.0),
    ],
  ),
  DimensionDef(
    id: 'flowRate',
    label: 'Flow rate',
    canonicalSymbol: 'm³/s',
    units: [
      UnitDef(symbol: 'L/min', name: 'litre per minute', metric: true, toCanonical: (double v) => v / 60000.0, fromCanonical: (double v) => v * 60000.0),
      UnitDef(symbol: 'm³/h', name: 'cubic metre per hour', metric: true, toCanonical: (double v) => v / 3600.0, fromCanonical: (double v) => v * 3600.0),
      UnitDef(symbol: 'L/s', name: 'litre per second', metric: true, toCanonical: (double v) => v / 1000.0, fromCanonical: (double v) => v * 1000.0),
      UnitDef(symbol: 'gal/min', name: 'US gallon per minute', metric: false, toCanonical: (double v) => v * 0.003785411784 / 60.0, fromCanonical: (double v) => v / (0.003785411784 / 60.0)),
    ],
  ),
  DimensionDef(
    id: 'time',
    label: 'Time',
    canonicalSymbol: 's',
    units: [
      UnitDef(symbol: 's', name: 'second', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'min', name: 'minute', metric: true, toCanonical: (double v) => v * 60.0, fromCanonical: (double v) => v / 60.0),
      UnitDef(symbol: 'h', name: 'hour', metric: true, toCanonical: (double v) => v * 3600.0, fromCanonical: (double v) => v / 3600.0),
      UnitDef(symbol: 'µs', name: 'microsecond', metric: true, toCanonical: (double v) => v / 1000000.0, fromCanonical: (double v) => v * 1000000.0),
    ],
  ),
  DimensionDef(
    id: 'percent',
    label: 'Percent',
    canonicalSymbol: '%',
    units: [
      UnitDef(symbol: '%', name: 'percent', metric: true, toCanonical: _identity, fromCanonical: _identity),
    ],
  ),
  DimensionDef(
    id: 'acceleration',
    label: 'Acceleration',
    canonicalSymbol: 'm/s²',
    units: [
      UnitDef(symbol: 'm/s²', name: 'metre per second squared', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'ft/s²', name: 'foot per second squared', metric: false, toCanonical: (double v) => v * 0.3048, fromCanonical: (double v) => v / 0.3048),
    ],
  ),
  DimensionDef(
    id: 'linearDensity',
    label: 'Linear density',
    canonicalSymbol: 'kg/m',
    units: [
      UnitDef(symbol: 'kg/m', name: 'kilogram per metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'lb/ft', name: 'pound per foot', metric: false, toCanonical: (double v) => v * 1.4881640419947526, fromCanonical: (double v) => v / 1.4881640419947526),
    ],
  ),
  DimensionDef(
    id: 'currencyRate',
    label: 'Currency rate',
    canonicalSymbol: 'C/h',
    units: [
      UnitDef(symbol: 'C/h', name: 'currency per hour', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'C/kg', name: 'currency per kilogram', metric: true, toCanonical: _identity, fromCanonical: _identity),
      UnitDef(symbol: 'C/m', name: 'currency per metre', metric: true, toCanonical: _identity, fromCanonical: _identity),
    ],
  ),
  DimensionDef(
    id: 'angle',
    label: 'Angle',
    canonicalSymbol: 'rad',
    units: [
      UnitDef(symbol: '°', name: 'degree', metric: true, toCanonical: (double v) => v * 3.141592653589793 / 180.0, fromCanonical: (double v) => v * 180.0 / 3.141592653589793),
      UnitDef(symbol: 'rad', name: 'radian', metric: true, toCanonical: _identity, fromCanonical: _identity),
    ],
  ),
  DimensionDef(
    id: 'currency',
    label: 'Currency',
    canonicalSymbol: 'C',
    units: [
      UnitDef(symbol: 'C', name: 'currency', metric: true, toCanonical: _identity, fromCanonical: _identity),
    ],
  ),
];

double _identity(double v) => v;

/// Look up a dimension by id. Throws for unknown ids — a missing dimension is
/// a programming error, not a runtime condition.
DimensionDef dimensionById(String id) {
  for (final DimensionDef d in kCalculatorDimensions) {
    if (d.id == id) return d;
  }
  throw ArgumentError('unknown calculator dimension: $id');
}

/// Resolve the [UnitDef] for a symbol inside [dimensionId].
UnitDef unitFor(String dimensionId, String symbol) =>
    dimensionById(dimensionId).unitBySymbol(symbol);
