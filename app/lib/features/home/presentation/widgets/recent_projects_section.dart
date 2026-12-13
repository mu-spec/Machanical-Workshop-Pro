/// Recent Projects: section header, three honest states, and the list.
///
/// The three states are real, not decorative:
///   * loading — a real spinner, used only while the Drift stream first emits
///   * empty   — what a fresh install actually shows
///   * error   — what happens if the database cannot be opened, with a retry
///   * list    — actual rows the user created
///
/// There is no fourth "demo" state. Mock projects are design artefacts and are
/// never compiled into the app.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/providers/app_providers.dart';
import '../../domain/project.dart';
import 'empty_projects_card.dart';
import 'project_tile.dart';

class RecentProjectsSection extends ConsumerWidget {
  const RecentProjectsSection({
    required this.onCreateProject,
    required this.onOpenProject,
    required this.onViewAll,
    super.key,
  });

  final VoidCallback onCreateProject;
  final ValueChanged<Project> onOpenProject;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Project>> async = ref.watch(recentProjectsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionHeader(onViewAll: onViewAll),
        AnimatedSwitcher(
          duration: AppMotion.resolve(context, AppMotion.enter),
          switchInCurve: AppMotion.standard,
          // Plain FadeTransition, deliberately without a `mounted` guard.
          //
          // The previous version checked `mounted` inside this builder, which was
          // both wrong and unnecessary:
          //   * wrong — `RecentProjectsSection` is a ConsumerWidget. `mounted`
          //     only exists on State, so the identifier did not resolve at all.
          //   * unnecessary — this builder is invoked from build/layout of a
          //     widget that is by definition in the tree. AnimatedSwitcher owns
          //     the animation lifecycle of the outgoing children and disposes
          //     its controllers in its own dispose(). Guarding here would not
          //     prevent a post-dispose frame; it would only add a branch that
          //     can never be true.
          // Opacity-only fade. AnimatedSwitcher additionally wraps the *outgoing*
          // child in ExcludeSemantics + IgnorePointer for the duration of the
          // cross-fade, so for ~220ms after a state change the previous state's
          // content is invisible to accessibility. Nothing here relies on that
          // content; the incoming child is the semantics-bearing one and is
          // never excluded, which is why the populated list is reachable as soon
          // as the fade starts.
          transitionBuilder: (Widget child, Animation<double> animation) =>
              FadeTransition(opacity: animation, child: child),

          child: async.when(
            // A spinner is only shown when the stream has not emitted within
            // one frame. In practice the first emit is synchronous with the
            // first frame from local SQLite, so this state is rarely visible —
            // and a spinner that flashes for one frame would be worse than none.
            loading: () => const _LoadingProjects(
              key: ValueKey<String>('projects-loading'),
            ),
            error: (Object error, StackTrace stack) => _ProjectsError(
              key: const ValueKey<String>('projects-error'),
              onRetry: () => ref.invalidate(recentProjectsProvider),
            ),
            data: (List<Project> projects) {
              if (projects.isEmpty) {
                return EmptyProjectsCard(
                  key: const ValueKey<String>('projects-empty'),
                  onCreateProject: onCreateProject,
                );
              }
              return _ProjectsList(
                key: const ValueKey<String>('projects-list'),
                projects: projects,
                onOpenProject: onOpenProject,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.onViewAll});

  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 6dp top: with the card column's 2dp bottom padding this is the
      // approved 8dp gap below the Diagnose card. The bottom 8dp is the
      // section's own rhythm and is left alone.
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Flexible(
            child: Text('Recent Projects', style: AppTypography.sectionTitle),
          ),
          Semantics(
            button: true,
            label: 'View all projects',
            excludeSemantics: true,
            child: InkWell(
              onTap: onViewAll,
              borderRadius: BorderRadius.circular(8),
              // 48dp minimum target: the label is small but the tap area is not.
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'View All',
                    style: AppTypography.sectionAction,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectsList extends StatelessWidget {
  const _ProjectsList({
    required this.projects,
    required this.onOpenProject,
    super.key,
  });

  final List<Project> projects;
  final ValueChanged<Project> onOpenProject;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.emptyState),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0A1930),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x140A1930),
            blurRadius: 26,
            offset: Offset(0, 10),
            spreadRadius: -20,
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < projects.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                indent: AppSizes.dividerIndent,
                color: AppColors.border,
              ),
            ProjectTile(
              project: projects[i],
              onTap: () => onOpenProject(projects[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingProjects extends StatelessWidget {
  const _LoadingProjects({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 96,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.emptyState),
        border: Border.all(color: AppColors.border),
      ),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.blue600,
            semanticsLabel: 'Loading projects',
          ),
        ),
      ),
    );
  }
}

/// A real failure, stated plainly with a way out. No silent fallback to an
/// empty list, because that would look like "no projects" when the truth is
/// "the database did not open".
class _ProjectsError extends StatelessWidget {
  const _ProjectsError({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.emptyState),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Could not open your projects',
            style: AppTypography.emptyTitle,
          ),
          const SizedBox(height: 4),
          const Text(
            'The local database did not respond. Your data has not been lost — '
            'nothing has been written over it.',
            style: AppTypography.emptyBody,
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
              foregroundColor: AppColors.blue600,
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
