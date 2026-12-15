import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/mechanical_quantities.dart';
import 'package:mwp_workshop/core/units/unit_result.dart';

void main() {
  group('Mass exact conversions', () {
    test('1 lb = 0.45359237 kg exactly', () {
      expect(Mass.pounds(1).kilograms, 0.45359237);
    });

    test('1 oz = 1/16 lb', () {
      expect(Mass.ounces(16).kilograms, closeTo(0.45359237, 1e-15));
    });

    test('kg ↔ g round trip', () {
      expect(Mass.grams(1000).kilograms, 1.0);
      expect(Mass.kilograms(2.5).inGrams, 2500.0);
    });
  });

  group('Force exact conversions', () {
    test('1 lbf = 4.4482216152605 N exactly (definition)', () {
      expect(Force.poundsForce(1).newtons, 4.4482216152605);
    });

    test('kN round trip', () {
      expect(Force.kilonewtons(15).newtons, 15000.0);
      expect(Force.newtons(15000).inKilonewtons, 15.0);
    });

    test('mass and force are distinct types (compile-time distinction)', () {
      // This test documents the type boundary: there is no conversion path
      // from Mass to Force anywhere in core/units.
      final Mass mass = Mass.kilograms(1);
      expect(mass.kilograms, 1.0);
      expect(Force.newtons(9.80665).newtons, closeTo(9.80665, 1e-12));
    });
  });

  group('Pressure exact conversions', () {
    test('1 bar = 100 000 Pa exactly', () {
      expect(Pressure.bar(1).pascals, 100000.0);
    });

    test('MPa ↔ Pa round trip', () {
      expect(Pressure.megapascals(355).pascals, 3.55e8);
      expect(Pressure.pascals(3.55e8).inMegapascals, closeTo(355, 1e-9));
    });

    test('psi derives from the exact lbf and inch definitions', () {
      // 4.4482216152605 N / (0.0254 m)² = 6894.757293168361… Pa.
      expect(Pressure.psi(1).pascals, closeTo(6894.757293168361, 1e-9));
    });

    test('kPa round trip', () {
      expect(Pressure.kilopascals(250).inKilopascals, 250.0);
    });
  });

  group('Unit parsers', () {
    test('mass symbols', () {
      expect(parseMassUnit('lb').valueOrNull, MassUnit.pound);
      expect(parseMassUnit('KG').valueOrNull, MassUnit.kilogram);
      expect(parseMassUnit('stone').errorOrNull, UnitErrorCode.unknownUnit);
      expect(parseMassUnit('').errorOrNull, UnitErrorCode.empty);
    });

    test('force symbols', () {
      expect(parseForceUnit('kN').valueOrNull, ForceUnit.kilonewton);
      expect(parseForceUnit('n').valueOrNull, ForceUnit.newton);
      expect(parseForceUnit('kgf').errorOrNull, UnitErrorCode.unknownUnit);
    });

    test('pressure symbols', () {
      expect(parsePressureUnit('MPa').valueOrNull, PressureUnit.megapascal);
      expect(parsePressureUnit('bar').valueOrNull, PressureUnit.bar);
      expect(parsePressureUnit('atm').errorOrNull, UnitErrorCode.unknownUnit);
    });
  });

  group('inUnit round trips', () {
    test('every MassUnit round-trips', () {
      for (final MassUnit unit in MassUnit.values) {
        expect(Mass.inUnit(3.5, unit).inUnit(unit), closeTo(3.5, 1e-9));
      }
    });

    test('every ForceUnit round-trips', () {
      for (final ForceUnit unit in ForceUnit.values) {
        expect(Force.inUnit(7.25, unit).inUnit(unit), closeTo(7.25, 1e-9));
      }
    });

    test('every PressureUnit round-trips', () {
      for (final PressureUnit unit in PressureUnit.values) {
        expect(Pressure.inUnit(12.75, unit).inUnit(unit), closeTo(12.75, 1e-9));
      }
    });
  });
}
