/// The premium blue task card.
///
/// Composition, from back to front:
///   1. five-stop brand-blue linear gradient (135°)
///   2. navy anchor radial at bottom-right, which grounds the artwork
///   3. white highlight radial at top-left, which lifts the text
///   4. masked blueprint grid
///   5. artwork with a contact shadow that follows the cut-out
///   6. title + subtitle
///   7. 1dp top chamfer highlight
///
/// The card is a single semantics node: screen readers announce "Find a Part,
/// Bearings, Fasteners, Seals, Standard Parts" as one control rather than five
/// fragments.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/blueprint_overlay.dart';
import '../../domain/task_card_data.dart';

class TaskCard extends StatefulWidget {
  const TaskCard({
    required this.data,
    required this.onTap,
    required this.compact,
    required this.height,
    required this.artworkScale,
    super.key,
  });

  final TaskCardData data;
  final VoidCallback onTap;
  final bool compact;

  /// Minimum height. The card grows beyond this rather than clipping when the
  /// text scale is large (owner requirement R3).
  final double height;

  /// Multiplier applied to the artwork height so text can win space at high
  /// text scale.
  final double artworkScale;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final TaskCardData data = widget.data;
    // The per-asset height is chosen by width class, then scaled down if the
    final double artHeight =
        data.heightFor(compactWidth: widget.compact) * widget.artworkScale;

    final TextStyle titleStyle =
        widget.compact ? AppTypography.cardTitleCompact : AppTypography.cardTitle;

    return Semantics(
      button: true,
      label: '${data.title}. ${data.subtitle.replaceAll('\n', '. ')}',
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1.0,
          duration: AppMotion.resolve(context, AppMotion.press),
          curve: AppMotion.standard,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Stack(
              // ROOT CAUSE OF THE ORIGINAL FAILURE
              // ---------------------------------
              // Every child here used to be `Positioned`, which contributes
              // nothing to the Stack's intrinsic size. With no non-positioned
              // child, a Stack inside a vertically unbounded parent (the Home
              // CustomScrollView) falls back to `constraints.biggest`, whose
              // height is Infinity — tripping `size.isFinite` in RenderStack.
              //
              // The fix is to let the text be the single non-positioned child so
              // it *drives* the card height. Everything decorative stays
              // positioned, so it paints behind/over without affecting size.
              children: <Widget>[
                const Positioned.fill(child: _CardGradient()),
                const Positioned.fill(child: BlueprintBackdrop()),

                // Artwork: pinned to the right edge, sized to the *measured*
                // frame for this asset, and vertically centred against the
                // card's resolved height rather than a guessed one.
                //
                // Note the geometry: `Positioned` gives top/bottom/right but
                // deliberately no height, so the child is laid out with a loose
                // vertical constraint of [0, availableHeight]. `Align` then
                // shrink-wraps to the subject height. Do NOT add a SizedBox
                // here — a tight height would clamp the 122dp motor frame to the
                // 120dp card and silently shrink the approved artwork.
                //
                // Also note child order: this is the *last* child before the
                // chamfer, so artwork paints over the text column. The text is
                // in its own layer with a right inset of artHeight * 0.55, which
                // is what keeps titles clear of the subject at every width.
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: data.artworkRightOffset,
                  child: Align(
                    alignment: Alignment.centerRight,
                    widthFactor: 1,
                    child: _Artwork(data: data, height: artHeight),
                  ),
                ),

                // The one non-positioned child: its intrinsic height sets the
                // card's height. ConstrainedBox supplies the design minimum, so
                // the card is never shorter than the approved proportion, and
                // never clips because it is free to grow past it.
                Padding(
                  padding: EdgeInsets.only(
                    left: widget.compact ? 16 : 20,
                    right: artHeight * 0.55,
                    top: widget.compact ? 14 : 16,
                    bottom: widget.compact ? 14 : 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (widget.height -
                              (widget.compact ? 28 : 32))
                          .clamp(0.0, double.infinity),
                    ),
                    // Align with heightFactor 1.0 sizes itself to its child but
                    // still honours the incoming minHeight, and centres the
                    // child inside whatever height it ends up with. That is what
                    // preserves the approved vertical centring while allowing
                    // the card to grow.
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            data.title,
                            style: titleStyle,
                            maxLines: 2,
                            overflow: TextOverflow.visible,
                          ),
                          const SizedBox(height: AppSpacing.smm),
                          Text(
                            data.subtitle,
                            style: AppTypography.cardSubtitle,
                            // No maxLines: at large text scale the subtitle
                            // wraps and the card grows. Never truncated.
                            overflow: TextOverflow.visible,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 1dp chamfer highlight along the top edge.
                const Positioned.fill(child: _TopChamfer()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardGradient extends StatelessWidget {
  const _CardGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.cardGradient,
          stops: AppColors.cardGradientStops,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Navy anchor, bottom-right: grounds the machine so the card reads as
          // a lit surface rather than a flat panel.
          gradient: RadialGradient(
            center: Alignment(1.04, 1.18),
            radius: 0.96,
            colors: <Color>[AppColors.cardAnchor, Color(0x00001630)],
            stops: <double>[0, 0.62],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            // White skim, top-left: lifts the text block.
            gradient: RadialGradient(
              center: Alignment(-0.92, -1.18),
              radius: 1.2,
              colors: <Color>[AppColors.cardHighlight, Color(0x00FFFFFF)],
              stops: <double>[0, 0.58],
            ),
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.data, required this.height});

  final TaskCardData data;

  /// The measured frame height (subject bounds, not the file box) for this
  /// asset. Applied as a loose fit so `BoxFit.contain` maps the file box to
  /// exactly this height — the per-asset ratio that keeps the three subjects
  /// visually equal.
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Image.asset(
        data.assetPath,
        fit: BoxFit.contain,
        // High quality resampling: these are photographic cut-outs and the owner
        // explicitly required sharpness to be preserved.
        filterQuality: FilterQuality.high,
        // The cut-outs are true RGBA with a transparent margin, so `contain` maps
        // the *file* box to the slot. Because each asset's transparent padding
        // was measured, a shared slot would make the subjects unequal — hence the
        // per-asset heights in TaskCardData.
        alignment: Alignment.centerRight,
        excludeFromSemantics: true,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          // A missing asset must never render a broken box over the design.
          // Fail quietly to an empty slot and report in debug.
          assert(() {
            debugPrint('TaskCard artwork failed to load: ${data.assetPath} ($error)');
            return true;
          }());
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _TopChamfer extends StatelessWidget {
  const _TopChamfer();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                Color(0x00FFFFFF),
                AppColors.cardChamfer,
                Color(0x00FFFFFF),
              ],
              stops: <double>[0, 0.38, 1],
            ),
          ),
        ),
      ),
    );
  }
}
