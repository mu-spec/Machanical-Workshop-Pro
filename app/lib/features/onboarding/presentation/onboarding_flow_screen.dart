/// Hosts the two onboarding steps and owns every decision about leaving them.
///
/// A single screen with an internal step rather than two routes, deliberately:
/// going "back" from Units to Welcome must not destroy the flow's state, and an
/// external back gesture must not escape into Home without recording completion —
/// which would show onboarding again on the next launch. One host makes that
/// contract easy to state, and it means the whole flow is one widget-testable
/// unit.
///
/// Navigation into and out of onboarding is the router's job, not this screen's;
/// this screen reports a [VoidCallback] outcome through [onFinished] and the caller
/// decides where Home is.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../settings/domain/unit_system.dart';
import '../../settings/presentation/units_screen.dart';
import '../application/onboarding_flow.dart';
import 'welcome_screen.dart';

class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({
    required this.onFinished,
    this.initialUnitSystem,
    super.key,
  });

  /// Invoked once, after completion has been stored successfully. The caller
  /// navigates to Home. Never invoked when the save failed.
  final VoidCallback onFinished;

  /// The stored selection, so the Units step starts from it rather than resetting
  /// a returning user's preference to the default.
  final UnitSystem? initialUnitSystem;

  @override
  ConsumerState<OnboardingFlowScreen> createState() =>
      _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  /// 0 = Welcome, 1 = Units.
  int _step = 0;

  late final OnboardingFlow _flow =
      OnboardingFlow(ref.read(settingsRepositoryProvider));

  /// True while a skip is being written, so a second tap cannot start a second
  /// write.
  bool _busy = false;

  /// A failure that applies to the whole flow (a failed Skip), as opposed to one
  /// raised inside the Units step which that screen reports itself.
  String? _failure;

  Future<void> _skip() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final OnboardingOutcome outcome = await _flow.skip();
    if (!mounted) return;
    switch (outcome) {
      case OnboardingSucceeded():
        widget.onFinished();
      case OnboardingFailed():
        // Completion was NOT recorded, so the user stays here and is told.
        // Advancing anyway would show onboarding again next launch with no
        // explanation.
        setState(() {
          _busy = false;
          _failure = 'Setup could not be saved on this device. Please try again.';
        });
    }
  }

  Future<void> _continue(UnitSystem system) async {
    final OnboardingOutcome outcome = await _flow.finish(system);
    if (!mounted) return;
    switch (outcome) {
      case OnboardingSucceeded():
        widget.onFinished();
      case OnboardingFailed():
        // Rethrown into the Units screen's own error handling, which shows an
        // inline message under the options rather than a detached banner.
        throw Exception('onboarding save failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 1) {
      return UnitsScreen(
        mode: UnitsScreenMode.onboarding,
        initialSelection: widget.initialUnitSystem,
        onContinue: _continue,
        // Back returns to Welcome, not out of the flow. The flow's state is
        // preserved because this host is not disposed.
        onBack: () => setState(() => _step = 0),
      );
    }

    return Stack(
      children: <Widget>[
        WelcomeScreen(
          onGetStarted: () => setState(() => _step = 1),
          onSkip: _skip,
        ),
        if (_failure != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: const Color(0xFFB42318),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _failure!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_busy)
          const Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(color: Color(0x11000000)),
            ),
          ),
      ],
    );
  }
}
