/// The date chip on a project row.
///
/// This is the reference's status chip (C008) with its geometry, weight and
/// palette kept exactly, filled from a real timestamp instead of a status the
/// schema cannot store. The three palettes are the reference's In Progress /
/// Completed / Draft colours, mapped to how recently the project was touched:
/// today, this week, older. Nothing is stored and nothing is invented - the
/// label is a formatted date and the palette is a reading of that same date.
///
/// When Phase 06 adds genuine status, this widget is replaced by one fed from a
/// status column. Until then the alternative would be either a dead chip or a
/// fabricated one, both of which the owner ruled out.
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
import '../../domain/project_name.dart';

/// How recent a project is, as far as the chip is concerned.
enum DateChipTone { today, thisWeek, older }

class DateChip extends StatelessWidget {
  const DateChip({
    required this.date,
    required this.tone,
    super.key,
  });

  final DateTime date;

  /// Which palette to use. Computed by the row from the same clock it used to
  /// decide the filter band, so chip colour and filter membership cannot
  /// disagree.
  final DateChipTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSizes.statusChipHeight,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          ProjectDates.chip(date),
          style: AppTypography.statusChip.copyWith(color: _foreground),
        ),
      ),
    );
  }

  Color get _background {
    switch (tone) {
      case DateChipTone.today:
        return AppColors.statusSuccessBg;
      case DateChipTone.thisWeek:
        return AppColors.statusInfoBg;
      case DateChipTone.older:
        return AppColors.statusWarningBg;
    }
  }

  Color get _foreground {
    switch (tone) {
      case DateChipTone.today:
        return AppColors.statusSuccessFg;
      case DateChipTone.thisWeek:
        return AppColors.statusInfoFg;
      case DateChipTone.older:
        return AppColors.statusWarningFg;
    }
  }
}
