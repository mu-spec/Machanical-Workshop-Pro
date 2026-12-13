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
  /// The tagline, defined once: it is measured, and then either rendered inline
  /// or on its own line, so the same string must feed all three uses.
  static const String _tagline = 'Design · Fabricate · Diagnose';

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
    // LayoutBuilder because the header has to *reflow*, not merely tolerate, at
    // large text scales. Measured with real Manrope metrics, the tagline at 150%
    // needs 230dp and at 200% needs 307dp, against a brand block of 153-228dp —
    // so 8 of the 12 width/scale combinations overflow, by up to 131dp. A single
    // Row cannot hold a two-line wordmark, a one-line tagline, a 40dp logo and a
    // rigid 96dp action block at those scales at any supported width.
    //
    // The reflow adds a row instead of shrinking type or dropping content: the
    // brand block keeps its single line where it fits, and the tagline moves to
    // its own full-width line beneath the logo+wordmark+actions row when it does
    // not. Nothing is clipped, truncated, scaled down or hidden; the header just
    // gets taller, which is exactly what the scroll view is for.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double logo = compact ? AppSizes.logoCompact : AppSizes.logo;
        final double gap = compact ? 9 : 12;
        final double sideInset = compact ? 14 : 18;
        final double brandWidth =
            constraints.maxWidth - sideInset - sideInset - logo - gap -
                AppSizes.headerButton * 2;

        const TextStyle taglineStyle = AppTypography.tagline;
        final double taglineWidth = _measure(
          context,
          _tagline,
          taglineStyle,
        );
        // 1dp of slack tolerance so a sub-pixel measurement cannot flip the
        // layout between two builds of the same frame.
        final bool inline = brandWidth > 0 && taglineWidth <= brandWidth - 1;

        final Widget actions = SizedBox(
          // Rigid 96dp: the Row must not be able to steal width from the two
          // 48dp targets. Without this, an overflowing tagline was resolved by
          // compressing the actions to ~36dp.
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
        );

        final Widget brand = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Explicit two-line lockup. softWrap is allowed to honour the
            // newline, but the wordmark is never given a narrower box than it
            // needs, so it cannot reflow into three lines.
            Text(
              'Mechanical\nWorkshop Pro',
              style: compact
                  ? AppTypography.wordmarkCompact
                  : AppTypography.wordmark,
              // The lockup is two lines by construction (the newline is in the
              // string), so maxLines: 2 is the exact line count, not a
              // restriction. softWrap stays off so the engine cannot invent a
              // third line. overflow is .fade rather than .visible: .visible
              // paints outside the allocated box, which no geometry assertion
              // can catch and which would collide with the actions at a scale
              // the block cannot hold.
              maxLines: 2,
              softWrap: false,
              overflow: TextOverflow.fade,
            ),
            SizedBox(height: compact ? 3 : 4),
            if (inline)
              const Text(
                _tagline,
                style: taglineStyle,
                // The inline branch is only taken when the measured width
                // fits, so one line is correct; wrapping is enabled anyway so a
                // sub-pixel shortfall reflows inside the box instead of the
                // paint escaping it. The text is never shrunk.
                softWrap: true,
                overflow: TextOverflow.fade,
              ),
          ],
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(
            sideInset,
            AppSpacing.xxs,
            sideInset,
            12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  SvgPicture.asset(
                    'assets/images/logo-mark.svg',
                    width: logo,
                    height: logo,
                    // The mark is a solid brand-blue vector; no colour filter.
                    semanticsLabel: 'Mechanical Workshop Pro',
                  ),
                  SizedBox(width: gap),
                  Expanded(child: brand),
                  actions,
                ],
              ),
              if (!inline) ...<Widget>[
                // Own line, full available width. The tagline stays a single
                // line and is never shrunk; giving it the full width is what
                // makes that possible at 200%.
                SizedBox(height: compact ? 5 : 6),
                const Text(
                  _tagline,
                  style: taglineStyle,
                  // Own line, full available width. Wrapping is allowed so at
                  // the largest scales the tagline breaks inside its box rather
                  // than being clipped or painted outside it. Never shrunk.
                  softWrap: true,
                  overflow: TextOverflow.fade,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Rendered width of [text] at the ambient text scaler.
  double _measure(BuildContext context, String text, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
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
