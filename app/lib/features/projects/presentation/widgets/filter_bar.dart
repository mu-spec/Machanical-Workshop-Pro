/// The dashboard's control row: segmented date bands and a sort menu.
///
/// Geometry comes from the reference's segmented control (C007): a surface100
/// capsule holding segments, the selected one filled blue600 with white text.
/// The reference labels those segments Active / Draft / Completed, which need a
/// `status` column this phase's schema does not have. The control is unchanged;
/// its four segments are now real date bands, mutually exclusive and jointly
/// exhaustive, so every segment returns the right rows and none is a dead
/// control. Sort sits beside it because the reference has no sort affordance and
/// a menu is the smallest honest way to expose the three real orders.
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
import '../../../../data/database/app_database.dart';

/// Human label for each band. Kept beside the enum's only other mapping (the
/// SQL in watchProjectList) so a rename is visible in one diff.
String filterLabel(ProjectFilter filter) {
  switch (filter) {
    case ProjectFilter.all:
      return 'All';
    case ProjectFilter.today:
      return 'Today';
    case ProjectFilter.thisWeek:
      return 'This Week';
    case ProjectFilter.older:
      return 'Older';
  }
}

String sortLabel(ProjectSort sort) {
  switch (sort) {
    case ProjectSort.modifiedDesc:
      return 'Last modified';
    case ProjectSort.createdDesc:
      return 'Date created';
    case ProjectSort.nameAsc:
      return 'Name A-Z';
  }
}

/// The segmented date bands, exactly as the reference lays them out: a surface100
/// capsule spanning the content width, with the selected segment filled blue600.
///
/// Horizontally scrollable rather than squeezed, because at 320dp with 200% text
/// four segments cannot all fit at a readable size and shrinking the type to
/// force them in is what the owner rejected.
class SegmentedBands extends StatelessWidget {
  const SegmentedBands({
    required this.filter,
    required this.onChanged,
    super.key,
  });

  final ProjectFilter filter;
  final ValueChanged<ProjectFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        height: AppSizes.segmentHeight,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.surface100,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final ProjectFilter value in ProjectFilter.values)
              _Segment(
                label: filterLabel(value),
                selected: value == filter,
                onTap: () => onChanged(value),
              ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      // Announced as a selection rather than four unrelated buttons, so a
      // screen-reader user hears which band is active.
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue600 : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: AppTypography.segment.copyWith(
                color: selected ? AppColors.white : AppColors.ink600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
