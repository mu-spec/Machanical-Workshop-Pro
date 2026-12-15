/// The calculator registry — the single source of truth for which
/// calculators exist, in order.
///
/// Pure Dart, no I/O. Every entry is a [CalculatorSpec] carrying its own
/// fixture; the registry tests iterate this list and assert every fixture,
/// so an unverified calculator cannot ship silently.
library;

import 'c01_gear_ratio.dart';
import 'c02_torque_power.dart';
import 'c03_pulley_speed.dart';
import 'c04_belt_length.dart';
import 'c05_profile_weight.dart';
import 'c06_pipe_volume.dart';
import 'c07_thermal_expansion.dart';
import 'c08_pressure_force.dart';
import 'c09_spring_rate.dart';
import 'c10_machining_speed.dart';
import 'c11_material_density.dart';
import 'c12_pump_power.dart';
import 'c13_fits_tolerances.dart';
import 'c14_welding_cost.dart';
import 'calculator_spec.dart';

/// All calculators, in catalogue order.
final List<CalculatorSpec> kCalculatorRegistry = <CalculatorSpec>[
  c01GearRatio,
  c02TorquePower,
  c03PulleySpeed,
  c04BeltLength,
  c05ProfileWeight,
  c06PipeVolume,
  c07ThermalExpansion,
  c08PressureForce,
  c09SpringRate,
  c10MachiningSpeed,
  c11MaterialDensity,
  c12PumpPower,
  c13FitsTolerances,
  c14WeldingCost,
];

/// Dashboard groups, in display order. Calculators are grouped so the home
/// screen never becomes a wall of tiles.
const List<String> kCalculatorCategories = <String>[
  'Drives',
  'Materials & structure',
  'Thermal & fluids',
  'Mechanics',
  'Machining',
  'Tolerances',
  'Fabrication',
];

/// Look up a calculator by stable id; returns null (never fabricates).
CalculatorSpec? calculatorById(String id) {
  for (final CalculatorSpec spec in kCalculatorRegistry) {
    if (spec.id == id) return spec;
  }
  return null;
}

/// All calculators in one category, in catalogue order.
List<CalculatorSpec> calculatorsByCategory(String category) =>
    kCalculatorRegistry
        .where((CalculatorSpec s) => s.category == category)
        .toList(growable: false);

/// The verification status shown on every registry calculator.
const String kRegistryVerification = kVerificationSourceReviewed;
