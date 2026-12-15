/// Belt length conversions per ISO 4184:2025 (classical and narrow V-belts,
/// lengths in datum system).
///
/// **What a belt length means.** A V-belt's physical circumference is measured
/// along three distinct lines in the cross-section:
///
///  * **Inside length (Li)** — along the *inner* (bottom) face. This is the
///    designation basis of classical belts (Z/A/B/C/D/E).
///  * **Effective / datum / pitch length (Lw / Ld / Lp)** — along the neutral
///    axis (the line where the reinforcing cords sit; the belt neither
///    stretches nor compresses there). This is the designation basis of
///    narrow belts (SPZ/SPA/SPB/SPC) and the standard measurement basis
///    everywhere else. ISO 4184 treats Lw/Ld/Lp as the same line.
///  * **Outside length (Lo)** — along the *top* face.
///
/// The published relationship factors for the catalogue's compiled profiles
/// (classical A/B/C: Ld = Li + 30/43/56 mm and Lo = Li + 50/69/88 mm; narrow
/// SPZ/SPA/SPB/SPC: Lw = Li + 38/45/60/83 mm and Lo = Li + 51/63/82/113 mm).
/// These are the documented convention factors from the ISO 4184:2025 /
/// DIN 7753 tables and the cited manufacturer tables — not universal law;
/// the geometric identity `Lo − Li ≈ 2π × h` (h = section height) cross-checks
/// them within ~1 mm, which is why the constants are published in whole
/// millimetres as a documented approximation, never as an exact physical
/// measurement.
///
/// **What this module does not do.** It does not compute drive lengths
/// (centre distance → pitch length), does not size a pulley, and does not
/// tell you whether a belt fits a worn pulley or a drive. It answers exactly
/// one question: "what is this length on a different basis, for this profile?"
///
/// Pure Dart.
library;

/// The four length conventions the finder can declare. The metric narrow
/// family publishes effective/datum/pitch lengths as synonyms (Lw ≡ Ld ≡ Lp);
/// the classical family publishes inside length.
enum BeltLengthConvention {
  inside,
  outside,
  effective,
  pitch;

  /// The stable string the form and the catalogue write.
  String get storageValue => switch (this) {
        BeltLengthConvention.inside => 'inside',
        BeltLengthConvention.outside => 'outside',
        BeltLengthConvention.effective => 'effective',
        BeltLengthConvention.pitch => 'pitch',
      };

  /// The short label for display, e.g. "Li", "Lo", "Lw", "Lp".
  String get shortLabel => switch (this) {
        BeltLengthConvention.inside => 'Li',
        BeltLengthConvention.outside => 'Lo',
        BeltLengthConvention.effective => 'Lw',
        BeltLengthConvention.pitch => 'Lp',
      };

  /// The full label for display, e.g. "Inside length".
  String get label => switch (this) {
        BeltLengthConvention.inside => 'Inside length',
        BeltLengthConvention.outside => 'Outside length',
        BeltLengthConvention.effective => 'Effective length',
        BeltLengthConvention.pitch => 'Pitch length',
      };

  static BeltLengthConvention? tryParse(String? value) {
    if (value == null) return null;
    final String v = value.trim().toLowerCase();
    for (final BeltLengthConvention c in BeltLengthConvention.values) {
      if (c.storageValue == v) return c;
    }
    return null;
  }
}

/// One compiled section's length relationships.
class BeltSectionLengths {
  const BeltSectionLengths({
    required this.profile,
    required this.heightMm,
    required this.effectiveOffsetMm,
    required this.outsideOffsetMm,
    required this.isClassical,
  });

  /// Profile designation as compiled in the catalogue (`SPZ`, `A`, …).
  final String profile;

  /// Section height in millimetres (the ISO 4183 datum).
  final double heightMm;

  /// The effective/datum/pitch length exceeds the inside length by this much
  /// (classical Ld = Li + 30/43/56 mm; narrow Lw = Li + 38/45/60/83 mm) — a
  /// documented convention factor, never an exact physical measurement.
  final double effectiveOffsetMm;

  /// The outside length exceeds the inside length by this much.
  final double outsideOffsetMm;

  /// Classical (wide) sections are published by inside length; narrow
  /// sections are published by effective/datum length.
  final bool isClassical;

}

/// The verified constant table for the profiles this app compiles.
///
/// Keys are catalogue profile designations, exactly as they appear in the
/// belt records. A profile absent from this table is not convertible — the
/// finder must not invent a relationship.
///
/// **Honesty framing for these factors.** The offsets below are the
/// *documented convention factors* published for the compiled profiles in
/// the ISO 4184:2025 / DIN 7753 tables and the cited manufacturer tables —
/// they are not universal physical laws, and they are conventions, not
/// manufacturer-agnostic measurements:
///
///  * they describe the designation-basis relationship the source tables
///    publish (inside → effective/datum → outside), in whole millimetres;
///  * they are not a guarantee of any particular belt's actual construction —
///    factory-to-factory tolerance, cord layout and finish vary, and a
///    manufacturer's own table is authoritative for ordering;
///  * narrow and classical sections are not interchangeable (same top width,
///    different heights and groove fits) — never substitute one for the other;
///  * effective/datum/pitch are treated here as the same line exactly as the
///    source conventions treat them, not as a physical law of the belt.
///
/// Whole-millimetre offsets are used (not decimals) so a conversion reports
/// the published convention honestly rather than implying sub-millimetre
/// precision the source tables do not claim.
const Map<String, BeltSectionLengths> kBeltSectionLengths = <String, BeltSectionLengths>{
  'SPZ': BeltSectionLengths(
    profile: 'SPZ', heightMm: 8, effectiveOffsetMm: 38, outsideOffsetMm: 51,
    isClassical: false),
  'SPA': BeltSectionLengths(
    profile: 'SPA', heightMm: 10, effectiveOffsetMm: 45, outsideOffsetMm: 63,
    isClassical: false),
  'SPB': BeltSectionLengths(
    profile: 'SPB', heightMm: 13, effectiveOffsetMm: 60, outsideOffsetMm: 82,
    isClassical: false),
  'SPC': BeltSectionLengths(
    profile: 'SPC', heightMm: 18, effectiveOffsetMm: 83, outsideOffsetMm: 113,
    isClassical: false),
  'A': BeltSectionLengths(
    profile: 'A', heightMm: 8, effectiveOffsetMm: 30, outsideOffsetMm: 50,
    isClassical: true),
  'B': BeltSectionLengths(
    profile: 'B', heightMm: 11, effectiveOffsetMm: 43, outsideOffsetMm: 69,
    isClassical: true),
  'C': BeltSectionLengths(
    profile: 'C', heightMm: 14, effectiveOffsetMm: 56, outsideOffsetMm: 88,
    isClassical: true),
};

/// The conversion service used by the Belt Finder.
///
/// The offsets are documented convention factors, so a conversion is a plain
/// addition — arithmetic is deterministic, and the result is reported as a
/// documented convention, not a measurement. No rounding happens here —
/// rounding is a display concern.
class BeltLengthConversion {
  const BeltLengthConversion._();

  /// Whether [profile] has a compiled length relationship.
  static bool isConvertible(String profile) =>
      kBeltSectionLengths.containsKey(profile.trim().toUpperCase());

  /// The section's length relationships, or null when not compiled.
  static BeltSectionLengths? section(String? profile) {
    if (profile == null) return null;
    return kBeltSectionLengths[profile.trim().toUpperCase()];
  }

  /// Converts [valueM] from [from] to [to] for [profile].
  ///
  /// Returns null — never a guess — when the profile is unknown or [valueM]
  /// is not finite. Otherwise returns the value in the target convention.
  static double? convert({
    required String profile,
    required BeltLengthConvention from,
    required BeltLengthConvention to,
    required double valueM,
  }) {
    if (!valueM.isFinite) return null;
    final BeltSectionLengths? s = section(profile);
    if (s == null) return null;

    // The neutral basis (effective/datum/pitch) and the inside/outside lines
    // sit on the same cross-section, so values move between bases with the
    // published offsets. Effective and pitch are the same line for every
    // compiled section, so they are interchangeable here.
    final double inside;
    switch (from) {
      case BeltLengthConvention.inside:
        inside = valueM;
      case BeltLengthConvention.outside:
        inside = valueM - s.outsideOffsetMm * 0.001;
      case BeltLengthConvention.effective:
      case BeltLengthConvention.pitch:
        inside = valueM - s.effectiveOffsetMm * 0.001;
    }

    switch (to) {
      case BeltLengthConvention.inside:
        return inside;
      case BeltLengthConvention.outside:
        return inside + s.outsideOffsetMm * 0.001;
      case BeltLengthConvention.effective:
      case BeltLengthConvention.pitch:
        return inside + s.effectiveOffsetMm * 0.001;
    }
  }

}
