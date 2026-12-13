/// Header: final logo, two-line wordmark, tagline, and the two header actions.
///
/// The bell carries **no badge**. There is no notification system in Batch 1,
/// so rendering an unread count would be a fabrication the owner explicitly
/// prohibited.
///
/// Both header actions are 48x48dp hit targets with 22dp glyphs (requirement
/// R1) — the visual size matches the approved still, the target is larger than
/// it looks.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.compact,
    required this.onNotifications,
    required this.onSettings,
    super.key,
  });

  final bool compact;
  final VoidCallback onNotifications;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    // Right inset matched to the left (18 normal / 14 compact) so the header's
    // right edge lines up with the search bar and the task cards beneath it.
    //
    // The geometry is safe, but only because of a fix to the actions block
    // below: at 320dp the brand block is about 71dp wide and the tagline needs
    // 139.9dp, so the tagline overflows its Expanded. Before the actions were
    // made rigid, that overflow was resolved by SHRINKING the actions (they are
    // flexible children of the Row) down to ~36dp — i.e. the 48dp targets were
    // silently violated at narrow widths. Pinning them to 48dp makes the brand
    // block take the deficit instead, which is the intended behaviour.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 18,
        AppSpacing.xxs,
        compact ? 14 : 18,
        12,
      ),
      child: Row(
        children: <Widget>[
          SvgPicture.asset(
            'assets/images/logo-mark.svg',
            width: compact ? AppSizes.logoCompact : AppSizes.logo,
            height: compact ? AppSizes.logoCompact : AppSizes.logo,
            // The mark is a solid brand-blue vector; it needs no colour filter.
            semanticsLabel: 'Mechanical Workshop Pro',
          ),
          SizedBox(width: compact ? 9 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Explicit two-line lockup, as approved. Not wrapped by the
                // layout engine, so it cannot reflow to three lines at large
                // text scales and push the header apart.
                Text(
                  'Mechanical\nWorkshop Pro',
                  style: compact
                      ? AppTypography.wordmarkCompact
                      : AppTypography.wordmark,
                  maxLines: 2,
                  softWrap: false,
                ),
                SizedBox(height: compact ? 3 : 4),
                const Text(
                  'Design · Fabricate · Diagnose',
                  style: AppTypography.tagline,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                ),
              ],
            ),
          ),
          // Rigid 48dp pair. Without this, the Row treats them as flexible and
          // steals width from them when the tagline overflows at narrow widths,
          // breaking requirement R1. 2 x 48 = 96dp is reserved unconditionally.
          SizedBox(
            width: AppSizes.headerButton * 2,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                _HeaderAction(
                  icon: Icons.notifications_none_rounded,
                  label: 'Notifications',
                  onTap: onNotifications,
                ),
                _HeaderAction(
                  icon: Icons.settings_outlined,
                  label: 'Settings',
                  onTap: onSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The semantics node must cover the whole 48dp target, not just the 22dp
    // glyph. Previously the Semantics wrapped only the Icon, so the accessible
    // node was 22x22dp while the tap target was 48x48dp — a real accessibility
    // defect (a screen reader user would be told the control is smaller than it
    // is), and it is what the touch-target test measured.
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: AppSizes.headerButton,
        height: AppSizes.headerButton,
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            radius: 24,
            containedInkWell: false,
            child: Icon(
              icon,
              size: AppSizes.headerIcon,
              color: AppColors.navy900,
            ),
          ),
        ),
      ),
    );
  }
}
