/// The dashboard's search field.
///
/// Same pill geometry as Home's search bar - white fill, hairline border, 14dp
/// leading inset, 20dp magnifier, 48dp minimum target - but it filters as the
/// user types and offers a clear button. Home's search bar is submit-only and
/// belongs to Home; it is deliberately left untouched rather than taught a new
/// mode.
///
/// The 48dp minimum is a floor, not a fixed height, so the pill grows with the
/// text scaler instead of clipping.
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

class ProjectsSearchField extends StatefulWidget {
  const ProjectsSearchField({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<ProjectsSearchField> createState() => _ProjectsSearchFieldState();
}

class _ProjectsSearchFieldState extends State<ProjectsSearchField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.value);
  final FocusNode _focusNode = FocusNode();

  @override
  void didUpdateWidget(ProjectsSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The state lives in a provider so it survives navigation. When something
    // else resets it - the "Clear search" button on the no-matches state - the
    // field must follow, or the box and the list would disagree.
    if (widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSizes.searchMinTouchTarget,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focusNode.requestFocus,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.white,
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
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.search,
                  style: AppTypography.searchValue,
                  onChanged: widget.onChanged,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Search projects',
                    hintStyle: AppTypography.searchHint,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (widget.value.isNotEmpty)
                Semantics(
                  button: true,
                  label: 'Clear search',
                  excludeSemantics: true,
                  child: InkResponse(
                    onTap: () {
                      _controller.clear();
                      widget.onChanged('');
                    },
                    radius: 22,
                    child: const SizedBox(
                      width: AppSpacing.minTouchTarget,
                      height: AppSpacing.minTouchTarget,
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.ink500,
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
