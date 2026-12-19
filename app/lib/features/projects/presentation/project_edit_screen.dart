/// m59's edit half — the full project metadata form: name, job number,
/// customer, status, priority, due date and notes, plus duplicate,
/// archive/reopen. Job numbers are free text (the user owns the scheme);
/// duplicates surface as a friendly conflict, never a crash. Historical
/// snapshots of issued documents are untouched by any edit here.
library;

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

class ProjectEditScreen extends ConsumerStatefulWidget {
  const ProjectEditScreen({required this.projectId, super.key});

  final String projectId;

  @override
  ConsumerState<ProjectEditScreen> createState() => _ProjectEditScreenState();
}

class _ProjectEditScreenState extends ConsumerState<ProjectEditScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _jobNumber = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _dueDate = TextEditingController();

  String _status = 'draft';
  String _priority = 'normal';
  String? _customerId;
  DateTime? _dueAt;
  Project? _loaded;
  bool _missing = false;
  bool _busy = false;
  String? _error;

  static const List<String> _statuses = <String>[
    'draft', 'active', 'on-hold', 'completed', 'cancelled',
  ];
  static const List<String> _priorities = <String>[
    'low', 'normal', 'high', 'urgent',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Project> projects =
        await ref.read(projectListProvider.future);
    final Project? p = projects
        .where((Project p) => p.id == widget.projectId)
        .firstOrNull;
    if (!mounted) return;
    if (p == null) {
      setState(() => _missing = true);
      return;
    }
    _name.text = p.name;
    _jobNumber.text = p.jobNumber ?? '';
    _notes.text = p.notes;
    _status = p.status;
    _priority = p.priority;
    _customerId = p.customerId;
    _dueAt = p.dueDate;
    _dueDate.text = p.dueDate == null ? '' : _date(p.dueDate!);
    setState(() => _loaded = p);
  }

  String _date(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _name.dispose();
    _jobNumber.dispose();
    _notes.dispose();
    _dueDate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Project name is required.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ProjectWriteResult outcome =
        await ref.read(projectActionsProvider).edit(
              _loaded!,
              name: name,
              jobNumber: _jobNumber.text.trim().isEmpty
                  ? null
                  : _jobNumber.text.trim(),
              customerId: _customerId,
              status: _status,
              priority: _priority,
              dueDate: _dueAt,
              notes: _notes.text,
            );
    if (!mounted) return;
    switch (outcome) {
      case ProjectConflict(:final String message):
        setState(() {
          _busy = false;
          _error = message;
        });
      case ProjectSaved():
        context.pop();
      case ProjectRejected(:final validation):
        setState(() {
          _busy = false;
          _error = validation.message;
        });
      case ProjectWriteFailed():
        setState(() {
          _busy = false;
          _error = 'The project could not be saved. Nothing changed.';
        });
    }
  }

  Future<void> _duplicate() async {
    setState(() => _busy = true);
    final ProjectWriteResult outcome = await ref
        .read(projectActionsProvider)
        .duplicate(_loaded!);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (outcome) {
      case ProjectSaved(:final Project project):
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copy created — history and artifacts were '
                'copied where they could be; nothing was shared between '
                'the two projects.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pushReplacementNamed('projectEdit',
            pathParameters: <String, String>{'id': project.id});
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The copy could not be created.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _toggleArchive() async {
    if (_loaded == null) return;
    if (_loaded!.isArchived) {
      await ref.read(projectActionsProvider).reopen(_loaded!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Project reopened.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _load();
      }
    } else {
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Archive project?'),
          content: const Text(
              'The project keeps its artifacts, lines and history — it '
              'moves out of the live list. Issued documents are untouched.'),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Archive')),
          ],
        ),
      );
      if (ok == true && mounted) {
        await ref.read(projectActionsProvider).delete(_loaded!);
        if (mounted) context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_missing) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Project'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: Center(
          child:
              Text('This project no longer exists.', style: AppTypography.emptyBody),
        ),
      );
    }
    final AsyncValue<List<CustomerRow>> customers =
        ref.watch(customerListProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Edit project'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _busy ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: _loaded == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: <Widget>[
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.optionCardRadius),
                    ),
                    child: Text(_error!,
                        style: AppTypography.fieldError
                            .copyWith(color: AppColors.danger)),
                  ),
                _label('Name *'),
                _field(_name, 'Project name'),
                const SizedBox(height: AppSpacing.md),
                _label('Job number'),
                _field(_jobNumber, 'Your scheme — e.g. JOB-2026-014'),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Free text on purpose — you own the numbering. Duplicate '
                  'numbers are refused with a clear message.',
                  style: AppTypography.lightCardSubtitle,
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Customer'),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.search),
                  onTap: () async {
                    final List<CustomerRow> rows = customers.valueOrNull ?? <CustomerRow>[];
                    final CustomerRow? pick =
                        await showDialog<CustomerRow>(
                      context: context,
                      builder: (BuildContext ctx) => SimpleDialog(
                        title: const Text('Choose customer'),
                        children: <Widget>[
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, null),
                            child: const Text('No customer'),
                          ),
                          for (final CustomerRow c in rows.where(
                              (CustomerRow c) =>
                                  c.archivedAt == null ||
                                  c.id == _customerId))
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(ctx, c),
                              child: Text(c.name),
                            ),
                        ],
                      ),
                    );
                    if (pick != null || _customerId != null) {
                      setState(() => _customerId = pick?.id);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.smm),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius:
                          BorderRadius.circular(AppRadius.search),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text('Linked customer',
                            style: AppTypography.fieldLabel),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          (customers.valueOrNull ?? <CustomerRow>[])
                                  .where((CustomerRow c) =>
                                      c.id == _customerId)
                                  .firstOrNull
                                  ?.name ??
                              'None',
                          style: AppTypography.fieldValue,
                        ),
                        const Icon(Icons.unfold_more,
                            size: 14, color: AppColors.ink400),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _chips('Status', _statuses, _status,
                    (String v) => setState(() => _status = v)),
                const SizedBox(height: AppSpacing.md),
                _chips('Priority', _priorities, _priority,
                    (String v) => setState(() => _priority = v)),
                const SizedBox(height: AppSpacing.md),
                _label('Due date'),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.search),
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: _dueAt ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() {
                        _dueAt = picked;
                        _dueDate.text = _date(picked);
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.smm),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius:
                          BorderRadius.circular(AppRadius.search),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text('Due', style: AppTypography.fieldLabel),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _dueAt == null ? 'Not set' : _dueDate.text,
                          style: AppTypography.fieldValue,
                        ),
                        const Icon(Icons.calendar_today,
                            size: 14, color: AppColors.ink400),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Notes'),
                TextField(
                  controller: _notes,
                  maxLines: 4,
                  decoration: _decoration('Context, constraints, links'),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_busy ? 'Saving…' : 'Save project'),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: _busy ? null : _duplicate,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: const Text('Duplicate project'),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: _busy ? null : _toggleArchive,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_loaded!.isArchived
                      ? 'Reopen project'
                      : 'Archive project'),
                ),
                if (_loaded!.isArchived) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Archived — history and artifacts kept, out of the '
                    'live list.',
                    style: AppTypography.lightCardSubtitle,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _label(String t) => Text(t, style: AppTypography.fieldLabel);

  Widget _chips(String label, List<String> options, String selected,
      ValueChanged<String> onPick) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(label),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          children: <Widget>[
            for (final String o in options)
              ChoiceChip(
                label: Text(o),
                selected: selected == o,
                onSelected: (_) => onPick(o),
              ),
          ],
        ),
      ],
    );
  }

  Widget _field(TextEditingController c, String hint) => TextField(
        controller: c,
        decoration: _decoration(hint),
      );

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.searchHint,
        filled: true,
        fillColor: AppColors.white,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.search),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );
}
