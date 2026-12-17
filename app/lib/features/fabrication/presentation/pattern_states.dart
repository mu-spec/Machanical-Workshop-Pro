/// m47 + invalid + refusal + stale: the honest states of the pattern surface.
///
/// A refused or invalid form never renders fake geometry; a
/// non-developable result renders the model but states plainly that no
/// cutting pattern exists; a stale pattern is marked so it cannot be
/// mistaken for the current inputs or exported.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/pattern/pattern_dto.dart';

/// Fields with issues — inline, next to the inputs (m41).
class IssueBanner extends StatelessWidget {
  const IssueBanner({required this.issues, super.key});
  final List<ValidationIssue> issues;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB26A00).withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Edit the highlighted fields',
            style: AppTypography.fieldLabel?.copyWith(
              color: const Color(0xFF8A5200),
            ),
          ),
          const SizedBox(height: 4),
          for (final ValidationIssue i in issues)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                i.field == null || i.field!.isEmpty
                    ? i.message
                    : '${i.field}: ${i.message}',
                style: AppTypography.fieldError,
              ),
            ),
        ],
      ),
    );
  }
}

/// A family's honest refusal — no geometry, reason stated (m47 path).
class RefusalBanner extends StatelessWidget {
  const RefusalBanner({required this.outcome, super.key});
  final GenerationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB26A00).withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.block_rounded, color: Color(0xFF8A5200), size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'No cutting pattern generated',
                  style: AppTypography.cardHeading?.copyWith(
                    color: const Color(0xFF6B4100),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            outcome.refusalReason ?? '',
            style: AppTypography.cardSubtitle?.copyWith(
              color: AppColors.ink700,
            ),
          ),
          if (outcome.issues.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            for (final ValidationIssue i in outcome.issues)
              Text(
                i.field == null || i.field!.isEmpty
                    ? i.message
                    : '${i.field}: ${i.message}',
                style: AppTypography.projectMeta?.copyWith(
                  color: AppColors.ink600,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Model exists, flat pattern does not (m47): the geometry may be shown,
/// the cutting pattern may not be faked.
class NonDevelopableBanner extends StatelessWidget {
  const NonDevelopableBanner({required this.outcome, super.key});
  final GenerationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F1FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.blue600.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Model only — no flat cutting pattern',
            style: AppTypography.cardHeading?.copyWith(
              color: AppColors.blue800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            outcome.refusalReason ??
                'The 3-D geometry is available, but a developable flat '
                    'pattern for this input was not produced. The pattern '
                    'surface stays empty rather than showing an approximation '
                    'that cannot be trusted for cutting.',
            style: AppTypography.cardSubtitle?.copyWith(color: AppColors.ink700),
          ),
        ],
      ),
    );
  }
}

/// The pattern on screen is not from the current inputs — never exportable.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      color: const Color(0xFFFFF4E5),
      child: Row(
        children: <Widget>[
          const Icon(Icons.history_rounded, size: 16, color: Color(0xFF8A5200)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Pattern below is from earlier inputs — it is marked stale and '
              'cannot be exported until the form is valid again.',
              style: AppTypography.projectMeta?.copyWith(
                color: const Color(0xFF6B4100),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty canvas before the first generation.
class EmptyCanvasNote extends StatelessWidget {
  const EmptyCanvasNote({this.title = 'Nothing generated yet', super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.draw_rounded, size: 40, color: AppColors.ink400),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: AppTypography.emptyTitle),
          const SizedBox(height: 4),
          Text(
            'Enter the dimensions and press Generate — the pattern appears '
            'here at true scale.',
            textAlign: TextAlign.center,
            style: AppTypography.emptyBody?.copyWith(color: AppColors.ink500),
          ),
        ],
      ),
    );
  }
}
