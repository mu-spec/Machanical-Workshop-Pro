import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/identify/domain/belt_lengths.dart';

/// The ISO 4184 documented convention constants:
/// classical A/B/C: Ld = Li + 30/43/56 mm; Lo = Li + 50/69/88 mm;
/// narrow SPZ/SPA/SPB/SPC: Lw = Li + 38/45/60/83 mm; Lo = Li + 51/63/82/113 mm.
/// These are the source tables' published relationships for the compiled
/// profiles — a documented convention, never an exact physical measurement.
void main() {
  const double toleranceM = 0.0001; // 0.1 mm

  double mmToM(double mm) => mm * 0.001;

  test('classical A: Li → Ld/Lp and Lo follow the published factors', () {
    expect(
      BeltLengthConversion.convert(
        profile: 'A', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.effective, valueM: mmToM(1000),
      ),
      closeTo(mmToM(1030), toleranceM),
    );
    expect(
      BeltLengthConversion.convert(
        profile: 'A', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.pitch, valueM: mmToM(1000),
      ),
      closeTo(mmToM(1030), toleranceM),
    );
    expect(
      BeltLengthConversion.convert(
        profile: 'A', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.outside, valueM: mmToM(1000),
      ),
      closeTo(mmToM(1050), toleranceM),
    );
  });

  test('narrow SPB: Li → Lw/Ld and Lo follow the published factors', () {
    expect(
      BeltLengthConversion.convert(
        profile: 'SPB', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.effective, valueM: mmToM(1000),
      ),
      closeTo(mmToM(1060), toleranceM),
    );
    expect(
      BeltLengthConversion.convert(
        profile: 'SPB', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.outside, valueM: mmToM(1000),
      ),
      closeTo(mmToM(1082), toleranceM),
    );
  });

  test('Lo → Li inverts the inside conversion exactly', () {
    final double li = BeltLengthConversion.convert(
      profile: 'SPC', from: BeltLengthConvention.outside,
      to: BeltLengthConvention.inside, valueM: mmToM(2500),
    )!;
    expect(li, closeTo(mmToM(2500 - 113), toleranceM));
  });

  test('Lo → Lw: narrow SPC — the outside face is 30 mm beyond Lw', () {
    expect(
      BeltLengthConversion.convert(
        profile: 'SPC', from: BeltLengthConvention.outside,
        to: BeltLengthConvention.effective, valueM: mmToM(2500),
      ),
      closeTo(mmToM(2500 - 30), toleranceM),
    );
  });

  test('Li → Lw is a 38/45/60/83 mm positive shift across narrow profiles', () {
    final Map<String, double> expected = <String, double>{
      'SPZ': 38, 'SPA': 45, 'SPB': 60, 'SPC': 83,
    };
    expected.forEach((String profile, double offsetMm) {
      expect(
        BeltLengthConversion.convert(
          profile: profile, from: BeltLengthConvention.inside,
          to: BeltLengthConvention.effective, valueM: mmToM(1000),
        ),
        closeTo(mmToM(1000 + offsetMm), toleranceM),
        reason: profile,
      );
    });
  });

  test('effective and pitch are the same line for every compiled section (documented convention)', () {
    for (final BeltSectionLengths s in kBeltSectionLengths.values) {
      final double? effective = BeltLengthConversion.convert(
        profile: s.profile, from: BeltLengthConvention.inside,
        to: BeltLengthConvention.effective, valueM: mmToM(1000),
      );
      final double? pitch = BeltLengthConversion.convert(
        profile: s.profile, from: BeltLengthConvention.inside,
        to: BeltLengthConvention.pitch, valueM: mmToM(1000),
      );
      expect(effective, equals(pitch), reason: s.profile);
    }
  });

  test('unknown profiles refuse honestly, never guess', () {
    expect(
      BeltLengthConversion.convert(
        profile: 'Z', // not compiled in this build
        from: BeltLengthConvention.inside, to: BeltLengthConvention.outside,
        valueM: mmToM(1000),
      ),
      isNull,
    );
  });

  test('non-finite values refuse honestly', () {
    expect(
      BeltLengthConversion.convert(
        profile: 'A', from: BeltLengthConvention.inside,
        to: BeltLengthConvention.outside, valueM: double.nan,
      ),
      isNull,
    );
  });
}
