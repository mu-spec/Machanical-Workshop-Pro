/// m22 — Bearing matches (and the generic candidate results for every
/// family) + the m30 no-verified-match state + mpart-select save flow.
///
/// Reference: `crops/04-matches.png` — summary line, candidate cards with
/// Best Match badge, Compare and Save to Project actions, bottom bar kept
/// visible by the shell.
///
/// Honesty rules implemented here:
///
///  * the count in the header is the genuine `resultCount`;
///  * entered values render beside catalogue values on every card
///    (`dimensionEvidence`), so a Δ outside tolerance can never hide;
///  * an unmatched search shows [NoMatchState] with the matcher's own
///    explanation and pops back to untouched inputs;
///  * Save to Project requires an explicit destination (mpart-select): the
///    sheet offers create-new, existing project, or save-without-project —
///    never an automatic save.
///
/// The same screen serves bearings, fasteners, seals, belts and fittings:
/// the family only changes the header and where "Edit search" returns.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../catalog/domain/catalog_record.dart';
import '../../home/domain/project.dart';
import '../../home/presentation/new_project_dialog.dart';
import '../../projects/application/project_actions.dart';
import '../application/identify_controller.dart';
import '../application/saved_parts.dart';
import '../domain/identify_types.dart';
import 'identify_widgets.dart';

/// Which finder "Edit search" returns to, per family key.
String _finderRouteFor(String? family) => switch (family) {
      'bearing' => AppRoutes.identifyBearings,
      'fastener' => AppRoutes.identifyFasteners,
      'seal' => AppRoutes.identifySeals,
      'belt' => AppRoutes.identifyBelts,
      'fitting' => AppRoutes.identifyFittings,
      _ => AppRoutes.identify,
    };

String _familyLabelFor(String? family) => switch (family) {
      'bearing' => 'Bearing matches',
      'fastener' => 'Thread candidates',
      'seal' => 'Seal candidates',
      'belt' => 'Belt candidates',
      'fitting' => 'Fitting candidates',
      _ => 'Matches',
    };

class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final IdentifyState state = ref.watch(identifyControllerProvider);
    final MatchResult? result = state.result;

    if (result == null) {
      // Deep link or cleared state: honest empty, never a fabricated list.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IdentifyHeader(
            title: 'Matches',
            onBack: () => context.pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: NoMatchState(
                explanation:
                    'There is no search to show yet. Run a search from the '
                    'identify dashboard — nothing is invented here to fill '
                    'this screen.',
                onEditSearch: () => context.go(AppRoutes.identify),
              ),
            ),
          ),
        ],
      );
    }

    final EnteredQuery query =
        state.resultQuery ?? const EnteredQuery(summary: '');
    final List<RankedCandidate> candidates = result.candidates;
    final Set<String> selected = state.compareSelection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: _familyLabelFor(state.resultFamily),
          onBack: () => context.pop(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Summary line: entered query + genuine count.
                Text(
                  candidates.isEmpty
                      ? query.summary
                      : '${query.summary.isEmpty ? '' : '${query.summary} · '}'
                          '${candidates.length} result${candidates.length == 1 ? '' : 's'}',
                  style: AppTypography.projectMeta
                      .copyWith(color: AppColors.ink600),
                ),
                const SizedBox(height: AppSpacing.md),
                if (candidates.isEmpty)
                  NoMatchState(
                    explanation: result.noMatchExplanation ??
                        'No verified match in this catalogue.',
                    onEditSearch: () =>
                        context.push(_finderRouteFor(state.resultFamily)),
                  )
                else ...<Widget>[
                  if (result.truncated)
                    _Banner(
                      text: 'Search narrowed to the first candidates the '
                          'indexed query returned — refine the dimensions '
                          'to be sure nothing was missed.',
                    ),
                  for (final String note in result.notes) _Banner(text: note),
                  for (int i = 0; i < candidates.length; i++)
                    _candidateCard(context, ref, state, candidates[i], i),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ),
        if (candidates.isNotEmpty)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.smm,
                AppSpacing.gutter,
                AppSpacing.smm,
              ),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  OutlinedButton.icon(
                      onPressed: selected.length >= 2
                          ? () => context.push(AppRoutes.identifyCompare)
                          : null,
                      icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                      label: Text(
                        selected.length >= 2
                            ? 'Compare (${selected.length})'
                            : 'Compare',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.blue700,
                        disabledForegroundColor: AppColors.ink400,
                        side: BorderSide(
                          color: selected.length >= 2
                              ? AppColors.blue600
                              : AppColors.border,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.optionChipRadius,
                          ),
                        ),
                      ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryActionButton(
                      label: 'Save to Project',
                      icon: Icons.bookmark_add_outlined,
                      enabled: selected.length == 1,
                      onPressed: () => _openSaveSheet(
                        context,
                        ref,
                        candidates.firstWhere(
                          (RankedCandidate c) =>
                              c.record.id == selected.first,
                        ),
                      ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _candidateCard(
    BuildContext context,
    WidgetRef ref,
    IdentifyState state,
    RankedCandidate candidate,
    int index,
  ) {
    final CatalogRecord record = candidate.record;
    final EnteredQuery query =
        state.resultQuery ?? const EnteredQuery(summary: '');
    final bool selectedForCompare =
        state.compareSelection.contains(record.id);
    final bool canToggle = selectedForCompare ||
        state.compareSelection.length < kCompareMax;

    return CandidateCard(
      designation: record.designation,
      description: record.description,
      evidence: dimensionEvidence(
        record: record,
        enteredBoreM: query.boreM,
        enteredOuterM: query.outerM,
        enteredWidthM: query.widthM,
        enteredCrossSectionM: query.crossSectionM,
        enteredMajorDiaM: query.majorDiaM,
        enteredPitchM: query.pitchM,
        enteredTopWidthM: query.topWidthM,
      ),
      badge: index == 0 ? 'Best Match' : null,
      reasons: candidate.reasons,
      selectedForCompare: selectedForCompare,
      compareEnabled: canToggle,
      onCompareToggled: () => ref
          .read(identifyControllerProvider.notifier)
          .toggleCompare(record.id),
      onTap: () => context.push(AppRoutes.identifyPartPath(record.id)),
    );
  }

  Future<void> _openSaveSheet(
    BuildContext context,
    WidgetRef ref,
    RankedCandidate candidate,
  ) async {
    await showSaveToProjectSheet(context, candidate);
  }
}

/// Public entry to the mpart-select sheet — the detail screen shares the
/// exact same flow (create / existing project / save without a project),
/// so there is only one save implementation in the app.
Future<void> showSaveToProjectSheet(
  BuildContext context,
  RankedCandidate candidate,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (BuildContext sheetContext) =>
        _SaveToProjectSheet(candidate: candidate),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.statusInfoBg,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
      ),
      child: Text(
        text,
        style: AppTypography.projectMeta
            .copyWith(color: AppColors.statusInfoFg, fontSize: 12.5),
      ),
    );
  }
}

/// mpart-select — select project for part. Explicit destination, no
/// automatic save: create a named project, pick an existing one, or save the
/// reference without attaching it anywhere.
class _SaveToProjectSheet extends ConsumerStatefulWidget {
  const _SaveToProjectSheet({required this.candidate});

  final RankedCandidate candidate;

  @override
  ConsumerState<_SaveToProjectSheet> createState() =>
      _SaveToProjectSheetState();
}

class _SaveToProjectSheetState extends ConsumerState<_SaveToProjectSheet> {
  bool _busy = false;

  Future<void> _save({String? projectId}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final int version = await ref.read(catalogueVersionProvider.future);
      final AppDatabase db = ref.read(appDatabaseProvider);
      final SavedPartsCompanion row = buildSavedPart(
        record: widget.candidate.record,
        catalogueVersion: version,
        now: DateTime.now(),
      );
      await db.insertSavedPart(row);
      final String savedId = row.id.value;
      if (projectId != null) {
        await db.attachSavedPartToProject(
          projectId: projectId,
          savedPartId: savedId,
          now: DateTime.now(),
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              projectId == null
                  ? '${widget.candidate.record.designation} saved to your '
                      'references.'
                  : '${widget.candidate.record.designation} saved and '
                      'attached to the project.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createProjectAndSave() async {
    final String? name = await showNewProjectDialog(context);
    if (name == null || !mounted) return;
    final ProjectWriteResult result =
        await ref.read(projectActionsProvider).create(name);
    if (!mounted) return;
    if (result is ProjectSaved) {
      await _save(projectId: result.project.id);
    } else if (result is ProjectRejected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.validation.message)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The project could not be created.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Project>> projectsAsync =
        ref.watch(allProjectsForSearchProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.lg,
          AppSpacing.gutter,
          AppSpacing.lg,
        ),
        child: ListView(
          shrinkWrap: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: <Widget>[
            Text('Save to project', style: AppTypography.projectTitle),
            const SizedBox(height: 2),
            Text(
              '${widget.candidate.record.designation} — choose where it goes. '
              'Nothing is saved until you pick.',
              style: AppTypography.projectMeta,
            ),
            const SizedBox(height: AppSpacing.lg),
            ListTile(
              leading: const Icon(Icons.add_circle_outline_rounded,
                  color: AppColors.blue700),
              title: Text('New project', style: AppTypography.projectTitle),
              subtitle: Text('Create a named project', style: AppTypography.projectMeta),
              onTap: _busy ? null : _createProjectAndSave,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
                side: const BorderSide(color: AppColors.border),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            projectsAsync.when(
                data: (List<Project> projects) => projects.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          'No existing projects yet — create one above or '
                          'save the reference without a project.',
                          style: AppTypography.projectMeta,
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: <Widget>[
                          for (final Project p in projects)
                            ListTile(
                              leading: const Icon(
                                Icons.folder_open_rounded,
                                color: AppColors.ink600,
                              ),
                              title: Text(
                                p.name,
                                style: AppTypography.projectTitle,
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.ink400,
                              ),
                              onTap: _busy
                                  ? null
                                  : () => _save(projectId: p.id),
                            ),
                        ],
                      ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: LinearProgressIndicator(),
                ),
                error: (Object e, StackTrace _) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Projects could not be loaded ($e).',
                    style: AppTypography.projectMeta,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              onPressed: _busy ? null : () => _save(),
              icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
              label: const Text('Save without a project'),
            ),
          ],
        ),
      ),
    );
  }
}
