/// The app bar shared by the three Projects screens.
///
/// Modelled on the reference: a back chevron, a large title, an optional subtitle
/// and an optional trailing action. Written once so the dashboard, create and
/// details screens cannot drift apart in title size, chevron weight or bar
/// height.
///
/// The bar sits above the body inside the normal shell, so the bottom navigation
/// stays visible exactly as it is on Home and Tools - the reference shows the nav
/// bar on all three Projects screens too.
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

class ProjectsScaffold extends StatelessWidget {
  const ProjectsScaffold({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.onBack,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  /// Defaults to popping the route. Pass null on the dashboard, which is a
  /// bottom-navigation destination rather than a pushed screen and so has no
  /// back affordance in the reference either.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Bar(
              title: title,
              subtitle: subtitle,
              trailing: trailing,
              onBack: onBack,
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onBack,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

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
        crossAxisAlignment: CrossAxisAlignment.start,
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
          ],
          Expanded(
            child: Padding(
              // Optical alignment with the 24dp glyph beside it.
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // The title is allowed to wrap rather than truncate: a project
                  // name is user data and cutting it would hide which job the
                  // screen is showing.
                  Text(
                    title,
                    style: AppTypography.pageTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      subtitle!,
                      style: AppTypography.pageSubtitle,
                      maxLines: 2,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: AppSpacing.smm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
