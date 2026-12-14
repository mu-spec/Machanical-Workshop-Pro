/// Project details - the facts we actually store, and nothing else.
///
/// The reference screen shows a component illustration, four artefact rows
/// (Parts, Designs, Cut Plan, Quote) with counts and statuses, and a Material
/// Estimate of 18.4 kg / 4.6 m2. None of that exists: those are Phase 02-06
/// engines, and rendering a placeholder number for a material estimate would be
/// the single most misleading thing this app could do. They are absent, and one
/// honest line at the bottom says why.
///
/// What remains is real: the name, when it was created, when it was last
/// modified, that it is stored on this device, and the two actions that exist -
/// rename and delete.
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
import '../../home/domain/project.dart';
import '../application/project_actions.dart';
import '../domain/project_name.dart';
import 'projects_screen.dart' show DeleteProjectDialog;
import 'widgets/date_chip.dart';
import 'widgets/projects_scaffold.dart';

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({required this.projectId, super.key});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Project?> async =
        ref.watch(projectByIdProvider(projectId));

    return async.when(
      loading: () => ProjectsScaffold(
        title: 'Project',
        onBack: () => Navigator.of(context).maybePop(),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.blue600,
              semanticsLabel: 'Loading project',
            ),
          ),
        ),
      ),
      error: (Object error, StackTrace stack) => ProjectsScaffold(
        title: 'Project',
        onBack: () => Navigator.of(context).maybePop(),
        child: _NotFound(
          title: 'Could not open this project',
          body: 'The local database did not respond. Nothing has been '
              'changed.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(projectByIdProvider(projectId)),
        ),
      ),
      data: (Project? project) {
        if (project == null) {
          // Deleted on another screen, or reached by a stale link. Say so
          // rather than showing a blank record.
          return ProjectsScaffold(
            title: 'Project',
            onBack: () => Navigator.of(context).maybePop(),
            child: _NotFound(
              title: 'Project not found',
              body: 'This project no longer exists. It may have been deleted.',
              actionLabel: 'Back to projects',
              onAction: () => Navigator.of(context).maybePop(),
            ),
          );
        }
        return _Details(project: project);
      },
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProjectsScaffold(
      title: project.name,
      onBack: () => Navigator.of(context).maybePop(),
      trailing: _MenuButton(project: project),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.smm,
          AppSpacing.gutter,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          _RecordCard(project: project),
          const SizedBox(height: AppSpacing.md),
          _UnavailableCard(),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () => context.pushNamed(
              'projectEdit',
              pathParameters: <String, String>{'id': project.id},
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue600,
              minimumSize: const Size.fromHeight(AppSizes.actionHeight),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.action),
              ),
            ),
            child: const Text(
              'Rename project',
              style: AppTypography.actionLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends ConsumerWidget {
  const _MenuButton({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      button: true,
      label: 'Project actions',
      excludeSemantics: true,
      child: PopupMenuButton<String>(
        tooltip: 'Project actions',
        onSelected: (String value) async {
          if (value == 'delete') {
            await _confirmDelete(context, ref);
          }
        },
        itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
          const PopupMenuItem<String>(
            value: 'delete',
            child: Text('Delete project'),
          ),
        ],
        child: const SizedBox(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: Icon(
            Icons.more_vert_rounded,
            size: 22,
            color: AppColors.navy900,
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) =>
              DeleteProjectDialog(projectName: project.name),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;

    final ProjectWriteResult result =
        await ref.read(projectActionsProvider).delete(project);
    if (!context.mounted) return;

    if (result is ProjectWriteFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The project could not be deleted.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    // Back to the list; the row is gone from it.
    Navigator.of(context).maybePop();
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0A1930),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x140A1930),
            blurRadius: 22,
            offset: Offset(0, 9),
            spreadRadius: -18,
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('Project record', style: AppTypography.cardHeading),
              const Spacer(),
              DateChip(
                date: project.updatedAt,
                tone: DateChipTone.thisWeek,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Row(label: 'Name', value: project.name),
          const _ThinRule(),
          _Row(
            label: 'Created',
            value: ProjectDates.chipWithTime(project.createdAt),
          ),
          const _ThinRule(),
          _Row(
            label: 'Last modified',
            value: ProjectDates.chipWithTime(project.updatedAt),
          ),
          const _ThinRule(),
          const _Row(
            label: 'Storage',
            value: 'On this device',
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(label, style: AppTypography.detailLabel),
          ),
          const SizedBox(width: AppSpacing.smm),
          Expanded(
            child: Text(
              value,
              style: AppTypography.detailValue,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinRule extends StatelessWidget {
  const _ThinRule();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: AppColors.border);
  }
}

/// The one honest statement about what this screen does not show.
class _UnavailableCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.ink500,
              ),
              const SizedBox(width: AppSpacing.smm),
              Text('Not in this version', style: AppTypography.cardHeading),
            ],
          ),
          const SizedBox(height: AppSpacing.smm),
          const Text(
            'Parts, designs, cut plans, quotes and material estimates are not '
            'available yet. They arrive with the fabrication and calculation '
            'phases, and none of them is estimated here in the meantime.',
            style: AppTypography.emptyBody,
          ),
        ],
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.search_off_rounded,
              size: 30,
              color: AppColors.blue600,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: AppTypography.emptyTitle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              style: AppTypography.emptyBody,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.smm),
            TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
