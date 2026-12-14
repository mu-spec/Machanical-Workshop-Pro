/// The chrome shared by the two onboarding steps.
///
/// Reference: `Welcome_Units_V2.png` — header with brand lockup and Skip, a two-bar
/// step indicator, then a large title and subtitle over the step's own content.
///
/// Written once so Welcome and Units cannot drift apart in title size, indicator
/// geometry or gutters, the same reason `ProjectsScaffold` exists.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    required this.stepIndex,
    required this.totalSteps,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
    this.onSkip,
    super.key,
  });

  /// Zero-based index of the current step.
  final int stepIndex;
  final int totalSteps;

  final String title;
  final String subtitle;
  final Widget child;

  /// Shown as a leading chevron when present. Null on step 1: there is nowhere
  /// back to, and an affordance that does nothing is exactly what this project
  /// forbids.
  final VoidCallback? onBack;

  /// The header's Skip action. Null on Units, where the only exits are Back and
  /// Continue — an unexplained second escape hatch on the step that stores data
  /// would be ambiguous.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(onBack: onBack, onSkip: onSkip),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.md,
                  AppSpacing.gutter,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _StepIndicator(
                      active: stepIndex,
                      total: totalSteps,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // Allowed to wrap. At 320dp and 200% the two-line headline
                    // becomes four lines and the layout grows; ellipsising it
                    // would cut an approved sentence in half.
                    Text(title, style: AppTypography.welcomeHeadline),
                    const SizedBox(height: AppSpacing.smm),
                    Text(subtitle, style: AppTypography.welcomeSubhead),
                    const SizedBox(height: AppSpacing.xl),
                    child,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack, required this.onSkip});

  final VoidCallback? onBack;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.smm,
      ),
      child: Row(
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            Semantics(
              button: true,
              label: 'Back',
              excludeSemantics: true,
              child: InkWell(
                onTap: onBack,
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
          ] else
            // Flexible, not fixed: the lockup is the only element in this row that
            // is content the user does not need to act on, so when 200% text makes
            // the row too wide it is the one that gives way. Skip stays whole —
            // clipping the escape hatch is how a user gets stuck on screen one.
            const Flexible(child: _BrandLockup()),
          const Spacer(),
          if (onSkip != null)
            Semantics(
              button: true,
              label: 'Skip',
              excludeSemantics: true,
              child: InkWell(
                onTap: onSkip,
                borderRadius: BorderRadius.circular(AppRadius.thumbWell),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      'Skip',
                      style: AppTypography.fieldValue.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.blue600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Logo mark plus the two-line wordmark, as the reference shows it.
class _BrandLockup extends StatelessWidget {
  const _BrandLockup();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // The approved logo mark, the same asset and renderer Home's header
        // uses, so the mark is identical on both screens.
        SvgPicture.asset(
          'assets/images/logo-mark.svg',
          width: 34,
          height: 34,
          semanticsLabel: 'Mechanical Workshop Pro',
        ),
        const SizedBox(width: AppSpacing.smm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Mechanical',
                style: AppTypography.eyebrow.copyWith(
                  color: AppColors.navy900,
                  letterSpacing: -0.1,
                  fontSize: 13,
                ),
              ),
              Text(
                'Workshop Pro',
                style: AppTypography.eyebrow.copyWith(
                  color: AppColors.navy900,
                  letterSpacing: -0.1,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The `1 / 2` indicator: one bar per step, filled up to the current one.
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.active, required this.total});

  final int active;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Read as a position, not as two coloured rectangles.
      label: 'Step ${active + 1} of $total',
      excludeSemantics: true,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < total; i++) ...<Widget>[
            Container(
              width: 30,
              height: 3,
              decoration: BoxDecoration(
                color: i <= active ? AppColors.stepActive : AppColors.stepInactive,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (i != total - 1) const SizedBox(width: AppSpacing.sm),
          ],
          const SizedBox(width: AppSpacing.md),
          Text(
            '${active + 1} / $total',
            style: AppTypography.eyebrow.copyWith(
              color: AppColors.ink500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// The full-width primary action: gradient fill, white bold label, optional
/// progress. One implementation shared by Welcome's "Get started" and Units'
/// "Continue" so their heights and radii cannot diverge.
class OnboardingAction extends StatelessWidget {
  const OnboardingAction({
    required this.label,
    required this.onPressed,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  /// While true the button is inert and shows a spinner. Prevents a double tap
  /// from committing twice.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final bool enabled = !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.7,
        child: Container(
          height: AppSpacing.onboardingActionHeight,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
            ),
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x2200508F),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        // The label may wrap onto a second line at 200% text; the
                        // button grows with it instead of clipping the words or
                        // pushing the arrow off the edge.
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              label,
                              style: AppTypography.actionLabel,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.smm),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: AppColors.white,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
