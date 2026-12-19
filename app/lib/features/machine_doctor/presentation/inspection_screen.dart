/// m65 — Inspection checklist: a reviewed, illustrative run.
///
/// Two phases in one route: pick machine + checklist (resuming any
/// in-progress run), then perform the run — prerequisites shown first,
/// every item recorded with an explicit outcome, unresolved items reviewed
/// before the explicit Save. An unfinished run is never auto-completed,
/// and completion carries the honest "not a safety certificate"
/// statement (checklists.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../data/machine_doctor_repository.dart';
import '../domain/checklists.dart';

class InspectionScreen extends ConsumerStatefulWidget {
  const InspectionScreen({super.key, this.machineId, this.inspectionId});

  final String? machineId;
  final String? inspectionId;

  @override
  ConsumerState<InspectionScreen> createState() => _InspectionScreenState();
}

class _InspectionScreenState extends ConsumerState<InspectionScreen> {
  String? _inspectionId;
  String? _machineId;
  String? _checklistKey;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _inspectionId = widget.inspectionId;
    _machineId = widget.machineId;
  }

  Future<void> _start(String machineId, ChecklistDefinition def) async {
    final InspectionRow row =
        await ref.read(machineDoctorRepositoryProvider).startInspection(
              machineId: machineId,
              checklistKey: def.key,
              itemKeys: <String>[
                for (final ChecklistItem item in def.items) item.key,
              ],
            );
    if (!mounted) {
      return;
    }
    setState(() => _inspectionId = row.id);
  }

  Future<void> _saveRun(
    InspectionRow row,
    List<InspectionItemRow> items,
    ChecklistDefinition def,
  ) async {
    final int unresolved =
        items.where((InspectionItemRow i) => i.unresolved).length;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Save inspection?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              unresolved == 0
                  ? 'Every item has been reviewed.'
                  : '$unresolved item(s) are marked "requires attention".',
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(kInspectionNoClearanceStatement),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep reviewing'),
          ),
          FilledButton(
            key: const Key('inspection-confirm-save'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save inspection'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _saving = true);
    await ref.read(machineDoctorRepositoryProvider).completeInspection(row.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Inspection saved. Unresolved items stay on the record.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    setState(() {
      _saving = false;
      _inspectionId = null;
      _checklistKey = null;
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.pushNamed('machineDoctor');
    }
  }

  @override
  Widget build(BuildContext context) {
    final MachineDoctorRepository repo =
        ref.watch(machineDoctorRepositoryProvider);
    if (_inspectionId != null) {
      return _buildRun(repo);
    }
    return _buildPicker(repo);
  }

  Widget _buildPicker(MachineDoctorRepository repo) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('inspection-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text(
          'Component inspection',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: StreamBuilder<List<MachineRow>>(
              stream: repo.watchMachines(),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<MachineRow>> snap,
              ) {
                final List<MachineRow> machines =
                    snap.data ?? <MachineRow>[];
                if (machines.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Add a machine record before running a checklist.',
                        style: AppTypography.emptyBody,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final String? machineId = _machineId ?? widget.machineId;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  children: <Widget>[
                    Text(
                      'Reviewed checklist',
                      style: AppTypography.pageTitle,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const Text(
                      kInspectionIllustrativeNotice,
                      style: AppTypography.lightCardSubtitle,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Machine', style: AppTypography.fieldLabel),
                    const SizedBox(height: AppSpacing.xs),
                    DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
                      initialValue: machineId,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.border,
                          ),
                        ),
                      ),
                      items: <DropdownMenuItem<String>>[
                        for (final MachineRow m in machines)
                          DropdownMenuItem<String>(
                            value: m.id,
                            child: Text('${m.name} (${m.assetId})'),
                          ),
                      ],
                      onChanged: (String? value) =>
                          setState(() => _machineId = value),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (machineId != null) ...<Widget>[
                      StreamBuilder<List<InspectionRow>>(
                        stream: repo.watchInspections(machineId: machineId),
                        builder: (
                          BuildContext context,
                          AsyncSnapshot<List<InspectionRow>> s,
                        ) {
                          final List<InspectionRow> open = <InspectionRow>[
                            for (final InspectionRow r
                                in (s.data ?? <InspectionRow>[]))
                              if (r.status == 'in_progress') r,
                          ];
                          if (open.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Resume in progress',
                                style: AppTypography.fieldLabel,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (final InspectionRow r in open)
                                ListTile(
                                  key: Key('inspection-resume-${r.id}'),
                                  tileColor: AppColors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  title: Text(r.checklistKey),
                                  subtitle: const Text('Not finished — resume'),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => setState(
                                    () => _inspectionId = r.id,
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.lg),
                            ],
                          );
                        },
                      ),
                    ],
                    Text('Checklist', style: AppTypography.fieldLabel),
                    const SizedBox(height: AppSpacing.xs),
                    for (final ChecklistDefinition def in kChecklists)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Material(
                          color: AppColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          child: InkWell(
                            key: Key('checklist-${def.key}'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: machineId == null
                                ? null
                                : () => _start(machineId, def),
                            child: Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    def.title,
                                    style: AppTypography.lightCardTitle,
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    def.applicability,
                                    style: AppTypography.lightCardSubtitle
                                        .copyWith(color: AppColors.ink500),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    '${def.items.length} items',
                                    style: AppTypography.lightCardSubtitle,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRun(MachineDoctorRepository repo) {
    return StreamBuilder<InspectionRow?>(
      stream: repo.watchInspection(_inspectionId!),
      builder: (BuildContext context, AsyncSnapshot<InspectionRow?> snap) {
        final InspectionRow? row = snap.data;
        if (row == null) {
          return const Scaffold(
            backgroundColor: AppColors.canvas,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (row.status == 'complete') {
          // Saved from under us — fall back to the picker.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _inspectionId = null);
            }
          });
          return const Scaffold(
            backgroundColor: AppColors.canvas,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final ChecklistDefinition? def = kChecklists
            .where((ChecklistDefinition d) => d.key == row.checklistKey)
            .firstOrNull;
        if (def == null) {
          return const Scaffold(
            backgroundColor: AppColors.canvas,
            body: Center(child: Text('Checklist definition missing.')),
          );
        }
        return StreamBuilder<List<InspectionItemRow>>(
          stream: repo.watchInspectionItems(row.id),
          builder: (
            BuildContext context,
            AsyncSnapshot<List<InspectionItemRow>> itemsSnap,
          ) {
            final List<InspectionItemRow> items =
                itemsSnap.data ?? <InspectionItemRow>[];
            final int unresolved =
                items.where((InspectionItemRow i) => i.unresolved).length;
            return Scaffold(
              backgroundColor: AppColors.canvas,
              appBar: AppBar(
                backgroundColor: AppColors.canvas,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                leading: IconButton(
                  key: const Key('inspection-run-back'),
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: AppColors.navy900,
                  tooltip: 'Back',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                ),
                title: Text(
                  def.title,
                  style: AppTypography.sectionTitle,
                ),
              ),
              floatingActionButton: FloatingActionButton.extended(
                key: const Key('inspection-save'),
                onPressed: _saving || items.isEmpty
                    ? null
                    : () => _saveRun(row, items, def),
                backgroundColor: AppColors.blue600,
                foregroundColor: AppColors.white,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save inspection'),
              ),
              body: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.contentMaxWidth,
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7E8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF0C36D)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Before you start',
                                style: AppTypography.fieldLabel,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (final String p in def.prerequisites)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.xxs,
                                  ),
                                  child: Text(
                                    '• $p',
                                    style: AppTypography.lightCardSubtitle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (unresolved > 0) ...<Widget>[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            key: const Key('inspection-unresolved-banner'),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFDECEC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE8A0A0),
                              ),
                            ),
                            child: Text(
                              '$unresolved unresolved item(s) — review them '
                              'before saving.',
                              style: AppTypography.lightCardSubtitle.copyWith(
                                color: const Color(0xFFB3261E),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        for (final InspectionItemRow item in items)
                          _ItemCard(
                            item: item,
                            def: def,
                            onOutcome: (String outcome) => repo
                                .setInspectionItem(
                              inspectionId: row.id,
                              itemKey: item.itemKey,
                              outcome: outcome,
                              note: item.note,
                              attachmentId: item.attachmentId,
                            ),
                            onNote: (String note) => repo.setInspectionItem(
                              inspectionId: row.id,
                              itemKey: item.itemKey,
                              outcome: item.outcome,
                              note: note,
                              attachmentId: item.attachmentId,
                            ),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          kInspectionNoClearanceStatement,
                          style: AppTypography.lightCardSubtitle
                              .copyWith(color: AppColors.ink500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ItemCard extends StatefulWidget {
  const _ItemCard({
    required this.item,
    required this.def,
    required this.onOutcome,
    required this.onNote,
  });

  final InspectionItemRow item;
  final ChecklistDefinition def;
  final ValueChanged<String> onOutcome;
  final ValueChanged<String> onNote;

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: widget.item.note);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ChecklistItem? meta = widget.def.items
        .where((ChecklistItem i) => i.key == widget.item.itemKey)
        .firstOrNull;
    return Container(
      key: Key('inspection-item-${widget.item.itemKey}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(meta?.description ?? widget.item.itemKey,
              style: AppTypography.lightCardTitle),
          if (meta != null && meta.safetyNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              meta.safetyNote,
              style: AppTypography.warningBody,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final InspectionOutcome outcome in InspectionOutcome.values)
                ChoiceChip(
                  key: Key(
                    'outcome-${widget.item.itemKey}-${outcome.name}',
                  ),
                  label: Text(outcome.label),
                  selected: widget.item.outcome == outcome.name,
                  selectedColor: outcome == InspectionOutcome.requiresAttention
                      ? const Color(0xFFFDECEC)
                      : AppColors.folderChipBottom,
                  checkmarkColor: outcome == InspectionOutcome.requiresAttention
                      ? const Color(0xFFB3261E)
                      : AppColors.blue600,
                  onSelected: (_) => widget.onOutcome(outcome.name),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: Key('note-${widget.item.itemKey}'),
            controller: _note,
            onChanged: widget.onNote,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
              labelStyle: AppTypography.fieldLabel,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}
