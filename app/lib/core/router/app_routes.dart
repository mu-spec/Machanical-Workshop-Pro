/// Route names and paths, in one place.
///
/// Batch 1 implements Home plus honest intermediate destinations. The paths for
/// Tools, Projects, Library and Settings exist so navigation is real and the
/// architecture does not have to be rewritten later — but each resolves to a
/// clearly-labelled not-yet-available screen, never to a fake feature.
library;

abstract final class AppRoutes {
  // Implemented in Batch 1.
  static const String home = '/';
  static const String projects = '/projects';
  static const String tools = '/tools';
  static const String library = '/library';
  static const String settings = '/settings';
  static const String notifications = '/notifications';

  /// Task-card destinations. They are real routes with an honest placeholder
  /// body — the cards are navigation, not decoration.
  static const String findPart = '/find-part';
  static const String fabricate = '/fabricate';
  static const String diagnose = '/diagnose';

  /// Future-phase paths, reserved. Nothing in Batch 1 navigates to these, and
  /// no screen is registered for them, so they cannot be reached by accident.
  static const String bearingFinder = '/tools/bearing-finder';
  static const String calculators = '/tools/calculators';
  static const String fabricationStudio = '/tools/fabrication-studio';
  static const String machineDoctor = '/tools/machine-doctor';
}
