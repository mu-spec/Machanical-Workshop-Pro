/// The measurement-system screen, in both of its contexts.
///
/// **One screen, two entry points**, per decision D6. Inside onboarding it is step
/// 2 of 2 with a back chevron to Welcome and a "Continue" action that commits.
/// Reached from Settings it is a pushed destination with a back chevron and no
/// commit step — the choice is stored as soon as it is made, because there is
/// nothing after it to wait for.
///
/// The two contexts differ only in chrome and commit behaviour; the list, the
/// cards, the illustration and the persistence path are identical. That is the
/// point: onboarding and Settings cannot disagree about what the options are or
/// what is stored, because there is one implementation of each.
///
/// Reference: `Welcome_Units_V2.png` screen 02.
library;

import 'dart:math' as math;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/unit_system.dart';
import '../../onboarding/presentation/onboarding_scaffold.dart';
import 'widgets/equivalent_length_diagram.dart';
import 'widgets/unit_option_card.dart';

/// Floor for the clearance kept between the last control and the Android
/// system navigation controls — the height of the tallest three-button bar.
///
/// Same contract as the welcome screen's `_kSystemNavClearanceFloor`: the real
/// inset wins when the platform reports one; the floor covers the edge-to-edge
/// case where the inset reads zero but the controls still overlay the app.
const double _kSystemNavClearanceFloor = 48.0;

/// How this instance of the screen is being used.
enum UnitsScreenMode {
  /// Inside the onboarding flow: a pending selection and a commit action.
  onboarding,

  /// Reached from Settings: every tap is stored immediately.
  settings,
}

class UnitsScreen extends ConsumerStatefulWidget {
  const UnitsScreen({
    required this.mode,
    this.initialSelection,
    this.onContinue,
    this.onBack,
    super.key,
  });

  final UnitsScreenMode mode;

  /// In onboarding, the selection to start from. Defaults to the stored value, so
  /// a user who already has a preference does not appear to have lost it.
  final UnitSystem? initialSelection;

  /// In onboarding, invoked with the chosen system when Continue is pressed. The
  /// screen does not navigate itself: the flow owns whether there is somewhere to
  /// go, and it must be able to refuse to advance when the save failed.
  final Future<void> Function(UnitSystem system)? onContinue;

  /// In onboarding, invoked by the back chevron. Null in Settings, where the
  /// surrounding destination provides its own back affordance.
  final VoidCallback? onBack;

  @override
  ConsumerState<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends ConsumerState<UnitsScreen> {
  UnitSystem? _selected;

  /// True while a commit is in flight, so the action cannot be pressed twice and
  /// store two different values in a race.
  bool _saving = false;

  /// A save that failed, in words the user can act on. Null when nothing failed.
  String? _failure;

  /// What is shown as selected.
  ///
  /// A tap wins, then an explicitly supplied starting value (onboarding), then the
  /// live stored preference. The stored preference is *watched*, not read once:
  /// an earlier version seeded this field from `ref.read` during the first frame,
  /// which is before the database stream has emitted, so opening Settings → Units
  /// with Imperial stored showed Metric as selected and then never corrected
  /// itself. Showing the wrong stored value is a misrepresentation, not a cosmetic
  /// bug, so the value is derived on every build instead of cached.
  UnitSystem _current() =>
      _selected ?? widget.initialSelection ?? ref.watch(unitSystemProvider);

  Future<void> _select(UnitSystem system) async {
    setState(() {
      _selected = system;
      _failure = null;
    });

    if (widget.mode == UnitsScreenMode.settings) {
      // Settings has nothing to confirm after the choice, so it stores now.
      await _store(system);
    }
  }

  Future<void> _store(UnitSystem system) async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).setUnitSystem(system);
    } on Object {
      // Honest failure: say the choice was not saved. Do not pretend it was, and
      // do not roll the card back — the user can see what they picked and retry.
      if (mounted) {
        setState(() {
          _failure = 'That choice could not be saved. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _continue() async {
    // `read` rather than `watch`: this runs from a callback, outside build.
    final UnitSystem system = _selected ??
        widget.initialSelection ??
        ref.read(unitSystemProvider);
    if (_saving) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      // `await widget.onContinue?.call(...)` is not enough on its own: a null
      // call short-circuits past the await, so the failure branch below would
      // never run for a misconfigured screen and the save error would vanish.
      // The action is the only commit path in onboarding, so it must exist.
      final Future<void> Function(UnitSystem)? commit = widget.onContinue;
      if (commit == null) {
        throw StateError(
          'UnitsScreen in onboarding mode requires an onContinue callback',
        );
      }
      await commit(system);
    } on Object {
      if (mounted) {
        setState(() {
          _failure = 'Your units could not be saved, so setup has not finished. '
              'Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool onboarding = widget.mode == UnitsScreenMode.onboarding;
    final UnitSystem system = _current();

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const EquivalentLengthDiagram(),
        const SizedBox(height: AppSpacing.xl),
        const Text(
          'DEFAULT MEASUREMENT SYSTEM',
          style: AppTypography.fieldSectionLabel,
        ),
        const SizedBox(height: AppSpacing.md),
        // Metric first, matching the approved order and the documented default.
        for (final UnitSystem option in UnitSystem.values) ...<Widget>[
          UnitOptionCard(
            system: option,
            selected: option == system,
            onTap: () => _select(option),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const SizedBox(height: AppSpacing.sm),
        const _Info(),
        if (_failure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Text(
              _failure!,
              style: AppTypography.fieldError,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (onboarding)
          OnboardingAction(
            label: 'Continue',
            busy: _saving,
            onPressed: _continue,
          ),
        // Keeps the last control clear of the system navigation controls: the
        // real inset when the platform reports one, floored at the tallest
        // three-button bar (edge-to-edge devices can report zero while the
        // controls still overlay the app), plus a designed gap above them.
        SizedBox(
          height: math.max(
                MediaQuery.paddingOf(context).bottom,
                _kSystemNavClearanceFloor,
              ) +
              AppSpacing.lg,
        ),
      ],
    );

    if (onboarding) {
      return OnboardingScaffold(
        stepIndex: 1,
        totalSteps: 2,
        onBack: widget.onBack,
        title: 'Choose your units',
        subtitle: 'Select the measurement system you prefer to work with.',
        child: content,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Same back-chevron-and-title bar Settings itself uses, so the two
            // screens read as one section.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.settingsHeaderHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.md,
                  AppSpacing.gutter,
                  AppSpacing.smm,
                ),
                child: Row(
                  children: <Widget>[
                    Semantics(
                      button: true,
                      label: 'Back',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () => context.pop(),
                        borderRadius: BorderRadius.circular(AppRadius.thumbWell),
                        child: const SizedBox(
                          width: AppSpacing.minTouchTarget,
                          height: AppSpacing.minTouchTarget,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 24,
                            color: AppColors.navy900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text('Units', style: AppTypography.pageTitle),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.xs,
                  AppSpacing.gutter,
                  AppSpacing.xxl,
                ),
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The reference's reassurance line under the options.
class _Info extends StatelessWidget {
  const _Info();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: AppColors.ink500,
        ),
        SizedBox(width: AppSpacing.smm),
        Expanded(
          child: Text(
            'You can change this anytime in Settings. Measurements always show '
            'their units.',
            style: AppTypography.welcomeFootnote,
          ),
        ),
      ],
    );
  }
}
