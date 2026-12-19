/// Projects dashboard - the real list of saved projects.
///
/// Everything on this screen reads from the database: the rows, the counts, the
/// date chips, the search results and the filter bands. There is no sample data
/// anywhere in this file.
///
/// Layout note: the control row (segmented bands + sort) is fixed below the app
/// bar and only the list scrolls. That keeps the band the user chose visible
/// while they scroll their results, which matters once a shop has a few hundred
/// jobs.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../home/domain/project.dart';
import '../application/project_actions.dart';
import '../domain/project_name.dart';
import 'widgets/date_chip.dart';
import 'widgets/filter_bar.dart';
import 'widgets/project_card.dart';
import 'widgets/projects_scaffold.dart';
import 'widgets/projects_search_field.dart';
import 'widgets/projects_states.dart';

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Project>> async = ref.watch(projectListProvider);
    final ProjectFilter filter = ref.watch(projectFilterProvider);
    final ProjectSort sort = ref.watch(projectSortProvider);
    final String search = ref.watch(projectSearchProvider);
    final bool searchOpen = ref.watch(projectSearchOpenProvider);

    // One clock reading for the whole build, so every chip's tone and every
    // row's band agree. Reading DateTime.now() per row would let a project
    // change band halfway down a long list.
    final DateTime now = DateTime.now();

    return ProjectsScaffold(
      title: 'Projects',
      subtitle: 'Manage your workshop jobs',
      // No back chevron: the dashboard is a bottom-navigation destination, not
      // a pushed screen, and the reference shows it the same way.
      //
      // Search and sort sit in the header so the body below matches the
      // approved reference exactly - segmented bands, then cards. The reference
      // shows no inline search row and no visible sort control on this screen,
      // and adding either there would have changed the layout the owner asked to
      // preserve.
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _HeaderIcon(
            label: searchOpen ? 'Close search' : 'Search projects',
            icon: searchOpen ? Icons.close_rounded : Icons.search_rounded,
            active: searchOpen,
            onTap: () => ref.read(projectSearchOpenProvider.notifier).state =
                !searchOpen,
          ),
          const SizedBox(width: AppSpacing.xxs),
          _HeaderIcon(
            label: 'Sort by ${sortLabel(sort)}',
            icon: Icons.swap_vert_rounded,
            active: false,
            onTap: () => _pickSort(context, ref, sort),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Revealed on demand, so the default screen keeps the reference's
          // exact composition. The reference shows this state on its own
          // screen, which is what this reproduces.
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: searchOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      0,
                      AppSpacing.gutter,
                      AppSpacing.md,
                    ),
                    child: ProjectsSearchField(
                      value: search,
                      onChanged: (String value) => ref
                          .read(projectSearchProvider.notifier)
                          .state = value,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: SegmentedBands(
              filter: filter,
              onChanged: (ProjectFilter value) =>
                  ref.read(projectFilterProvider.notifier).state = value,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Stack(
              children: <Widget>[
                async.when(
                  loading: () => const ProjectsLoading(),
                  error: (Object error, StackTrace stack) => ProjectsError(
                    onRetry: () => ref.invalidate(projectListProvider),
                  ),
                  data: (List<Project> projects) {
                    if (projects.isEmpty) {
                      return _emptyState(
                        context,
                        ref,
                        searchActive: search.trim().isNotEmpty,
                        filterActive: filter != ProjectFilter.all,
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.gutter,
                        0,
                        AppSpacing.gutter,
                        AppSpacing.xxl,
                      ),
                      itemCount: projects.length,
                      separatorBuilder: (BuildContext context, int index) =>
                          const SizedBox(height: AppSpacing.cardGap),
                      itemBuilder: (BuildContext context, int index) {
                        final Project project = projects[index];
                        return ProjectCard(
                          key: ValueKey<String>(project.id),
                          project: project,
                          tone: _toneFor(project.updatedAt, now),
                          onTap: () => context.pushNamed(
                            'projectDetail',
                            pathParameters: <String, String>{'id': project.id},
                          ),
                          onMenu: () => _showRowActions(context, ref, project),
                        );
                      },
                    );
                  },
                ),
                // The reference's create affordance: a floating action button,
                // bottom right, above the navigation bar. This replaces the
                // header button, which was a deviation from the approved
                // reference.
                Positioned(
                  right: AppSpacing.gutter,
                  bottom: AppSpacing.lg,
                  child: _CreateFab(
                    onTap: () => context.pushNamed('projectCreate'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickSort(
    BuildContext context,
    WidgetRef ref,
    ProjectSort current,
  ) async {
    final ProjectSort? chosen = await showModalBottomSheet<ProjectSort>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => _SortSheet(current: current),
    );
    if (chosen != null) {
      ref.read(projectSortProvider.notifier).state = chosen;
    }
  }

  /// Empty is two different situations. Distinguish them, so a typo in the
  /// search box does not read as "you have no projects".
  Widget _emptyState(
    BuildContext context,
    WidgetRef ref, {
    required bool searchActive,
    required bool filterActive,
  }) {
    if (!searchActive && !filterActive) {
      return ProjectsEmpty(
        onCreate: () => context.pushNamed('projectCreate'),
      );
    }
    return ProjectsNoMatches(
      searchActive: searchActive,
      filterActive: filterActive,
      onClearSearch: () => ref.read(projectSearchProvider.notifier).state = '',
      onClearFilter: () =>
          ref.read(projectFilterProvider.notifier).state = ProjectFilter.all,
    );
  }

  static DateChipTone _toneFor(DateTime updatedAt, DateTime now) {
    if (ProjectDates.isSameDay(updatedAt, now)) {
      return DateChipTone.today;
    }
    final DateTime weekStart = DateTime(now.year, now.month, now.day - 6);
    if (!updatedAt.toLocal().isBefore(weekStart)) {
      return DateChipTone.thisWeek;
    }
    return DateChipTone.older;
  }

  Future<void> _showRowActions(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => _RowActions(
        project: project,
        onEdit: () {
          Navigator.of(sheetContext).pop();
          context.pushNamed(
            'projectEdit',
            pathParameters: <String, String>{'id': project.id},
          );
        },
        onDelete: () {
          Navigator.of(sheetContext).pop();
          _confirmDelete(context, ref, project);
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => DeleteProjectDialog(
            projectName: project.name,
          ),
        ) ??
        false;
    if (!confirmed) return;

    final ProjectWriteResult result =
        await ref.read(projectActionsProvider).delete(project);
    if (!context.mounted) return;
    if (result is ProjectWriteFailed) {
      _showFailure(context, 'The project could not be deleted.');
    }
  }

  static void _showFailure(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: AppTypography.projectMeta),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// A quiet icon button for the app bar. Not filled: the only filled element on
/// this screen is the create button, which is where the reference puts the
/// emphasis.
class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.thumbWell),
        child: SizedBox(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: Icon(
            icon,
            size: 22,
            color: active ? AppColors.blue600 : AppColors.ink600,
          ),
        ),
      ),
    );
  }
}

/// The reference's floating create button.
class _CreateFab extends StatelessWidget {
  const _CreateFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Create project',
      excludeSemantics: true,
      child: Material(
        color: AppColors.blue600,
        shape: const CircleBorder(),
        elevation: 6,
        shadowColor: AppColors.shadowNavy,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: AppSizes.createFab,
            height: AppSizes.createFab,
            child: Icon(Icons.add_rounded, size: 28, color: AppColors.white),
          ),
        ),
      ),
    );
  }
}

/// Sort options, as a sheet rather than a menu so the three real orders are
/// labelled in full rather than abbreviated into a popup row.
class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.current});

  final ProjectSort current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // Same fix as the row-actions sheet: ListTile needs a Material ancestor to
      // paint its ink onto. A decorated Container is not one, and the framework
      // asserts exactly that the moment this sheet is opened.
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.smm),
        child: Material(
          color: AppColors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.smm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child:
                      Text('Sort projects', style: AppTypography.cardHeading),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              for (final ProjectSort value in ProjectSort.values)
                ListTile(
                  title:
                      Text(sortLabel(value), style: AppTypography.fieldValue),
                  trailing: value == current
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.blue600,
                          size: 20,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(value),
                ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The row action sheet: Edit and Delete, nothing else.
///
/// The reference also shows Phase 06 destinations on this sheet. Offering them
/// now would be two controls that do nothing, so they are absent rather than
/// disabled - a disabled control still promises a capability.
class _RowActions extends StatelessWidget {
  const _RowActions({
    required this.project,
    required this.onEdit,
    required this.onDelete,
  });

  final Project project;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // Material, not a bare decorated Container. ListTile paints its
      // background and ink splash onto the nearest Material ancestor; inside a
      // bottom sheet there is none, and the framework asserts exactly that.
      // The rounded shape still clips to one card, and the margin keeps the
      // sheet floating clear of the screen edge.
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.smm),
        child: Material(
          color: AppColors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.smm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    project.name,
                    style: AppTypography.cardHeading,
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              ListTile(
                leading: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.ink600,
                ),
                title: const Text(
                  'Rename project',
                  style: AppTypography.fieldValue,
                ),
                onTap: onEdit,
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
                title: Text(
                  'Delete project',
                  style: AppTypography.fieldValue.copyWith(
                    color: AppColors.danger,
                  ),
                ),
                onTap: onDelete,
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Deletion confirmation. Names the project, states what actually happens
/// (nothing is erased from the device; the row is marked deleted), and makes the
/// destructive action the one that is visually distinct.
class DeleteProjectDialog extends StatelessWidget {
  const DeleteProjectDialog({required this.projectName, super.key});

  final String projectName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.emptyState),
      ),
      title: const Text('Delete project?', style: AppTypography.emptyTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '"$projectName" will be removed from your projects.',
            style: AppTypography.emptyBody,
          ),
          const SizedBox(height: AppSpacing.smm),
          const Text(
            'The record stays on your device and can be restored in a later '
            'version; nothing is overwritten.',
            style: AppTypography.projectMeta,
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
            foregroundColor: AppColors.ink600,
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.action),
            ),
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
