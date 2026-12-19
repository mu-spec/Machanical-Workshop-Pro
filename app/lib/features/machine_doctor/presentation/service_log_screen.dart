/// m64 — Service log entry: record completed work against a machine.
///
/// Fields are the approved set — date, work performed, parts replaced
/// (linked to real stock records), next service (optional) — plus the
/// honest extras the record table carries (reported issue, observations,
/// findings, unresolved carried forward, technician typed by the user).
/// Photos are picked and attached to this record only after it saves
/// (create-before-attach). No fake signatures, no invented readings:
/// every value here is typed by the person doing the work.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../features/attachments/attachment_service.dart';
import '../../cutting/application/stock_service.dart';
import '../data/machine_doctor_repository.dart';

class ServiceLogScreen extends ConsumerStatefulWidget {
  const ServiceLogScreen({super.key, this.machineId});

  final String? machineId;

  @override
  ConsumerState<ServiceLogScreen> createState() => _ServiceLogScreenState();
}

class _ServiceLogScreenState extends ConsumerState<ServiceLogScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String? _machineId;
  DateTime _date = DateTime.now();
  DateTime? _nextService;
  String _type = 'preventive';
  final TextEditingController _reported = TextEditingController();
  final TextEditingController _work = TextEditingController();
  final TextEditingController _observations = TextEditingController();
  final TextEditingController _findings = TextEditingController();
  final TextEditingController _unresolved = TextEditingController();
  final TextEditingController _technician = TextEditingController();
  final TextEditingController _labour = TextEditingController();
  final TextEditingController _partsCost = TextEditingController();
  final TextEditingController _other = TextEditingController();
  String _currency = 'PKR';
  final List<_PendingPart> _parts = <_PendingPart>[];
  final List<PickedAttachment> _photos = <PickedAttachment>[];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _machineId = widget.machineId;
  }

  @override
  void dispose() {
    _reported.dispose();
    _work.dispose();
    _observations.dispose();
    _findings.dispose();
    _unresolved.dispose();
    _technician.dispose();
    _labour.dispose();
    _partsCost.dispose();
    _other.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _pickNext() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _nextService ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      setState(() => _nextService = picked);
    }
  }

  Future<void> _addPart() async {
    final StockService stock = ref.read(stockServiceProvider);
    final _PendingPart? chosen = await showDialog<_PendingPart>(
      context: context,
      builder: (BuildContext ctx) => _StockPickDialog(stock: stock),
    );
    if (chosen != null) {
      setState(() => _parts.add(chosen));
    }
  }

  Future<void> _addPhoto() async {
    final AttachmentService attachments =
        ref.read(attachmentServiceProvider);
    try {
      final PickedAttachment? picked = await attachments.pickPending();
      if (picked != null) {
        setState(() => _photos.add(picked));
      }
    } on AttachmentException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not add that photo (${e.failure.name}).'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _machineId == null) {
      if (_machineId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Choose the machine this service was on.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    setState(() => _saving = true);
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    try {
      final ServiceRecordRow row = await repo.createServiceRecord(
        machineId: _machineId!,
        serviceDate: _date,
        serviceType: _type,
        reportedIssue: _reported.text.trim(),
        workPerformed: _work.text.trim(),
        observations: _observations.text.trim(),
        findings: _findings.text.trim(),
        unresolved: _unresolved.text.trim(),
        nextServiceDate: _nextService,
        technician: _technician.text.trim(),
        labourMinor: (int.tryParse(_labour.text.trim()) ?? 0),
        partsMinor: (int.tryParse(_partsCost.text.trim()) ?? 0),
        otherMinor: (int.tryParse(_other.text.trim()) ?? 0),
        currency: _currency,
        parts: <ServicePartInput>[
          for (final _PendingPart p in _parts)
            ServicePartInput(
              stockItemId: p.stockItemId,
              quantity: p.quantity,
              note: p.label,
            ),
        ],
      );
      // Photos attach to THIS record (subject kind 'service'), never to
      // stock or to the project list.
      final AttachmentService attachments =
          ref.read(attachmentServiceProvider);
      for (final PickedAttachment photo in _photos) {
        await attachments.addBytes(
          projectId: null,
          fileName: photo.name,
          bytes: photo.bytes,
          subjectKind: 'service',
          subjectId: row.id,
        );
      }
      if (!mounted) {
        return;
      }
      // A saved entry with a next date suggests a reminder — reconcile so
      // any existing schedules keep mirroring the rows.
      await ref.read(maintenanceScheduleServiceProvider).reconcile();
      if (!mounted) {
        return;
      }
      context.pop();
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The entry could not be saved. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  static String _dateLabel(DateTime d) =>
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
          key: const Key('service-log-back'),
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
          'Service log entry',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: Form(
              key: _formKey,
              child: StreamBuilder<List<MachineRow>>(
                stream: repo.watchMachines(),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<MachineRow>> snap,
                ) {
                  final List<MachineRow> machines =
                      snap.data ?? <MachineRow>[];
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                    children: <Widget>[
                      Text('Machine', style: AppTypography.fieldLabel),
                      const SizedBox(height: AppSpacing.xs),
                      DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
                        initialValue: _machineId,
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
                      ListTile(
                        key: const Key('service-date'),
                        tileColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        title: const Text(
                          'Date',
                          style: AppTypography.fieldLabel,
                        ),
                        subtitle: Text(_dateLabel(_date)),
                        trailing: const Icon(Icons.event_rounded),
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
                        initialValue: _type,
                        decoration: const InputDecoration(
                          labelText: 'Service type',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(
                            value: 'preventive',
                            child: Text('Preventive'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'corrective',
                            child: Text('Corrective'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'inspection',
                            child: Text('Inspection'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'other',
                            child: Text('Other'),
                          ),
                        ],
                        onChanged: (String? value) =>
                            setState(() => _type = value ?? 'other'),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('service-reported'),
                        controller: _reported,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Reported issue',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('service-work'),
                        controller: _work,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Work performed',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                        validator: (String? v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Record what was done.'
                                : null,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _observations,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Observations',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _findings,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Findings',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('service-unresolved'),
                        controller: _unresolved,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText:
                              'Unresolved issues carried forward (optional)',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ListTile(
                        key: const Key('service-next'),
                        tileColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        title: const Text(
                          'Next service (optional)',
                          style: AppTypography.fieldLabel,
                        ),
                        subtitle: Text(
                          _nextService == null
                              ? 'Not set'
                              : _dateLabel(_nextService!),
                        ),
                        trailing: const Icon(Icons.event_repeat_rounded),
                        onTap: _pickNext,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _technician,
                        decoration: const InputDecoration(
                          labelText: 'Technician / contractor (as typed)',
                          labelStyle: AppTypography.fieldLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Parts replaced', style: AppTypography.fieldLabel),
                      const SizedBox(height: AppSpacing.xs),
                      for (final _PendingPart p in _parts)
                        Container(
                          key: Key('service-part-${p.stockItemId}'),
                          margin: const EdgeInsets.only(
                            bottom: AppSpacing.xs,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${p.label} × ${p.quantity}',
                                  style: AppTypography.lightCardSubtitle,
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _parts.remove(p)),
                                icon: const Icon(Icons.close_rounded, size: 18),
                                tooltip: 'Remove part link',
                              ),
                            ],
                          ),
                        ),
                      OutlinedButton.icon(
                        key: const Key('service-add-part'),
                        onPressed: _addPart,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text(
                          'Link a stock item (consumption is a separate '
                          'explicit action)',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Expenses (optional)', style: AppTypography.fieldLabel),
                      const SizedBox(height: AppSpacing.xs),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextField(
                              controller: _labour,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Labour',
                                labelStyle: AppTypography.fieldLabel,
                                isDense: true,
                              ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                              controller: _partsCost,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Parts',
                                labelStyle: AppTypography.fieldLabel,
                                isDense: true,
                              ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                              controller: _other,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Other',
                                labelStyle: AppTypography.fieldLabel,
                                isDense: true,
                              ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                              controller: TextEditingController(
                                text: _currency,
                              ),
                              onChanged: (String v) => _currency = v.trim(),
                              decoration: const InputDecoration(
                                labelText: 'CCY',
                                labelStyle: AppTypography.fieldLabel,
                                isDense: true,
                              ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Photos', style: AppTypography.fieldLabel),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          for (final PickedAttachment p in _photos)
                            Chip(
                              key: Key('service-photo-${p.name}'),
                              label: Text(p.name),
                              onDeleted: () =>
                                  setState(() => _photos.remove(p)),
                            ),
                          ActionChip(
                            key: const Key('service-add-photo'),
                            avatar: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Add photo'),
                            onPressed: _addPhoto,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      FilledButton(
                        key: const Key('service-save'),
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.blue600,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.lg,
                          ),
                        ),
                        child: Text(
                          'Save entry',
                          style: AppTypography.actionLabel
                              .copyWith(color: _saving ? AppColors.ink600 : AppColors.white),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingPart {
  const _PendingPart({
    required this.stockItemId,
    required this.label,
    required this.quantity,
  });

  final String stockItemId;
  final String label;
  final int quantity;
}

class _StockPickDialog extends StatefulWidget {
  const _StockPickDialog({required this.stock});

  final StockService stock;

  @override
  State<_StockPickDialog> createState() => _StockPickDialogState();
}

class _StockPickDialogState extends State<_StockPickDialog> {
  final TextEditingController _qty = TextEditingController(text: '1');
  _PendingPart? _chosen;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Link a stock item'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            StreamBuilder<List<StockItemRow>>(
              stream: widget.stock.watchStock(),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<StockItemRow>> snap,
              ) {
                final List<StockItemRow> items =
                    snap.data ?? <StockItemRow>[];
                if (items.isEmpty) {
                  return const Text(
                    'No stock items yet — add inventory first.',
                    style: AppTypography.lightCardSubtitle,
                  );
                }
                return DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Stock item',
                    labelStyle: AppTypography.fieldLabel,
                  ),
                  items: <DropdownMenuItem<String>>[
                    for (final StockItemRow s in items)
                      DropdownMenuItem<String>(
                        value: s.id,
                        child: Text(
                          '${s.name} (${s.quantity} on hand)',
                        ),
                      ),
                  ],
                  onChanged: (String? id) {
                    final StockItemRow? row = items
                        .where((StockItemRow s) => s.id == id)
                        .firstOrNull;
                    setState(() {
                      _chosen = row == null
                          ? null
                          : _PendingPart(
                              stockItemId: row.id,
                              label: row.name,
                              quantity: 1,
                            );
                    });
                  },
                );
              },
            ),
            if (_chosen != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(_chosen!.label, style: AppTypography.fieldLabel),
              ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _qty,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Quantity',
                labelStyle: AppTypography.fieldLabel,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _chosen == null
              ? null
              : () {
                  final int qty = int.tryParse(_qty.text.trim()) ?? 0;
                  if (qty <= 0) {
                    return;
                  }
                  final _PendingPart base = _chosen!;
                  Navigator.pop(
                    context,
                    _PendingPart(
                      stockItemId: base.stockItemId,
                      label: base.label,
                      quantity: qty,
                    ),
                  );
                },
          child: const Text('Link'),
        ),
      ],
    );
  }
}
