/// Design Studio hub (Phase 09 §2, §19).
///
/// Saved-assembly list with full CRUD affordances: open (exact reopen,
/// no regeneration), rename, duplicate, delete, project association,
/// plus New. Lives under Library → Design Studio (per Navigation
/// Flows: the studio is a Library category, not a daily workshop
/// tool). Advanced workspace kept separate from everyday tools.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase09_repository.dart';
import '../application/studio_controller.dart';
import '../application/studio_providers.dart';

class DesignStudioHubScreen extends ConsumerWidget {
  const DesignStudioHubScreen({super.key});

  MechanicalAssemblyRepository _repo(WidgetRef ref) =>
      MechanicalAssemblyRepository(ref.read(appDatabaseProvider));

  Future<void> _newAssembly(BuildContext context, WidgetRef ref) async {
    final TextEditingController field =
        TextEditingController(text: 'New assembly');
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('New assembly'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, field.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    ref.read(studioControllerProvider).startNewDraft(name: name);
    context.pushNamed('designStudioEdit');
  }

  Future<void> _rename(BuildContext context, WidgetRef ref,
      MechanicalAssemblyRow row) async {
    final TextEditingController field =
        TextEditingController(text: row.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Rename assembly'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, field.text.trim()),
              child: const Text('Rename')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await _repo(ref).rename(row.id, name);
    final session = ref.read(studioControllerProvider);
    if (session.persistedId == row.id) session.rename(name);
  }

  Future<void> _assignProject(
      BuildContext context, WidgetRef ref, MechanicalAssemblyRow row) async {
    final List<ProjectRow> projects =
        await ref.read(appDatabaseProvider).watchProjectList(now: DateTime.now()).first;
    if (!context.mounted) return;
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text('Assign to project', style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              title: const Text('No project'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final ProjectRow p in projects)
              ListTile(
                title: Text(p.name),
                onTap: () => Navigator.pop(ctx, p.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final projectId = picked.isEmpty ? null : picked;
    await _repo(ref).setProject(row.id, projectId);
    final session = ref.read(studioControllerProvider);
    if (session.persistedId == row.id) session.setProject(projectId);
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, MechanicalAssemblyRow row) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete assembly?'),
        content: Text(
            '"${row.name}" will be removed. '
            'This cannot be undone.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final StudioController c = ref.read(studioControllerProvider);
    if (c.persistedId == row.id) c.startNewDraft();
    await _repo(ref).delete(row.id);
  }

  Future<void> _duplicate(
      BuildContext context, WidgetRef ref, MechanicalAssemblyRow row) async {
    final String newId = await _repo(ref).duplicate(row.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Duplicated — opening the copy.'),
        duration: Duration(seconds: 1)));
    context.pushNamed('designStudioEdit',
        queryParameters: <String, String>{'assembly': newId});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Stream<List<MechanicalAssemblyRow>> stream = _repo(ref).watchAll();
    final StudioController session = ref.watch(studioControllerProvider);
    final bool hasDraft = session.persistedId == null &&
        session.assembly.components.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              height: AppSizes.settingsHeaderHeight,
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                  AppSpacing.md, AppSpacing.gutter, AppSpacing.smm),
              child: Row(
                children: <Widget>[
                  Semantics(
                    button: true,
                    label: 'Back',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => context.pop(),
                      borderRadius:
                          BorderRadius.circular(AppRadius.thumbWell),
                      child: const SizedBox(
                        width: AppSpacing.minTouchTarget,
                        height: AppSpacing.minTouchTarget,
                        child: Icon(Icons.arrow_back_rounded,
                            size: 24, color: AppColors.navy900),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Design Studio',
                            style: AppTypography.pageTitle),
                        Text('Assemblies · simulation · BOM · export',
                            style: AppTypography.pageSubtitle
                                .copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'New assembly',
                    excludeSemantics: true,
                    child: FilledButton.icon(
                      onPressed: () => _newAssembly(context, ref),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('New'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue600,
                        minimumSize:
                            const Size(0, AppSizes.actionHeight),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<MechanicalAssemblyRow>>(
                stream: stream,
                builder: (BuildContext ctx,
                    AsyncSnapshot<List<MechanicalAssemblyRow>> snap) {
                  final List<MechanicalAssemblyRow> rows =
                      snap.data ?? const <MechanicalAssemblyRow>[];
                  if (rows.isEmpty && !hasDraft) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.architecture_rounded,
                                size: 44, color: AppColors.borderStrong),
                            const SizedBox(height: AppSpacing.md),
                            Text('No assemblies yet',
                                style: AppTypography.sectionTitle),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Build a gear train, shaft line, belt drive or '
                              'four-bar linkage — simulated with honest, '
                              'ideal kinematics.',
                              textAlign: TextAlign.center,
                              style: AppTypography.cardSubtitle.copyWith(
                                  color: AppColors.ink500),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                        AppSpacing.xs, AppSpacing.gutter, AppSpacing.xl),
                    children: <Widget>[
                      if (hasDraft) _draftCard(context, ref),
                      for (final MechanicalAssemblyRow row in rows)
                        _rowCard(context, ref, row),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _draftCard(BuildContext context, WidgetRef ref) {
    final StudioController c = ref.read(studioControllerProvider);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.statusInfoBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.blue600),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.edit_rounded, color: AppColors.blue600),
        title: Text('${c.assembly.name} · unsaved draft',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
            '${c.assembly.components.length} component(s) in this session'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.pushNamed('designStudioEdit'),
      ),
    );
  }

  Widget _rowCard(
      BuildContext context, WidgetRef ref, MechanicalAssemblyRow row) {
    final DateTime updated = row.updatedAt.toLocal();
    final String when =
        '${updated.year}-${updated.month.toString().padLeft(2, '0')}-'
        '${updated.day.toString().padLeft(2, '0')} '
        '${updated.hour.toString().padLeft(2, '0')}:'
        '${updated.minute.toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.smm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.architecture_rounded,
            color: AppColors.blue600),
        title: Text(row.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          'rev ${row.revision} · $when'
          '${row.projectId != null ? ' · project' : ''}',
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (String v) {
            switch (v) {
              case 'rename':
                _rename(context, ref, row);
              case 'duplicate':
                _duplicate(context, ref, row);
              case 'project':
                _assignProject(context, ref, row);
              case 'delete':
                _delete(context, ref, row);
            }
          },
          itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
            const PopupMenuItem<String>(
                value: 'rename', child: Text('Rename')),
            const PopupMenuItem<String>(
                value: 'duplicate', child: Text('Duplicate')),
            const PopupMenuItem<String>(
                value: 'project', child: Text('Assign project')),
            PopupMenuItem<String>(
              value: 'delete',
              child:
                  Text('Delete', style: TextStyle(color: AppColors.danger)),
            ),
          ],
        ),
        onTap: () => context.pushNamed('designStudioEdit',
            queryParameters: <String, String>{'assembly': row.id}),
      ),
    );
  }
}
