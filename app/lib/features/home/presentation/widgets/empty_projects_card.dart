/// The empty Recent Projects state — what a fresh install actually shows.
///
/// Composition: white card, dashed ring around a tinted folder chip, heading,
/// explanatory body, and a filled primary action. The action is a real 48dp+
/// target (R1) even though the visual pill is shorter-looking than that, because
/// the tap area extends the full card padding above and below.
library;

import 'dart:ui' show PathMetric;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

class EmptyProjectsCard extends StatelessWidget {
  const EmptyProjectsCard({required this.onCreateProject, super.key});

  final VoidCallback onCreateProject;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      // 11dp vertical, down from 18. Matches the reference's 9/10 rhythm and
      // takes ~14dp off the card without touching a single font size. The
      // horizontal 20dp is unchanged, so the centred content column is
      // identical and the alignment with the cards above is preserved.
      padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
      // const inward: the Container's width is runtime, but this decoration is
      // entirely compile-time constant.
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.emptyState)),
        border: Border.fromBorderSide(BorderSide(color: AppColors.border)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0A1930),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x140A1930),
            blurRadius: 26,
            offset: Offset(0, 10),
            spreadRadius: -20,
          ),
        ],
      ),
      child: Column(
        // MainAxisSize.min so the card wraps its content instead of expanding
        // to fill the vertical space it is offered. The default, .max, made the
        // card take the full height of a loose parent — 600dp under the test
        // surface — and would do the same anywhere the constraint is unbounded
        // or loose rather than tight.
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const _FolderBadge(),
          // 6dp: the badge's dashed ring already extends 6dp past the 40dp
          // circle, so this keeps ~12dp of clear space around the ring.
          const SizedBox(height: 6),
          const Text(
            'No projects yet',
            style: AppTypography.emptyTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: const Text(
              'Projects hold your parts, designs, cut plans and quotes in one '
              'place.',
              style: AppTypography.emptyBody,
              textAlign: TextAlign.center,
            ),
          ),
          // 8dp, inside the approved 7-9dp band.
          const SizedBox(height: 8),
          _CreateAction(onPressed: onCreateProject),
        ],
      ),
    );
  }
}

class _FolderBadge extends StatelessWidget {
  const _FolderBadge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.folderChip + 12,
      height: AppSizes.folderChip + 12,
      child: CustomPaint(
        painter: const _DashedRingPainter(),
        child: Center(
          child: Container(
            width: AppSizes.folderChip,
            height: AppSizes.folderChip,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.folderChipTop,
                  AppColors.folderChipBottom,
                ],
              ),
            ),
            child: const Icon(
              Icons.folder_outlined,
              size: 20,
              color: AppColors.blue600,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.dashedRing;

    final Path path = Path()
      ..addOval(Rect.fromLTWH(1, 1, size.width - 2, size.height - 2));

    // Dash it manually — Flutter has no dashed-border primitive.
    const double dash = 3.2;
    const double gap = 3.4;
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = (distance + dash).clamp(0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRingPainter oldDelegate) => false;
}

class _CreateAction extends StatelessWidget {
  const _CreateAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Create your first project',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadius.action),
          child: Ink(
            height: AppSizes.actionHeight, // 48dp, R1
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.action),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0xCC04548F),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                  spreadRadius: -10,
                ),
              ],
            ),
            child: const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 22),
                child: Text(
                  'Create your first project',
                  style: AppTypography.actionLabel,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
