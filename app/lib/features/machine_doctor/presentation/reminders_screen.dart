/// m66 — Maintenance reminders: set local service reminders and see the
/// honest notification-permission state.
///
/// Due status is always computed from persisted dates — no badge without a
/// schedule. Permission denied never loses a schedule: the row is saved
/// either way and the blocked state is shown verbatim. Missed reminders
/// appear as what they are (overdue since a real date), not as a count.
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

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key, this.machineId});

  final String? machineId;

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  bool _showForm = false;
  String? _formMachineId;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _interval = TextEditingController();
  DateTime _due = DateTime.now().add(const Duration(days: 30));
  String _kind = 'once';
  bool _notify = true;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _formMachineId = widget.machineId;
    Future<void>(() async {
      final bool enabled = await ref
          .read(maintenanceNotifierProvider)
          .notificationsEnabled();
      if (mounted) {
        setState(() => _notificationsEnabled = enabled);
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _interval.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      setState(() => _due = picked);
    }
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    final String? machineId = _formMachineId;
    if (name.isEmpty || machineId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name and machine are required.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final int? interval =
        _kind == 'recurring' ? int.tryParse(_interval.text.trim()) : null;
    if (_kind == 'recurring' && (interval == null || interval <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A recurring reminder needs an interval in days.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    await repo.createSchedule(
      machineId: machineId,
      name: name,
      dueDate: _due,
      kind: _kind,
      intervalDays: interval,
      notifyEnabled: _notify,
    );
    // Reconcile so the platform queue mirrors the new row immediately.
    await ref.read(maintenanceScheduleServiceProvider).reconcile();
    if (!mounted) {
      return;
    }
    setState(() {
      _showForm = false;
      _name.clear();
      _interval.clear();
    });
  }

  Future<void> _act(
    MaintenanceScheduleRow row,
    String action,
  ) async {
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    switch (action) {
      case 'complete':
        await repo.completeSchedule(row.id);
      case 'cancel':
        await repo.cancelSchedule(row.id);
      case 'reschedule':
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: row.dueDate,
          firstDate: DateTime.now().subtract(const Duration(days: 1)),
          lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
        );
        if (picked != null) {
          await repo.reschedule(row.id, dueDate: picked);
        }
      default:
        return;
    }
    await ref.read(maintenanceScheduleServiceProvider).reconcile();
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final MachineDoctorRepository repo =
        ref.watch(machineDoctorRepositoryProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('reminders-back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.pushNamed('machineDoctor');
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text(
          'Maintenance reminders',
          style: AppTypography.sectionTitle,
        ),
      ),
      floatingActionButton: !_showForm
          ? FloatingActionButton.extended(
              key: const Key('reminder-add'),
              onPressed: () => setState(() => _showForm = true),
              backgroundColor: AppColors.blue600,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New reminder'),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: _showForm
                ? _form(repo)
                : StreamBuilder<List<MaintenanceScheduleRow>>(
                    stream: repo.watchSchedules(machineId: widget.machineId),
                    builder: (
                      BuildContext context,
                      AsyncSnapshot<List<MaintenanceScheduleRow>> snap,
                    ) {
                      final List<MaintenanceScheduleRow> rows =
                          snap.data ?? <MaintenanceScheduleRow>[];
                      if (rows.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'No reminders yet. Set one from a machine '
                              'record or the button below.',
                              style: AppTypography.emptyBody,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }
                      final DateTime now = DateTime.now();
                      final DateTime today =
                          DateTime(now.year, now.month, now.day);
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
                        children: <Widget>[
                          if (!_notificationsEnabled)
                            Container(
                              key: const Key('reminders-permission-blocked'),
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFDECEC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE8A0A0),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Notifications are blocked',
                                    style: AppTypography.cardTitle.copyWith(
                                      color: const Color(0xFFB3261E),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  const Text(
                                    'Reminders are saved and stay here, but '
                                    'the system will not show them until '
                                    'notifications are allowed for this app.',
                                    style: AppTypography.lightCardSubtitle,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  FilledButton.tonal(
                                    key: const Key(
                                      'reminders-request-permission',
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(maintenanceNotifierProvider)
                                          .requestNotificationsPermission();
                                      final bool enabled = await ref
                                          .read(maintenanceNotifierProvider)
                                          .notificationsEnabled();
                                      if (mounted) {
                                        setState(() =>
                                            _notificationsEnabled = enabled);
                                      }
                                    },
                                    child: const Text('Request permission'),
                                  ),
                                ],
                              ),
                            ),
                          for (final MaintenanceScheduleRow row in rows)
                            _rowCard(row, today),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _rowCard(MaintenanceScheduleRow row, DateTime today) {
    final bool overdue = row.status == 'pending' &&
        row.dueDate.isBefore(today.add(const Duration(days: 1)));
    return Container(
      key: Key('reminder-${row.id}'),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(row.name, style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xs),
              if (row.status == 'pending')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: overdue
                        ? const Color(0xFFFDECEC)
                        : AppColors.surface100,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    row.status == 'pending'
                        ? (overdue
                            ? 'Overdue since ${_date(row.dueDate)}'
                            : 'Due ${_date(row.dueDate)}')
                        : row.status,
                    style: AppTypography.statusChip.copyWith(
                      color: overdue
                          ? const Color(0xFFB3261E)
                          : AppColors.ink500,
                    ),
                  ),
                )
              else
                Text(row.status, style: AppTypography.statusChip),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            [
              row.kind,
              if (row.intervalDays != null)
                'every ${row.intervalDays} days',
              if (row.notifyEnabled) 'notification on'
              else 'notification off',
              if (row.lastNotifiedDate != null)
                'last queued ${_date(row.lastNotifiedDate!)}',
            ].join(' · '),
            style: AppTypography.cardSubtitle
                .copyWith(color: AppColors.ink500),
          ),
          if (row.status == 'pending')
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                TextButton(
                  key: Key('reminder-complete-${row.id}'),
                  onPressed: () => _act(row, 'complete'),
                  child: Text(
                    row.kind == 'recurring' ? 'Done — next cycle' : 'Complete',
                  ),
                ),
                TextButton(
                  key: Key('reminder-reschedule-${row.id}'),
                  onPressed: () => _act(row, 'reschedule'),
                  child: const Text('Reschedule'),
                ),
                TextButton(
                  key: Key('reminder-cancel-${row.id}'),
                  onPressed: () => _act(row, 'cancel'),
                  child: const Text('Cancel'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _form(MachineDoctorRepository repo) {
    return StreamBuilder<List<MachineRow>>(
      stream: repo.watchMachines(),
      builder: (BuildContext context, AsyncSnapshot<List<MachineRow>> snap) {
        final List<MachineRow> machines = snap.data ?? <MachineRow>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: <Widget>[
            Text('New reminder', style: AppTypography.pageTitle),
            const SizedBox(height: AppSpacing.lg),
            Text('Machine', style: AppTypography.fieldLabel),
            const SizedBox(height: AppSpacing.xs),
            DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
              initialValue: _formMachineId,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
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
                  setState(() => _formMachineId = value),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              key: const Key('reminder-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Reminder name (e.g. Bearing re-grease)',
                labelStyle: AppTypography.fieldLabel,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ListTile(
              key: const Key('reminder-due'),
              tileColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              title: const Text('Due date', style: AppTypography.fieldLabel),
              subtitle: Text(_date(_due)),
              trailing: const Icon(Icons.event_rounded),
              onTap: _pickDue,
            ),
            const SizedBox(height: AppSpacing.lg),
            SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: 'once',
                  label: Text('Once'),
                  icon: Icon(Icons.looks_one_rounded),
                ),
                ButtonSegment<String>(
                  value: 'recurring',
                  label: Text('Recurring'),
                  icon: Icon(Icons.repeat_rounded),
                ),
              ],
              selected: <String>{_kind},
              onSelectionChanged: (Set<String> value) =>
                  setState(() => _kind = value.first),
            ),
            if (_kind == 'recurring') ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              TextField(
                key: const Key('reminder-interval'),
                controller: _interval,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Interval (days between services)',
                  labelStyle: AppTypography.fieldLabel,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SwitchListTile(
              key: const Key('reminder-notify'),
              value: _notify,
              onChanged: (bool value) => setState(() => _notify = value),
              title: const Text(
                'Notifications',
                style: AppTypography.fieldLabel,
              ),
              subtitle: Text(
                _notificationsEnabled
                    ? 'Reminders appear at 09:00 local time on the due day.'
                    : 'Currently blocked — the reminder still saves.',
                style: AppTypography.lightCardSubtitle,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              key: const Key('reminder-save'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue600,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              ),
              child: Text(
                'Save reminder',
                style: AppTypography.actionLabel
                    .copyWith(color: AppColors.white),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextButton(
              onPressed: () => setState(() => _showForm = false),
              child: const Text('Discard'),
            ),
          ],
        );
      },
    );
  }
}
