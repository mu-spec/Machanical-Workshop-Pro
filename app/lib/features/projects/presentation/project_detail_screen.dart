/// Project details - the facts we actually store, and nothing else.
///
/// The reference screen shows a component illustration, four artefact rows
/// (Parts, Designs, Cut Plan, Quote) with counts and statuses, and a Material
/// Estimate of 18.4 kg / 4.6 m2. Phase 02 made **Parts** real: saved part
/// references attached to this project, each with its catalogue snapshot —
/// viewable and removable here (m59). Designs, Cut Plan, Quote and the
/// Material Estimate are still Phase 03-06 engines, and rendering a
/// placeholder number for any of them would be the single most misleading
/// thing this app could do. They are absent, and one honest line says why.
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
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../home/domain/project.dart';
import '../../cutting/application/cut_session.dart';
import '../../cutting/application/plan_service.dart';
import '../../identify/application/saved_parts.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/fabrication_repository.dart' show SavedFabricationDesign;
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
          _ProjectPartsSection(projectId: project.id),
          const SizedBox(height: AppSpacing.md),
          _ProjectWorkCard(projectId: project.id),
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
              const Text('Project record', style: AppTypography.cardHeading),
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

/// Phase 05: real linked rows for this project's fabrication designs
/// and cut plans. Absent data shows an em dash — never a fake entry,
/// never a count that was not read from the database. Quotes and
/// material estimates are still honestly labelled as not in this
/// version.
class _ProjectWorkCard extends ConsumerWidget {
  const _ProjectWorkCard({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Stream<List<SavedFabricationDesign>> designs = ref
        .watch(fabricationRepositoryProvider)
        .watchList(projectId: projectId);
    final Stream<List<CutJobRow>> jobs =
        ref.watch(planServiceProvider).watchJobsForProject(projectId);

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
                Icons.design_services_outlined,
                size: 18,
                color: AppColors.ink500,
              ),
              const SizedBox(width: AppSpacing.smm),
              Text('Work', style: AppTypography.cardHeading),
            ],
          ),
          const SizedBox(height: AppSpacing.smm),

          // Fabrication designs
          StreamBuilder<List<SavedFabricationDesign>>(
            stream: designs,
            builder: (BuildContext context,
                AsyncSnapshot<List<SavedFabricationDesign>> snap) {
              final List<SavedFabricationDesign> list =
                  snap.data ?? <SavedFabricationDesign>[];
              return _WorkRow(
                label: 'Designs',
                value: snap.hasError || list.isEmpty
                    ? '\u2014'
                    : '${list.length} saved',
                trailing: TextButton(
                  onPressed: () =>
                      context.push(AppRoutes.toolFabrication),
                  child: const Text('Open Studio'),
                ),
              );
            },
          ),

          // Cut plans — one expandable line per job, tap to reopen the
          // ORIGINAL stored result.
          StreamBuilder<List<CutJobRow>>(
            stream: jobs,
            builder:
                (BuildContext context, AsyncSnapshot<List<CutJobRow>> snap) {
              final List<CutJobRow> list =
                  snap.data ?? <CutJobRow>[];
              if (snap.hasError || list.isEmpty) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const _WorkRow(label: 'Cut plans', value: '\u2014'),
                    TextButton(
                      onPressed: () => context.push(
                          '${AppRoutes.toolCuttingSetup}?project=$projectId'),
                      child: const Text('Set up a cut job'),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final CutJobRow job in list)
                    _JobPlanRow(job: job, projectId: projectId),
                ],
              );
            },
          ),

          const SizedBox(height: AppSpacing.xs),
          const _WorkRow(label: 'Quotes', value: '\u2014'),
          const _WorkRow(label: 'Material estimates', value: '\u2014'),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Quotes and material estimates are not in this version — '
            'nothing is estimated here in the meantime.',
            style: AppTypography.emptyBody,
          ),
        ],
      ),
    );
  }
}

class _WorkRow extends StatelessWidget {
  const _WorkRow({required this.label, required this.value, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 132,
            child: Text(label, style: AppTypography.detailLabel),
          ),
          Expanded(
            child: Text(value,
                style: AppTypography.detailValue,
                textAlign: TextAlign.right),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _JobPlanRow extends ConsumerWidget {
  const _JobPlanRow({required this.job, required this.projectId});

  final CutJobRow job;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<List<CutPlanRow>>(
      stream: ref.watch(planServiceProvider).watchPlans(job.id),
      builder: (BuildContext context, AsyncSnapshot<List<CutPlanRow>> snap) {
        final List<CutPlanRow> plans = snap.data ?? <CutPlanRow>[];
        if (snap.hasError || plans.isEmpty) {
          return _WorkRow(label: job.name, value: '\u2014');
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(job.name, style: AppTypography.detailLabel),
              for (final CutPlanRow p in plans.take(5))
                InkWell(
                  onTap: () async {
                    final SavedPlan? saved = await ref
                        .read(planServiceProvider)
                        .reopen(p.id);
                    if (saved == null || !context.mounted) return;
                    ref.read(cutSessionProvider.notifier).attachSaved(
                          input: saved.input,
                          outcome: saved.plan,
                          strategy: p.strategy,
                          jobId: p.cutJobId,
                          planId: p.id,
                        );
                    context.push(AppRoutes.toolCuttingRun);
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          p.status == 'accepted'
                              ? Icons.check_circle_outline
                              : Icons.history,
                          size: 14,
                          color: p.status == 'accepted'
                              ? AppColors.statusSuccessFg
                              : AppColors.ink400,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            '${p.name} · ${p.strategy}',
                            style: AppTypography.fieldValue,
                          ),
                        ),
                        Text(p.status, style: AppTypography.fieldLabel),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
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

/// m59 — the project's saved part references: view, open, remove.
///
/// Backed by the live join over `project_parts` × `saved_parts` (orphans are
/// filtered there), so an association whose reference was deleted cannot
/// render. Removal detaches only the association — the saved reference itself
/// stays in Library, because losing a favourite to tidy a project list would
/// be silent data loss.
class _ProjectPartsSection extends ConsumerWidget {
  const _ProjectPartsSection({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SavedPartRow>> parts =
        ref.watch(savedPartsForProjectProvider(projectId));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: parts.when(
        loading: () => const Row(
          children: <Widget>[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpacing.sm),
            Text('Loading parts…', style: AppTypography.projectMeta),
          ],
        ),
        error: (Object e, StackTrace _) => Text(
          'Parts unavailable ($e). Nothing was changed.',
          style: AppTypography.projectMeta,
        ),
        data: (List<SavedPartRow> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.extension_rounded,
                    size: 18, color: AppColors.blue700),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Parts (${rows.length})',
                    style: AppTypography.cardHeading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (rows.isEmpty)
              Text(
                'No saved parts attached yet. Save a candidate from any '
                'results screen and attach it here — each one keeps its '
                'catalogue snapshot.',
                style:
                    AppTypography.projectMeta.copyWith(color: AppColors.ink500),
              )
            else
              for (final SavedPartRow row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.smm),
                  child: InkWell(
                    borderRadius:
                        BorderRadius.circular(AppSpacing.optionChipRadius),
                    onTap: () =>
                        context.push(AppRoutes.identifyPartPath(row.partId)),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.bookmark_rounded,
                            size: 16, color: AppColors.blue700),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(row.designation,
                                  style: AppTypography.projectTitle),
                              if (row.note != null && row.note!.isNotEmpty)
                                Text(
                                  row.note!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.projectMeta.copyWith(
                                    color: AppColors.ink500,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove from this project',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.link_off_rounded,
                              size: 18, color: AppColors.ink500),
                          onPressed: () => ref
                              .read(appDatabaseProvider)
                              .detachSavedPartFromProject(
                                projectId: projectId,
                                savedPartId: row.id,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
