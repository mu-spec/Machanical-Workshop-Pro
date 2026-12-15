/// Step 1 of the optional welcome flow.
///
/// Reference: `Welcome_Units_V2.png` screen 01, which is **owner-accepted**, not a
/// proposal. Layout, copy and hierarchy follow it: brand lockup and Skip, step
/// indicator, two-line headline, subhead, hero card, three benefit rows, primary
/// action, offline reassurance.
///
/// **The hero is an authorised composition, not artwork.** The reference shows a
/// single photographic plate of a bearing, a conical reducer and a blue motor on a
/// blueprint ground. No such asset exists in any manifest, and decision D2
/// authorised composing the three existing approved renders instead. They are
/// fitted by their **alpha bounds**, not their frames, because the app already
/// learned (Batch 1, `AppSizes.artworkFrame*`) that these three source images have
/// different visible extents — a shared frame makes the motor read small. The
/// composition is reported as an adaptation of the reference; final visual
/// approval remains the owner's.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/icon_tile.dart';
import 'onboarding_scaffold.dart';

/// Floor for the clearance kept between the last content and the Android
/// system navigation controls: the height of the tallest three-button bar.
///
/// The real inset is used whenever the platform reports one; the floor exists
/// because an edge-to-edge device can report zero while the controls still
/// overlay the app, and in that case the footer would otherwise sit under the
/// buttons. See the trailing [SizedBox] in [WelcomeScreen.build].
const double _kSystemNavClearanceFloor = 48.0;

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    required this.onGetStarted,
    required this.onSkip,
    super.key,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepIndex: 0,
      totalSteps: 2,
      onSkip: onSkip,
      title: 'Your workshop, in your pocket.',
      subtitle: 'One place to identify, design, fabricate and maintain.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _WorkspaceHero(),
          const SizedBox(height: AppSpacing.xl),
          const _BenefitRow(
            icon: Icons.search_rounded,
            title: 'Find the right part',
            body: 'Mechanical parts and references',
          ),
          const SizedBox(height: AppSpacing.lg),
          const _BenefitRow(
            icon: Icons.handyman_outlined,
            title: 'Plan your fabrication',
            body: 'Patterns, calculations and cutting',
          ),
          const SizedBox(height: AppSpacing.lg),
          const _BenefitRow(
            icon: Icons.folder_outlined,
            title: 'Manage your workshop',
            body: 'Projects and technical records',
          ),
          const SizedBox(height: AppSpacing.xxl),
          OnboardingAction(label: 'Get started', onPressed: onGetStarted),
          const SizedBox(height: AppSpacing.lg),
          const _OfflineNote(),
          // System-navigation clearance for the primary action and footer:
          // the real inset when the platform reports one, floored at the
          // tallest three-button bar so the pair cannot end up under the
          // controls on a device that reports no inset, plus a designed gap
          // above the controls either way.
          SizedBox(
            height: math.max(
                  MediaQuery.paddingOf(context).bottom,
                  _kSystemNavClearanceFloor,
                ) +
                AppSpacing.lg,
          ),
        ],
      ),
    );
  }
}

/// The hero card: approved gradient ground, drafting grid, three approved renders,
/// and the reference's overlay label.
class _WorkspaceHero extends StatelessWidget {
  const _WorkspaceHero();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'A bearing, a fabricated reducer and an electric motor.',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Height derived from the available width so the composition keeps its
          // proportions at 320dp and at 412dp rather than cropping.
          final double height = constraints.maxWidth * AppSpacing.welcomeHeroAspect;
          return Container(
            height: height,
            decoration: BoxDecoration(
              // The approved card gradient, the same token Home's task cards use.
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.cardGradient,
                stops: AppColors.cardGradientStops,
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: <Widget>[
                // Drafting grid, at the strength the approved still composites it.
                const Positioned.fill(
                  child: IgnorePointer(
                    child: _HeroGrid(),
                  ),
                ),
                // Subjects, positioned to mirror the reference: bearing left and
                // low, reducer centre and slightly higher, motor right and low.
                Positioned(
                  left: -height * 0.10,
                  bottom: -height * 0.12,
                  child: _Render(
                    asset: 'assets/images/hero-find-a-part.webp',
                    // Subject sizes derived from the same measured alpha bounds
                    // Batch 1 recorded (88.0% / 75.8% / 77.0%). The reducer is
                    // deliberately a little smaller than the bearing, matching
                    // the approved ratio rather than a uniform scale.
                    subject: height * 0.74,
                    visible: 0.880,
                  ),
                ),
                Positioned(
                  left: height * 0.30,
                  bottom: height * 0.02,
                  child: _Render(
                    asset: 'assets/images/hero-fabricate.webp',
                    subject: height * 0.70,
                    visible: 0.758,
                  ),
                ),
                Positioned(
                  right: -height * 0.14,
                  bottom: -height * 0.10,
                  child: _Render(
                    asset: 'assets/images/hero-diagnose.webp',
                    subject: height * 0.73,
                    visible: 0.770,
                  ),
                ),
                // A soft anchor at the foot, so the objects sit on something
                // instead of floating, exactly as the reference's gradient does.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.cardAnchor.withValues(alpha: 0),
                          AppColors.cardAnchor.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: AppSpacing.lg,
                  bottom: AppSpacing.md,
                  child: Text(
                    'MECHANICAL WORKSPACE',
                    style: AppTypography.heroOverlayLabel,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One approved render, scaled so its **visible subject** lands at a predictable
/// size. `visible` is the measured fraction of the frame the subject occupies.
class _Render extends StatelessWidget {
  const _Render({
    required this.asset,
    required this.subject,
    required this.visible,
  });

  final String asset;

  /// The size the *visible subject* should occupy on screen.
  final double subject;

  /// The fraction of the source frame the subject actually occupies, measured
  /// from alpha bounds. Dividing by it converts a subject size into the frame
  /// size that produces it — which is the whole reason these three images cannot
  /// share one frame size.
  final double visible;

  @override
  Widget build(BuildContext context) {
    // Nothing is stretched: the box is square and `BoxFit.contain`, so each
    // source keeps its own aspect ratio and is only ever scaled uniformly.
    final double side = subject / visible;
    return Image.asset(
      asset,
      width: side,
      height: side,
      fit: BoxFit.contain,
      // The sources carry true alpha; a filter would soften the brushed metal.
      filterQuality: FilterQuality.medium,
    );
  }
}

/// The drafting grid, drawn locally rather than reusing `BlueprintOverlay`,
/// which is tuned for the light canvas and would be nearly invisible on the deep
/// blue card.
class _HeroGrid extends StatelessWidget {
  const _HeroGrid();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _HeroGridPainter());
  }
}

class _HeroGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppColors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    const double cell = 22;
    for (double x = 0; x <= size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroGridPainter oldDelegate) => false;
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title. $body',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconTile(icon: icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(title, style: AppTypography.benefitTitle),
                const SizedBox(height: AppSpacing.xxs),
                Text(body, style: AppTypography.benefitBody),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(
          Icons.verified_user_outlined,
          size: 16,
          color: AppColors.ink500,
        ),
        SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            'No account required - Offline-first',
            style: AppTypography.welcomeFootnote,
          ),
        ),
      ],
    );
  }
}
