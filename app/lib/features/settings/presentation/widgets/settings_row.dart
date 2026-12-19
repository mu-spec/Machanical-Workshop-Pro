/// One row of the Settings card.
///
/// Matches `13-settings.webp`: icon tile, title, subtitle, trailing chevron, all
/// inside a single white card. The row is one tappable control with one
/// screen-reader label ("Units, Metric (mm, kg)"), so a screen reader does not
/// announce a title, a subtitle and an unlabelled chevron separately.
///
/// The whole row is the target, not just the chevron: the reference shows a
/// full-width row and a user's thumb aims at the text, not at the far edge.
library;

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
import '../../../../core/widgets/icon_tile.dart';

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;

  /// The live value or the honest state, never a promise. "Metric (mm, kg)" when
  /// the choice is stored; "Not available in this version" when the row leads to
  /// something that does not exist yet.
  final String subtitle;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      // One label for the whole row. `excludeSemantics` would drop the text from
      // the tree entirely, so the label is composed from the same strings the
      // row displays — they cannot drift.
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        // Ripple is clipped to the card's corners by the parent Material.
        child: ConstrainedBox(
          // A floor, not a fixed height: at 200% text the row grows and pushes
          // the card taller rather than clipping the subtitle.
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget + 12,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: MediaQuery.textScalerOf(context).scale(1) > 1.3
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    Row(children: <Widget>[
                      IconTile(icon: icon), const Spacer(),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.ink400),
                    ]),
                    const SizedBox(height: AppSpacing.sm),
                    Text(title, style: AppTypography.fieldValue.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(subtitle, style: AppTypography.projectMeta.copyWith(color: AppColors.ink500)),
                  ])
                : Row(
              children: <Widget>[
                IconTile(icon: icon),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: AppTypography.fieldValue.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        subtitle,
                        style: AppTypography.projectMeta.copyWith(
                          color: AppColors.ink500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.smm),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.ink400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
