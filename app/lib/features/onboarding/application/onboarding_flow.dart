/// The rules of the optional welcome flow, in one place and testable.
///
/// Written as a plain class rather than inside a widget for one reason: the
/// important behaviour here is *what gets persisted and in what order*, and that
/// must be verifiable without pumping a frame.
///
/// The three exits differ, and the difference is the point:
///   * **Skip** records completion only. It must not touch a stored unit system —
///     a user who set Imperial in a previous install and then reinstalled the
///     onboarding would not expect Skip to silently flip them to Metric.
///   * **Get started** writes nothing. It is navigation.
///   * **Continue** stores the chosen system *and* completion in a single
///     statement, so the app can never end up "onboarded" with the wrong units.
///     If that statement fails, completion is not recorded and the flow says so.
library;

import '../../../data/repositories/settings_repository.dart';
import '../../settings/domain/unit_system.dart';

/// What a flow action did, so the caller can decide whether to navigate.
///
/// A sealed result rather than a bare bool: "saved", "already done" and "failed"
/// are different states, and only one of them permits leaving the flow.
sealed class OnboardingOutcome {
  const OnboardingOutcome();
}

/// The preference was stored; it is safe to open Home.
class OnboardingSucceeded extends OnboardingOutcome {
  const OnboardingSucceeded();
}

/// The write failed. The caller must stay in the flow and tell the user.
class OnboardingFailed extends OnboardingOutcome {
  const OnboardingFailed(this.cause);

  final Object cause;
}

class OnboardingFlow {
  const OnboardingFlow(this._repository);

  final SettingsRepository _repository;

  /// Skip: mark onboarding finished, preserving any stored unit system.
  ///
  /// `completeOnboarding` on the repository writes completion only; the unit
  /// column is left exactly as it was, or seeded with the documented default if
  /// no row existed at all.
  Future<OnboardingOutcome> skip() async {
    try {
      await _repository.completeOnboarding();
      return const OnboardingSucceeded();
    } on Object catch (error) {
      return OnboardingFailed(error);
    }
  }

  /// Continue on the Units step: store the choice and completion together.
  Future<OnboardingOutcome> finish(UnitSystem system) async {
    try {
      await _repository.completeOnboardingWithUnit(system);
      return const OnboardingSucceeded();
    } on Object catch (error) {
      return OnboardingFailed(error);
    }
  }
}
