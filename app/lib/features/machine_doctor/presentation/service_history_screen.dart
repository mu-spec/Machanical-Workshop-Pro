/// Service history for one machine (m63's "Service history — actual
/// records"): every saved entry, its full detail, and the service report
/// export whose preview shows the exact lines the PDF is built from.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../features/workshop/export/document_exporter.dart';
import '../data/machine_doctor_repository.dart';
import '../export/service_report.dart';

class ServiceHistoryScreen extends ConsumerWidget {
  const ServiceHistoryScreen({super.key, required this.machineId});

  final String machineId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.pushNamed('machineDoctor');
    }
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _openDetail(
    BuildContext context,
    WidgetRef ref,
    ServiceRecordRow record,
    MachineRow machine,
  ) async {
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    final List<ServicePartRow> parts = await repo
        .watchServiceParts(record.id)
        .first
        .catchError((_) => <ServicePartRow>[]);
    if (!context.mounted) {
      return;
    }
    final Map<String, String> names = <String, String>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      builder: (BuildContext ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (BuildContext ctx, ScrollController scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text(
              '${record.serviceType} — ${_date(record.serviceDate)}',
              style: AppTypography.lightCardTitle,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (record.workPerformed.isNotEmpty) ...<Widget>[
              Text('Work performed', style: AppTypography.fieldLabel),
              Text(record.workPerformed, style: AppTypography.lightCardSubtitle),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (record.reportedIssue.isNotEmpty) ...<Widget>[
              Text('Reported issue', style: AppTypography.fieldLabel),
              Text(record.reportedIssue, style: AppTypography.lightCardSubtitle),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (record.findings.isNotEmpty) ...<Widget>[
              Text('Findings', style: AppTypography.fieldLabel),
              Text(record.findings, style: AppTypography.lightCardSubtitle),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (record.unresolved.isNotEmpty) ...<Widget>[
              Text(
                'Unresolved carried forward',
                style: AppTypography.fieldLabel.copyWith(
                  color: const Color(0xFFB3261E),
                ),
              ),
              Text(record.unresolved, style: AppTypography.lightCardSubtitle),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (record.technician.isNotEmpty) ...<Widget>[
              Text('Technician', style: AppTypography.fieldLabel),
              Text(record.technician, style: AppTypography.lightCardSubtitle),
            ],
            if (parts.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text('Parts linked', style: AppTypography.fieldLabel),
              for (final ServicePartRow p in parts)
                Text(
                  '• ${names[p.stockItemId] ?? 'stock item'} × ${p.quantity}'
                  '${p.note.isNotEmpty ? ' (${p.note})' : ''}',
                  style: AppTypography.lightCardSubtitle,
                ),
            ],
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              key: const Key('service-export-pdf'),
              onPressed: () async {
                final List<String> lines = serviceReportLines(
                  machine: machine,
                  record: record,
                  parts: parts,
                  partNames: names,
                );
                // Preview first: the dialog shows exactly the lines the
                // PDF will be laid out from (m54 rule).
                if (!ctx.mounted) {
                  return;
                }
                final bool? export = await showDialog<bool>(
                  context: ctx,
                  builder: (BuildContext dctx) => AlertDialog(
                    title: const Text('Service report'),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (final String l in lines)
                            Text(
                              l.isEmpty ? ' ' : l,
                              style: l == 'SERVICE REPORT'
                                  ? AppTypography.lightCardTitle
                                  : AppTypography.lightCardSubtitle,
                            ),
                        ],
                      ),
                    ),
                    actions: <Widget>[
                      TextButton(
                        onPressed: () => Navigator.pop(dctx, false),
                        child: const Text('Close'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dctx, true),
                        child: const Text('Export PDF'),
                      ),
                    ],
                  ),
                );
                if (export != true) {
                  return;
                }
                final DocumentExportOutcome outcome =
                    await const DocumentExporter().saveBytes(
                  bytes: serviceReportPdfBytes(buildServiceReportDocument(
                    machine: machine,
                    record: record,
                    parts: parts,
                    partNames: names,
                  )),
                  suggestedName:
                      DocumentExporter.safeFileName('service-report', 'pdf'),
                  dialogTitle: 'Save service report',
                );
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(switch (outcome) {
                        DocumentExportOutcome.saved => 'Report saved.',
                        DocumentExportOutcome.cancelled =>
                          'Save cancelled — nothing was written.',
                        DocumentExportOutcome.failed =>
                          'The report could not be saved.',
                      }),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Export service report (PDF)'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MachineDoctorRepository repo =
        ref.watch(machineDoctorRepositoryProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('service-history-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text(
          'Service history',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: StreamBuilder<MachineRow?>(
              stream: repo.watchMachine(machineId),
              builder: (
                BuildContext context,
                AsyncSnapshot<MachineRow?> mSnap,
              ) {
                final MachineRow? machine = mSnap.data;
                if (machine == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                return StreamBuilder<List<ServiceRecordRow>>(
                  stream: repo.watchServiceRecords(machineId: machineId),
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<List<ServiceRecordRow>> snap,
                  ) {
                    final List<ServiceRecordRow> rows =
                        snap.data ?? <ServiceRecordRow>[];
                    if (rows.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            'No service entries yet — use "Add service '
                            'entry" on the machine record.',
                            style: AppTypography.emptyBody,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      key: const Key('service-history-list'),
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(
                        height: AppSpacing.cardGap,
                      ),
                      itemBuilder: (BuildContext context, int index) {
                        final ServiceRecordRow r = rows[index];
                        return Material(
                          color: AppColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          child: InkWell(
                            key: Key('service-row-${r.id}'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                _openDetail(context, ref, r, machine),
                            child: Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          '${_date(r.serviceDate)} · '
                                          '${r.serviceType}',
                                          style: AppTypography.lightCardTitle,
                                        ),
                                      ),
                                      if (r.unresolved.isNotEmpty)
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          size: 18,
                                          color: Color(0xFFB3261E),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    r.workPerformed.isEmpty
                                        ? r.reportedIssue
                                        : r.workPerformed,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.cardSubtitle
                                        .copyWith(color: AppColors.ink500),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
