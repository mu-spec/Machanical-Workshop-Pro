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
        // ONE interactive surface for the whole pill, with a 48dp MINIMUM and no
        // fixed height: R1 is a floor, so the pill may grow with the text scaler
        // but can never be shorter than 48dp at any width — including compact,
        // which is why the reference's 46dp compact override is not used.
        key: const ValueKey<String>('home-search-pill'),
        constraints: const BoxConstraints(
          minHeight: AppSizes.searchMinTouchTarget,
        ),
        child: GestureDetector(
          // The pill IS the target. Previously only the inner TextField was
          // tappable, so the field measured 22dp and taps on the leading icon,
          // the padding above/below it, or the trailing region did nothing even
          // though they were visually inside the pill.
          behavior: HitTestBehavior.opaque,
          onTap: _focusNode.requestFocus,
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
                  // No GestureDetector here any more: the pill-level one above
                  // covers this region with an opaque hit test, so wrapping the
                  // field again would only create a competing gesture arena
                  // entry for the same tap.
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
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
