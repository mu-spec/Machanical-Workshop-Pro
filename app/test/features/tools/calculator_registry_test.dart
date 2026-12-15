/// Acceptance tests for the Phase 03 calculator registry — the engine-side
/// half of the PRD gate.
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
///
/// What this file proves:
///   * every registered calculator carries at least one independent
///     reference fixture, and every fixture reproduces its expected values
///     within its declared tolerance;
///   * invalid inputs are rejected through [runCalculation] — missing,
///     malformed, grouped-thousands text, below minimum, above maximum,
///     unknown unit, unknown select option, and cross-field failures;
///   * every declared unit round-trips its dimension;
///   * the PRD gear example — 20/40 teeth at 1500 RPM → 750 RPM with an
///     ideal torque multiplier of 2 — holds end to end in entered units;
///   * results reopen from their stored inputs ([EnteredFieldValue] JSON).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/calculation_units.dart';
import 'package:mwp_workshop/core/units/display_rounding.dart';
import 'package:mwp_workshop/core/units/validation.dart';
import 'package:mwp_workshop/features/tools/application/calculation_runner.dart';
import 'package:mwp_workshop/features/tools/domain/calculators/calculator_spec.dart';
import 'package:mwp_workshop/features/tools/domain/calculators/registry.dart';
import 'package:mwp_workshop/features/tools/presentation/calculators/calculator_diagrams.dart';

/// The first non-select input of a calculator — a representative numeric
/// field for probing parser, bounds and unit behaviour.
CalcInputSpec _firstNumericInput(CalculatorSpec spec) =>
    spec.inputs.firstWhere((CalcInputSpec i) => i.selectOptions == null);

void main() {
  group('registry shape', () {
    test('holds 14 calculators with unique ids', () {
      expect(kCalculatorRegistry, hasLength(14));
      final Set<String> ids =
          kCalculatorRegistry.map((CalculatorSpec s) => s.id).toSet();
      expect(ids, hasLength(kCalculatorRegistry.length));
    });

    test('every calculator documents formula, provenance and caveats', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        expect(spec.title, isNotEmpty, reason: spec.id);
        expect(spec.description, isNotEmpty, reason: spec.id);
        expect(spec.formulaText, isNotEmpty, reason: spec.id);
        expect(spec.version, isNotEmpty, reason: spec.id);
        expect(spec.assumptions, isNotEmpty, reason: spec.id);
        expect(spec.limitations, isNotEmpty, reason: spec.id);
        expect(spec.sources, isNotEmpty, reason: spec.id);
        for (final String text in spec.assumptions) {
          expect(text, isNotEmpty, reason: '${spec.id} assumption');
        }
        for (final String text in spec.limitations) {
          expect(text, isNotEmpty, reason: '${spec.id} limitation');
        }
        for (final String text in spec.sources) {
          expect(text, isNotEmpty, reason: '${spec.id} source');
        }
      }
    });

    test('categories reconcile with the grouped dashboard', () {
      final Set<String> shown = kCalculatorCategories.toSet();
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        expect(shown, contains(spec.category), reason: spec.id);
      }
      for (final String group in kCalculatorCategories) {
        expect(
          kCalculatorRegistry
              .where((CalculatorSpec s) => s.category == group),
          isNotEmpty,
          reason: 'dashboard group "$group" must not be empty',
        );
      }
    });

    test('lookup returns the registered instance and never fabricates', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        expect(calculatorById(spec.id), same(spec));
      }
      expect(calculatorById('no-such-calculator'), isNull);
    });

    test('verification status is source-reviewed, never signed off', () {
      expect(kRegistryVerification, kVerificationSourceReviewed);
      expect(kRegistryVerification, isNot(contains('signed-off')));
    });

    test('every diagram key is drawn by the painter', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        expect(kDiagramKeys, contains(spec.diagram),
            reason: '${spec.id} diagram "${spec.diagram}"');
      }
    });

    test('every calculator ships at least one documented fixture', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        expect(spec.fixtures, isNotEmpty, reason: spec.id);
        for (final CalcFixture fixture in spec.fixtures) {
          expect(fixture.name, isNotEmpty, reason: spec.id);
          expect(fixture.note, isNotEmpty,
              reason: '${spec.id} "${fixture.name}"');
          expect(fixture.tolerance, greaterThan(0),
              reason: '${spec.id} "${fixture.name}" tolerance');
          expect(fixture.tolerance, lessThanOrEqualTo(1),
              reason: '${spec.id} "${fixture.name}" tolerance');
        }
      }
    });

    test('fixture keys stay inside the declared inputs and outputs', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        final Set<String> inputKeys =
            spec.inputs.map((CalcInputSpec i) => i.key).toSet();
        final Set<String> outputKeys =
            spec.outputs.map((CalcOutputSpec o) => o.key).toSet();
        final Set<String> selectKeys = spec.inputs
            .where((CalcInputSpec i) => i.selectOptions != null)
            .map((CalcInputSpec i) => i.key)
            .toSet();
        for (final CalcFixture fixture in spec.fixtures) {
          for (final String key in fixture.inputs.keys) {
            expect(inputKeys, contains(key),
                reason: '${spec.id} "${fixture.name}" input $key');
          }
          for (final String key in fixture.expectedValues.keys) {
            expect(outputKeys, contains(key),
                reason: '${spec.id} "${fixture.name}" output $key');
          }
          for (final MapEntry<String, String> entry
              in fixture.selects.entries) {
            expect(selectKeys, contains(entry.key),
                reason: '${spec.id} "${fixture.name}" select ${entry.key}');
            final CalcInputSpec select =
                spec.inputs.firstWhere((CalcInputSpec i) => i.key == entry.key);
            expect(select.selectOptions, contains(entry.value),
                reason: '${spec.id} "${fixture.name}" option ${entry.value}');
          }
        }
      }
    });

    test('every declared unit resolves and examples sit inside their bounds',
        () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcInputSpec input in spec.inputs) {
          expect(input.units, isNotEmpty, reason: '${spec.id}.${input.key}');
          for (final String unit in input.units) {
            expect(() => unitFor(input.dimension, unit), returnsNormally,
                reason: '${spec.id}.${input.key} unit $unit');
          }
          if (input.exampleValue != null) {
            final double example = input.exampleValue!;
            if (input.minValue != null) {
              expect(example, greaterThanOrEqualTo(input.minValue!),
                  reason: '${spec.id}.${input.key} example below minimum');
            }
            if (input.maxValue != null) {
              expect(example, lessThanOrEqualTo(input.maxValue!),
                  reason: '${spec.id}.${input.key} example above maximum');
            }
            expect(input.exampleUnit, isNotNull,
                reason: '${spec.id}.${input.key} example unit');
            expect(input.units, contains(input.exampleUnit),
                reason: '${spec.id}.${input.key} example unit listed');
          }
        }
        for (final CalcOutputSpec output in spec.outputs) {
          expect(output.units, isNotEmpty, reason: '${spec.id}.${output.key}');
          for (final String unit in output.units) {
            expect(() => unitFor(output.dimension, unit), returnsNormally,
                reason: '${spec.id}.${output.key} unit $unit');
          }
        }
      }
    });
  });

  group('reference fixtures', () {
    test('every fixture reproduces its expected values', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcFixture fixture in spec.fixtures) {
          final CalcOutcome outcome =
              spec.compute(fixture.inputs, fixture.selects);
          fixture.expectedValues.forEach((String key, double expected) {
            final double? actual = outcome.values[key];
            expect(actual, isNotNull,
                reason: '${spec.id} "${fixture.name}" produced no $key');
            final double allowed = fixture.tolerance * expected.abs() + 1e-12;
            expect(actual, closeTo(expected, allowed),
                reason: '${spec.id} "${fixture.name}" $key');
          });
        }
      }
    });

    test('every fixture satisfies its cross-field checks', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcFixture fixture in spec.fixtures) {
          for (final CrossFieldCheck check in spec.crossFieldChecks) {
            expect(check.ok(fixture.inputs, fixture.selects), isTrue,
                reason: '${spec.id} "${fixture.name}": ${check.message}');
          }
        }
      }
    });
  });

  group('PRD gear acceptance example', () {
    test('20/40 teeth at 1500 RPM → 750 RPM with ideal ×2 torque', () {
      final CalculatorSpec spec = calculatorById('c01-gear-ratio')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'driverTeeth': '20',
          'drivenTeeth': '40',
          'driverSpeed': '1500',
        },
        units: const <String, String>{'driverSpeed': 'RPM'},
        outputUnits: const <String, String>{'outputSpeed': 'RPM'},
      );
      expect(run.issues, isEmpty);
      expect(run.isValid, isTrue);
      expect(run.outcome, isNotNull);
      // 1500 RPM in canonical rad/s.
      expect(run.canonicalInputs['driverSpeed'],
          closeTo(157.07963267948966, 1e-9));
      final DisplayedResult speed = run.displayed['outputSpeed']!;
      expect(speed.unit, 'RPM');
      expect(speed.valueInUnit, closeTo(750, 1e-9));
      expect(speed.formatted, '750');
      expect(run.outcome!.values['speedFactor'], closeTo(0.5, 1e-12));
      expect(run.outcome!.values['idealTorqueMultiplier'], closeTo(2, 1e-12));
      expect(run.outcome!.values['speedChangePct'], closeTo(-50, 1e-9));
      expect(run.outcome!.warnings, isNotEmpty,
          reason: 'the idealisation must be stated with the result');
    });

    test('the driver speed round-trips through the unit registry', () {
      expect(roundTripValue('rotationalSpeed', 'RPM', 1500),
          closeTo(1500, 1e-9));
    });
  });

  group('entered-units end-to-end runs', () {
    test('open belt 200/100 at C=300 mm reproduces the fixture in mm and '
        'degrees', () {
      final CalculatorSpec spec = calculatorById('c04-belt-length')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'driverDiameter': '200',
          'drivenDiameter': '100',
          'centreDistance': '300',
        },
        units: const <String, String>{
          'driverDiameter': 'mm',
          'drivenDiameter': 'mm',
          'centreDistance': 'mm',
        },
        selects: const <String, String>{'arrangement': 'Open belt'},
        outputUnits: const <String, String>{
          'beltLength': 'mm',
          'arcWrapDriver': '°',
          'arcWrapDriven': '°',
        },
      );
      expect(run.issues, isEmpty);
      expect(run.isValid, isTrue);
      final DisplayedResult belt = run.displayed['beltLength']!;
      expect(belt.unit, 'mm');
      expect(belt.valueInUnit, closeTo(1079.5722313718024, 1e-6));
      final DisplayedResult driverArc = run.displayed['arcWrapDriver']!;
      expect(driverArc.unit, '°');
      expect(driverArc.valueInUnit, closeTo(199.18813645372092, 1e-9));
      expect(run.displayed['arcWrapDriven']!.valueInUnit,
          closeTo(160.81186354627908, 1e-9));
    });
  });

  group('invalid inputs are rejected', () {
    test('missing required inputs are reported per field', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        final CalcRun run =
            runCalculation(spec, entered: const <String, String>{});
        for (final CalcInputSpec input in spec.inputs) {
          if (!input.required || input.selectOptions != null) continue;
          expect(
            run.issues.any((ValidationIssue i) =>
                i.field == input.key && i.code == ValidationCode.missing),
            isTrue,
            reason: '${spec.id}.${input.key} should be reported missing',
          );
        }
      }
    });

    test('malformed numbers are rejected, not coerced', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        final CalcInputSpec target = _firstNumericInput(spec);
        final CalcRun run =
            runCalculation(spec, entered: <String, String>{target.key: 'abc'});
        expect(
          run.issues.any((ValidationIssue i) =>
              i.field == target.key && i.code == ValidationCode.outOfRange),
          isTrue,
          reason: '${spec.id}.${target.key} = "abc"',
        );
      }
    });

    test('grouped thousands text is refused as malformed, not parsed', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        final CalcInputSpec target = _firstNumericInput(spec);
        final CalcRun run = runCalculation(
            spec, entered: <String, String>{target.key: '1,234,567'});
        expect(
          run.issues.any((ValidationIssue i) =>
              i.field == target.key && i.code == ValidationCode.outOfRange),
          isTrue,
          reason: '${spec.id}.${target.key} = "1,234,567"',
        );
      }
    });

    test('values below an input minimum are rejected', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcInputSpec input in spec.inputs) {
          if (input.minValue == null || input.selectOptions != null) continue;
          final double min = input.minValue!;
          final String raw = min > 0 ? '${min - 1}' : '-1';
          final CalcRun run =
              runCalculation(spec, entered: <String, String>{input.key: raw});
          final ValidationCode expected =
              min > 0 ? ValidationCode.outOfRange : ValidationCode.negative;
          expect(
            run.issues.any((ValidationIssue i) =>
                i.field == input.key && i.code == expected),
            isTrue,
            reason: '${spec.id}.${input.key} = "$raw"',
          );
        }
      }
    });

    test('values above an input maximum are rejected', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcInputSpec input in spec.inputs) {
          if (input.maxValue == null || input.selectOptions != null) continue;
          final String raw = '${input.maxValue! + 1}';
          final CalcRun run =
              runCalculation(spec, entered: <String, String>{input.key: raw});
          expect(
            run.issues.any((ValidationIssue i) =>
                i.field == input.key && i.code == ValidationCode.outOfRange),
            isTrue,
            reason: '${spec.id}.${input.key} = "$raw"',
          );
        }
      }
    });

    test('unknown units are rejected', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        final CalcInputSpec target = _firstNumericInput(spec);
        final CalcRun run = runCalculation(
          spec,
          entered: <String, String>{target.key: '10'},
          units: <String, String>{target.key: 'parsec'},
        );
        expect(
          run.issues.any((ValidationIssue i) =>
              i.field == target.key && i.code == ValidationCode.outOfRange),
          isTrue,
          reason: '${spec.id}.${target.key} unit "parsec"',
        );
      }
    });

    test('unknown select options are rejected', () {
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcInputSpec input in spec.inputs) {
          if (input.selectOptions == null) continue;
          final CalcRun run = runCalculation(
            spec,
            entered: const <String, String>{},
            selects: <String, String>{input.key: 'Not a real option'},
          );
          expect(
            run.issues.any((ValidationIssue i) =>
                i.field == input.key && i.code == ValidationCode.outOfRange),
            isTrue,
            reason: '${spec.id}.${input.key} bogus option',
          );
        }
      }
    });
  });

  group('cross-field checks', () {
    test('c13 hole lower above upper is flagged against the calculator, '
        'not a user field', () {
      final CalculatorSpec spec = calculatorById('c13-fits-tolerances')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'nominalSize': '30',
          'holeUpperDev': '0.01',
          'holeLowerDev': '0.02',
          'shaftUpperDev': '0.003',
          'shaftLowerDev': '0',
        },
        units: const <String, String>{
          'nominalSize': 'mm',
          'holeUpperDev': 'mm',
          'holeLowerDev': 'mm',
          'shaftUpperDev': 'mm',
          'shaftLowerDev': 'mm',
        },
      );
      expect(run.issues, hasLength(1));
      final ValidationIssue issue = run.issues.single;
      expect(issue.code, ValidationCode.implausible);
      expect(issue.field, spec.id,
          reason: 'engine-originated problems name the calculator itself');
    });

    test('c04 centre distance below half the diameter sum is flagged', () {
      final CalculatorSpec spec = calculatorById('c04-belt-length')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'driverDiameter': '50',
          'drivenDiameter': '50',
          'centreDistance': '10',
        },
        units: const <String, String>{
          'driverDiameter': 'mm',
          'drivenDiameter': 'mm',
          'centreDistance': 'mm',
        },
      );
      expect(run.issues, hasLength(1));
      expect(run.issues.single.code, ValidationCode.implausible);
      expect(run.issues.single.field, spec.id);
    });

    test('c06 wall thicker than half the outside diameter is flagged', () {
      final CalculatorSpec spec = calculatorById('c06-pipe-volume')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'outerDiameter': '10',
          'wallThickness': '6',
          'length': '1000',
          'density': '7850',
        },
        units: const <String, String>{
          'outerDiameter': 'mm',
          'wallThickness': 'mm',
          'length': 'mm',
        },
      );
      expect(run.issues, hasLength(1));
      expect(run.issues.single.code, ValidationCode.implausible);
      expect(run.issues.single.field, spec.id);
    });

    test('c09 mean coil not larger than the wire is flagged', () {
      final CalculatorSpec spec = calculatorById('c09-spring-rate')!;
      final CalcRun run = runCalculation(
        spec,
        entered: const <String, String>{
          'wireDiameter': '5',
          'meanCoilDiameter': '4',
          'activeCoils': '8',
          'shearModulus': '77000',
        },
        units: const <String, String>{
          'wireDiameter': 'mm',
          'meanCoilDiameter': 'mm',
        },
      );
      expect(run.issues, hasLength(1));
      expect(run.issues.single.code, ValidationCode.implausible);
      expect(run.issues.single.field, spec.id);
    });
  });

  group('unit round-trip', () {
    test('every declared unit round-trips its dimension', () {
      final Set<String> pairs = <String>{};
      for (final CalculatorSpec spec in kCalculatorRegistry) {
        for (final CalcInputSpec input in spec.inputs) {
          for (final String unit in input.units) {
            pairs.add('${input.dimension}|$unit');
          }
        }
        for (final CalcOutputSpec output in spec.outputs) {
          for (final String unit in output.units) {
            pairs.add('${output.dimension}|$unit');
          }
        }
      }
      expect(pairs, isNotEmpty);
      for (final String pair in pairs) {
        final List<String> parts = pair.split('|');
        for (final double value in const <double>[0.5, 1, 42.7, -2.5]) {
          final double back = roundTripValue(parts[0], parts[1], value);
          expect(back, closeTo(value, 1e-9 * (value.abs() + 1)),
              reason: '$pair at $value');
        }
      }
    });
  });

  group('precision and display', () {
    test('formatted strings come from the single rounding site', () {
      final CalculatorSpec gearSpec = calculatorById('c01-gear-ratio')!;
      final CalcRun gear = runCalculation(
        gearSpec,
        entered: const <String, String>{
          'driverTeeth': '20',
          'drivenTeeth': '40',
          'driverSpeed': '1500',
        },
        units: const <String, String>{'driverSpeed': 'RPM'},
        outputUnits: const <String, String>{'outputSpeed': 'RPM'},
      );
      for (final DisplayedResult result in gear.displayed.values) {
        expect(result.formatted, formatDecimal(result.valueInUnit),
            reason: 'gear output ${result.unit}');
      }
      expect(gear.displayed['outputSpeed']!.formatted, '750');

      final CalculatorSpec beltSpec = calculatorById('c04-belt-length')!;
      final CalcRun belt = runCalculation(
        beltSpec,
        entered: const <String, String>{
          'driverDiameter': '200',
          'drivenDiameter': '100',
          'centreDistance': '300',
        },
        units: const <String, String>{
          'driverDiameter': 'mm',
          'drivenDiameter': 'mm',
          'centreDistance': 'mm',
        },
        outputUnits: const <String, String>{
          'beltLength': 'mm',
          'arcWrapDriver': '°',
          'arcWrapDriven': '°',
        },
      );
      for (final DisplayedResult result in belt.displayed.values) {
        expect(result.formatted, formatDecimal(result.valueInUnit),
            reason: 'belt output ${result.unit}');
      }
      expect(belt.displayed['beltLength']!.formatted, '1079.57');
      expect(belt.displayed['arcWrapDriver']!.formatted, '199.19');
    });
  });

  group('reopening a saved result', () {
    test('entered values round-trip through JSON', () {
      const EnteredFieldValue original =
          EnteredFieldValue(raw: '1500', unit: 'RPM');
      final Map<String, Object?> json = original.toJson();
      expect(json, <String, Object?>{'raw': '1500', 'unit': 'RPM'});
      final EnteredFieldValue? restored = EnteredFieldValue.fromJson(json);
      expect(restored, isNotNull);
      expect(restored!.raw, original.raw);
      expect(restored.unit, original.unit);
    });

    test('malformed stored values are refused, not guessed', () {
      expect(EnteredFieldValue.fromJson(null), isNull);
      expect(
        EnteredFieldValue.fromJson(<String, Object?>{
          'raw': 1500,
          'unit': 'RPM',
        }),
        isNull,
      );
      expect(
        EnteredFieldValue.fromJson(<String, Object?>{'raw': '1500'}),
        isNull,
      );
      expect(EnteredFieldValue.fromJson('1500 RPM'), isNull);
    });
  });
}
