/// The measurement systems this app supports, and the vocabulary that names them.
///
/// **What this is.** A typed preference. It records which system the user wants
/// the app to speak in. It does *not* convert anything, because in Phase 01
/// nothing dimensional exists to convert — projects carry a name and two
/// timestamps. Claiming otherwise would be a lie about what the code does.
///
/// The reference for this screen (`Welcome_Units_V2.png`, screen 02) names the
/// units each system covers. Those names are quoted here because they are part of
/// the approved copy, not because this file does arithmetic with them.
///
/// Engineering conversion, canonical quantity storage and rounding are an
/// explicit prerequisite for the first module that measures something. They are
/// **not** built here; see `docs/phase-01/technical-debt.md`, TD-007.
library;

/// The two measurement systems offered by onboarding and by Settings.
///
/// The database stores [storageValue]; nothing else may be written to the column.
enum UnitSystem {
  /// Millimetres, kilograms, newtons.
  metric(
    storageValue: 'metric',
    label: 'Metric (SI)',
    description: 'Millimeters, kilograms and newtons.',
    chips: <String>['mm', 'kg', 'N'],
  ),

  /// Inches, pounds, pound-force.
  imperial(
    storageValue: 'imperial',
    label: 'Imperial',
    description: 'Inches, pounds and pound-force.',
    chips: <String>['in', 'lb', 'lbf'],
  );

  const UnitSystem({
    required this.storageValue,
    required this.label,
    required this.description,
    required this.chips,
  });

  /// Exactly what goes into `app_settings.unit_system`. Never a UI string.
  final String storageValue;

  /// The approved option title.
  final String label;

  /// The approved option subtitle.
  final String description;

  /// The three unit symbols the approved reference shows beside the option.
  final List<String> chips;

  /// The default for a fresh install and for any unrecognised stored value.
  ///
  /// Metric, per the approved order and the owner's decision. Chosen explicitly
  /// rather than by `values.first` so reordering the enum cannot silently change
  /// a user-visible default.
  static const UnitSystem fallback = UnitSystem.metric;

  /// Parses a stored value back to an enum, falling back rather than throwing.
  ///
  /// A database written by a future version, or corrupted, must not crash the app
  /// on launch. An unrecognised value is treated as "no preference recorded" and
  /// the documented default applies — which is honest, because the alternative is
  /// inventing a third state the UI cannot display.
  static UnitSystem fromStorage(String? stored) {
    if (stored == null) return fallback;
    for (final UnitSystem system in UnitSystem.values) {
      if (system.storageValue == stored) return system;
    }
    return fallback;
  }
}

/// An immutable snapshot of the stored preferences.
///
/// Returned by the repository so screens never see a Drift row. Equality is by
/// value, which is what lets a widget test assert that a save actually changed
/// something rather than merely re-emitting.
class AppSettingsSnapshot {
  const AppSettingsSnapshot({
    required this.unitSystem,
    required this.onboardingCompleted,
  });

  /// What a fresh install has before anything is written.
  static const AppSettingsSnapshot initial = AppSettingsSnapshot(
    unitSystem: UnitSystem.fallback,
    onboardingCompleted: false,
  );

  final UnitSystem unitSystem;

  /// True once the welcome flow has been finished or skipped.
  final bool onboardingCompleted;

  AppSettingsSnapshot copyWith({
    UnitSystem? unitSystem,
    bool? onboardingCompleted,
  }) {
    return AppSettingsSnapshot(
      unitSystem: unitSystem ?? this.unitSystem,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingsSnapshot &&
          other.unitSystem == unitSystem &&
          other.onboardingCompleted == onboardingCompleted);

  @override
  int get hashCode => Object.hash(unitSystem, onboardingCompleted);

  @override
  String toString() => 'AppSettingsSnapshot(${unitSystem.name}, '
      'onboardingCompleted: $onboardingCompleted)';
}
