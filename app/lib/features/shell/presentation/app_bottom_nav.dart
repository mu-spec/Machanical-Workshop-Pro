/// Four-destination bottom navigation with the approved selected-chip treatment.
///
/// Proportions are locked by requirement R4 and must match the approved still:
///   * bar  66dp tall, cool off-white gradient, 1dp top border
///   * selected chip 176x50dp area with a 274x44 min-height inner chip,
///     radius 16, vertical #076DD1 -> #0359AF, white icon *and* white label
///   * icons 23dp at a consistent 1.85 stroke
///   * labels 12sp, weight 700, 800 when selected
///
/// A "chip" that slides between tabs would be a different design; the approved
/// treatment is a chip that appears on the selected tab only, so that is what
/// this draws. The scale/fade transition is the only motion.
library;

import 'dart:math' as math;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_system_ui.dart';
import '../../../core/theme/app_typography.dart';
import '../../home/domain/home_section.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    required this.current,
    required this.onSelected,
    super.key,
  });

  final HomeSection current;
  final ValueChanged<HomeSection> onSelected;

  static const Map<HomeSection, String> _labels = <HomeSection, String>{
    HomeSection.home: 'Home',
    HomeSection.tools: 'Tools',
    HomeSection.projects: 'Projects',
    HomeSection.library: 'Library',
  };

  @override
  Widget build(BuildContext context) {
    // Respect the system navigation inset so the bar never sits under the
    // gesture pill. Safe area is handled once, at the shell, for the body;
    // the bar pads itself because it is full-bleed.
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final double textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    // Bar height is a function of the label scale, not a fixed 66dp. At 1.0 this
    // evaluates to exactly AppSizes.navBarHeight (66dp), so the approved
    // proportions are untouched; at 2.0 it grows to fit the scaled label instead
    // of overflowing.
    final double barHeight = AppSizes.navBarHeight + (textScale - 1.0) * 34.0;
    // 8dp at 100%, tapering to 0 by 150%: the labels need the full width long
    // before they need more height.
    final double barSide =
        (8.0 * (1.0 - (textScale - 1.0) / 0.5)).clamp(0.0, 8.0);

    // THE SYSTEM INSET IS OUTSIDE (barHeight), NOT INSIDE IT.
    //
    // This used to be `height: barHeight` AND `padding: bottom: bottomInset` on
    // one Container. That double-counts, and fails in two directions:
    //   * the outer height became barHeight + bottomInset, and
    //   * the decorated Container's *content* box was squeezed to
    //     barHeight + bottomInset - bottomInset - 1 (border) = barHeight - 1,
    //     so the navigation content lost a dp to the divider while the bar as a
    //     whole grew by the inset.
    // Two boxes make the contract explicit and testable: the inner SizedBox is
    // always exactly the approved navigation content height and never sees the
    // inset; the outer Container adds the inset exactly once.
    //
    // The inset region is painted with [appNavigationBarColor] rather than the
    // bar's own surface50. Under enforced edge-to-edge (Android 15+) the platform
    // ignores `systemNavigationBarColor` and lets whatever the app paints show
    // through, so this colour IS the three-button strip on a modern device. Using
    // a slightly deeper tone than the bar gives that control strip a defined
    // surface instead of letting it dissolve into the page behind the buttons,
    // and it matches `systemNavigationBarColor` exactly, so the strip looks the
    // same whichever path the platform takes.
    return Container(
      // Stable handles for the two boxes that must be measured independently:
      // the outer one carries the system inset exactly once, the inner one is
      // the approved navigation content height and must never see the inset.
      // Keys rather than ancestor finders, which picked up decorated Containers
      // and AnimatedContainers from inside the tabs.
      key: const ValueKey<String>('nav-bar-inset-box'),
      padding: EdgeInsets.only(bottom: bottomInset),
      color: appNavigationBarColor,
      // No inset (gesture navigation, or a device that reports none) means no
      // separate strip to delineate, so the hairline would only add a stray line
      // under the bar. Draw it only when there is a region to separate.
      foregroundDecoration: bottomInset > 0
          ? const BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: appNavigationBarDividerColor,
                  width: 0.5,
                ),
              ),
            )
          : null,
      child: SizedBox(
        key: const ValueKey<String>('nav-bar-content-box'),
        height: barHeight,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.surface50, Color(0xFFF5F8FC)],
            ),
            // Painted, not laid out: the 1dp divider lives inside the
            // SizedBox's height rather than on top of it. That is what keeps
            // the rendered bar at exactly 66dp.
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Padding(
            // Horizontal padding shrinks to 0 at large text scales so the
            // interior is the full bar width before any label is compromised.
            // At 100% it is the approved 8dp.
            padding: EdgeInsets.fromLTRB(barSide, 6, barSide, 8),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // Cells are proportional to their labels only when equal
                // quarters cannot hold them. Equal quarters are the approved
                // look and are kept at 100% and through roughly 150%.
                const List<HomeSection> sections = HomeSection.values;
                final List<double> labelWidths = <double>[
                  for (final HomeSection section in sections)
                    _labelWidth(
                      context,
                      _labels[section]!,
                      section == current,
                    ),
                ];
                final double totalLabel =
                    labelWidths.fold(0.0, (double a, double b) => a + b);
                final double available = constraints.maxWidth;

                final bool equalCellsFit = labelWidths.every(
                  (double lw) => available / sections.length - lw >= 4.0,
                );

                // Exact cell widths, not Expanded(flex:). Flex weights are
                // integers distributed with rounding, so the width a tab
                // actually receives can differ from the width used to size its
                // padding — drift that produces an overlap no exception-based
                // test can see. One computation feeds layout and measurement.
                final List<double> widths = <double>[];
                double used = 0;
                for (int i = 0; i < sections.length; i++) {
                  final double w;
                  if (i == sections.length - 1) {
                    // Remainder, so the widths sum to `available` exactly.
                    w = available - used;
                  } else if (equalCellsFit) {
                    w = available / sections.length;
                  } else {
                    w = available * labelWidths[i] / totalLabel;
                  }
                  widths.add(w);
                  used += w;
                }

                return Row(
                  children: <Widget>[
                    for (int i = 0; i < sections.length; i++)
                      SizedBox(
                        width: widths[i],
                        child: _NavTab(
                          section: sections[i],
                          label: _labels[sections[i]]!,
                          cellWidth: widths[i],
                          labelWidth: labelWidths[i],
                          selected: sections[i] == current,
                          onTap: () {
                            if (sections[i] == current) return;
                            HapticFeedback.selectionClick();
                            onSelected(sections[i]);
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Rendered width of a navigation label at its resolved style and the ambient
/// text scaler.
///
/// Measured with a [TextPainter] so it reflects real Manrope metrics and the
/// -0.14 letterSpacing rather than an estimate. Used to weight the four
/// proportional cells in the bar and, inside [_NavTab], to work out how much
/// chip padding the cell can afford.
///
/// Deliberately measures at the *unclamped* text scaler: the cell weighting must
/// reflect the label the user actually sees.
double _labelWidth(BuildContext context, String label, bool selected) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: label,
      style: selected ? AppTypography.navLabelActive : AppTypography.navLabel,
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final double width = painter.width;
  painter.dispose();
  return width;
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.section,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.cellWidth,
    required this.labelWidth,
  });

  final HomeSection section;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Width this tab actually occupies, supplied by the bar's LayoutBuilder.
  final double cellWidth;

  /// Rendered width of this tab's label at the current text scale.
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final Duration duration = AppMotion.resolve(context, AppMotion.press);
    // How far the OS text scaler is pushing the 12sp label. Clamped at 2.0 to
    // match the app-wide clamp in MwpApp.
    final double chipTextScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);

    // Fit the label inside the cell it was actually given.
    //
    // The failure mode being fixed: with `softWrap: false` the Text lays out at
    // its intrinsic width, so the chip's Row can be wider than its cell. That
    // pushes neighbouring labels into each other without raising an overflow
    // exception — which is why the exception-only tests passed while the bar
    // visually collided. Guaranteeing `chipPadding >= 0` makes the chip's inner
    // width equal to the label width, so the chip can never exceed its cell and
    // adjacent labels can never touch.
    //
    // The label is never scaled down, truncated or hidden. Horizontal space is
    // recovered in this order: first the chip padding (down to a hard 0), then
    // the bar's own side padding, and finally — in the bar — by weighting the
    // cells to their labels. Glyph size is never touched.
    final double chipPadding =
        math.max(0.0, math.min(14.0, (cellWidth - labelWidth) / 2));

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The whole Expanded cell is the target: at 320dp that is 76dp wide,
        // and the height is the full 52dp of the bar interior — comfortably
        // past the 48dp minimum.
        child: Center(
          child: AnimatedContainer(
            duration: duration,
            curve: AppMotion.standard,
            constraints: BoxConstraints(minHeight: 44 * chipTextScale),
            padding: EdgeInsets.symmetric(
              horizontal: chipPadding,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.navChip),
              gradient: selected
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        AppColors.navActiveTop,
                        AppColors.navActiveBottom,
                      ],
                    )
                  : null,
              boxShadow: selected
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x330359AF),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            // The chip must grow with the scaled label rather than overflow a
            // fixed 44dp box. At 200% the 12sp label needs ~34dp, so 44dp (icon
            // 23 + gap 3 + label 34 = 60dp) cannot hold it — that was the
            // "overflowed by 8.0 pixels" failure at 390dp and worse on wider
            // screens where the cell is narrower.
            //
            // FittedBox is deliberately NOT used: it would shrink the text, which
            // the owner forbade. The chip grows instead, and the bar's own height
            // is derived from the same text scale so the two always agree.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                _SectionIcon(
                  section: section,
                  selected: selected,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: selected
                      ? AppTypography.navLabelActive
                      : AppTypography.navLabel,
                  maxLines: 1,
                  // softWrap false keeps the approved single-line label. The
                  // cell is at least 76dp wide even at 320dp, which fits
                  // "Projects" at 200% without truncation.
                  overflow: TextOverflow.visible,
                  softWrap: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Navigation glyphs, drawn as SVG paths rather than Material icons.
///
/// Material's set mixes stroke and fill weights and does not give a wrench or an
/// open book at the weight this design needs — both were explicitly requested by
/// the owner. These four paths come from Lucide (ISC licence, see
/// `assets/icons/LICENSE-lucide.txt`), so the geometry is verified rather than
/// hand-authored, and every icon shares an identical 2px stroke on a 24×24 box,
/// which is what makes them optically match at 23dp.
/// Formats a colour as `RRGGBB` for an SVG attribute, ignoring alpha (the icons
/// are opaque either way).
///
/// Uses `toARGB32()` rather than the deprecated `Color.value`. Note: this method
/// requires Flutter 3.27+ — which is exactly the floor `pubspec.yaml` already
/// declares (`flutter: ">=3.27.0"`), so no version change is required.
String _hexRgb(Color color) {
  final int value = color.toARGB32() & 0x00FFFFFF;
  return value.toRadixString(16).padLeft(6, '0');
}

class _SectionIcon extends StatelessWidget {
  const _SectionIcon({required this.section, required this.selected});

  final HomeSection section;
  final bool selected;

  /// Lucide "house". Two paths: the outline and the door.
  static const String _home =
      '<path d="M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
      '<path d="M9 22V12h6v10"/>';

  /// Lucide "wrench" — the open jaw and shaft in one continuous path.
  static const String _wrench =
      '<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1'
      '-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z"/>';

  /// Lucide "folder".
  static const String _folder =
      '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 '
      '7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>';

  /// Lucide "book-open" — two leaves meeting at the gutter.
  static const String _book =
      '<path d="M2 3h6a4 4 0 0 1 4 4v14a3 3 0 0 0-3-3H2z"/>'
      '<path d="M22 3h-6a4 4 0 0 0-4 4v14a3 3 0 0 1 3-3h7z"/>';

  @override
  Widget build(BuildContext context) {
    // Build the SVG stroke colour from the design token.
    final String stroke = _hexRgb(selected ? AppColors.white : AppColors.navInactive);

    final String body = switch (section) {
      HomeSection.home => _home,
      HomeSection.tools => _wrench,
      HomeSection.projects => _folder,
      HomeSection.library => _book,
    };

    // 2px stroke on a 24 box, scaled to 23dp, lands at ~1.92dp — visually
    // identical to the 1.85 used in the approved still.
    final String svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
        'fill="none" stroke="#$stroke" stroke-width="2" stroke-linecap="round" '
        'stroke-linejoin="round">$body</svg>';

    return SizedBox(
      width: AppSizes.navIcon,
      height: AppSizes.navIcon,
      child: SvgPicture.string(
        svg,
        width: AppSizes.navIcon,
        height: AppSizes.navIcon,
        excludeFromSemantics: true,
      ),
    );
  }
}
