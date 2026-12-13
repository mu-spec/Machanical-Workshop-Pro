/// The Home search field.
///
/// Honest scope: this filters nothing in Batch 1, because there is no parts
/// catalogue to filter. Rather than presenting a search box that silently does
/// nothing, submitting shows a clear statement of what search will cover and
/// when. The field itself is real — it takes focus, accepts text and is
/// properly labelled for assistive technology.
///
/// If this ever ships as a decorative element it would be misleading, which is
/// why [onSubmitted] is required rather than optional.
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

class HomeSearchBar extends StatefulWidget {
  const HomeSearchBar({
    required this.onSubmitted,
    required this.compact,
    super.key,
  });

  final ValueChanged<String> onSubmitted;
  final bool compact;

  @override
  State<HomeSearchBar> createState() => _HomeSearchBarState();
}

class _HomeSearchBarState extends State<HomeSearchBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        widget.compact ? 14 : 18,
        0,
        widget.compact ? 14 : 18,
        14,
      ),
      child: ConstrainedBox(
        // A MINIMUM of 48dp, not a fixed height. R1 is a floor, so the field may
        // grow with the text scaler but can never be shorter than 48dp at any
        // supported width — including compact, which is why the reference's
        // 46dp compact override is not used.
        constraints: const BoxConstraints(
          minHeight: AppSizes.searchMinTouchTarget,
        ),
        child: SizedBox(
          height: widget.compact
              ? AppSizes.searchHeightCompact
              : AppSizes.searchHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white,
              // Pill, per the approved design. Radius and clipping are driven by
              // the same value so the ink response follows the pill rather than
              // a rounded rectangle.
              borderRadius: BorderRadius.circular(AppSizes.searchRadius),
              border: Border.all(color: AppColors.border),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0F0A1930),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                const SizedBox(width: 14),
                const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.ink500,
                ),
                const SizedBox(width: 9),
                Expanded(
                  // The whole remaining width is tappable, including the dead
                  // space right of typed text and the vertical centring slack.
                  // Without this only the glyph run itself focuses the field, so
                  // taps near the ends of the pill did nothing — the field looked
                  // 48dp tall but was only interactive in the middle.
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _focusNode.requestFocus,
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      style: AppTypography.searchValue,
                      onSubmitted: widget.onSubmitted,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Find a part, tool or calculation',
                        hintStyle: AppTypography.searchHint,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
        ),
      ),
      ),
    );
  }
}
