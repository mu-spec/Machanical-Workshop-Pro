/// The three honest states of the Projects dashboard.
///
/// Same discipline as Home's Recent Projects: a real spinner while the database
/// opens, a real empty state on a fresh install, and a real error with a retry
/// when the database cannot be read. There is no fourth "demo" state.
///
/// The empty state distinguishes two genuinely different situations that would
/// otherwise look identical: no projects at all, and no projects matching the
/// current search. Telling a user "no projects" while they have four and a typo
/// in the search box would be a lie, and a dead end.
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

class ProjectsLoading extends StatelessWidget {
  const ProjectsLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: AppColors.blue600,
          semanticsLabel: 'Loading projects',
        ),
      ),
    );
  }
}

/// No projects exist yet.
class ProjectsEmpty extends StatelessWidget {
  const ProjectsEmpty({required this.onCreate, super.key});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return _StateCard(
      icon: Icons.folder_open_rounded,
      title: 'No projects yet',
      body: 'A project keeps one job together - its name, and later its parts, '
          'cut plans and quotes. Create the first one to get started.',
      action: FilledButton(
        onPressed: onCreate,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blue600,
          minimumSize: const Size(
            AppSpacing.minTouchTarget,
            AppSizes.actionHeight,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.action),
          ),
        ),
        child: const Text('Create project', style: AppTypography.actionLabel),
      ),
    );
  }
}

/// Projects exist, but none match the current search or date band.
///
/// Offers the two real ways out - clear the search, or show all dates - rather
/// than only restating the problem.
class ProjectsNoMatches extends StatelessWidget {
  const ProjectsNoMatches({
    required this.searchActive,
    required this.filterActive,
    required this.onClearSearch,
    required this.onClearFilter,
    super.key,
  });

  final bool searchActive;
  final bool filterActive;
  final VoidCallback onClearSearch;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final String body;
    if (searchActive && filterActive) {
      body = 'No project matches that name in the selected dates.';
    } else if (searchActive) {
      body = 'No project name contains that text.';
    } else {
      body = 'No project was modified in that period.';
    }

    return _StateCard(
      icon: Icons.search_off_rounded,
      title: 'No matches',
      body: body,
      action: Wrap(
        spacing: AppSpacing.smm,
        runSpacing: AppSpacing.smm,
        children: <Widget>[
          if (searchActive)
            TextButton(
              onPressed: onClearSearch,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSizes.actionHeight,
                ),
                foregroundColor: AppColors.blue600,
              ),
              child: const Text('Clear search'),
            ),
          if (filterActive)
            TextButton(
              onPressed: onClearFilter,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSizes.actionHeight,
                ),
                foregroundColor: AppColors.blue600,
              ),
              child: const Text('Show all dates'),
            ),
        ],
      ),
    );
  }
}

/// The database could not be read. Says so, and offers a retry.
class ProjectsError extends StatelessWidget {
  const ProjectsError({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateCard(
      icon: Icons.error_outline_rounded,
      title: 'Could not open your projects',
      body: 'The local database did not respond. Your projects have not been '
          'lost or overwritten.',
      action: TextButton(
        onPressed: onRetry,
        style: TextButton.styleFrom(
          minimumSize: const Size(
            AppSpacing.minTouchTarget,
            AppSizes.actionHeight,
          ),
          foregroundColor: AppColors.blue600,
        ),
        child: const Text('Try again'),
      ),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.emptyState),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 30, color: AppColors.blue600),
              const SizedBox(height: AppSpacing.md),
              Text(title, style: AppTypography.emptyTitle),
              const SizedBox(height: AppSpacing.xs),
              Text(body, style: AppTypography.emptyBody),
              const SizedBox(height: AppSpacing.smm),
              Align(alignment: Alignment.centerLeft, child: action),
            ],
          ),
        ),
      ),
    );
  }
}
