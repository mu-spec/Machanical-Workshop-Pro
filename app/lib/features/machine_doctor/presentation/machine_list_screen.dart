/// m62 — Machines: the equipment fleet with search, service-due badges
/// computed from real maintenance schedules, add + QR-scan entry points.
///
/// No fake readings: a badge only appears when a schedule row exists and
/// its due date says so.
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

class MachineListScreen extends ConsumerStatefulWidget {
  const MachineListScreen({super.key});

  @override
  ConsumerState<MachineListScreen> createState() => _MachineListScreenState();
}

class _MachineListScreenState extends ConsumerState<MachineListScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _includeArchived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _back(BuildContext context) {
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
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('machine-list-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Machines', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('machine-scan-open'),
            onPressed: () => context.pushNamed('machineScan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            color: AppColors.blue600,
            tooltip: 'Scan QR label',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('machine-add'),
        onPressed: () => context.pushNamed('machineNew'),
        backgroundColor: AppColors.blue600,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add machine'),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: TextField(
                    key: const Key('machine-search'),
                    controller: _search,
                    onChanged: (String value) =>
                        setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search equipment — name, asset id, model',
                      hintStyle: AppTypography.searchHint,
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.ink400,
                      ),
                      filled: true,
                      fillColor: AppColors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Row(
                    children: <Widget>[
                      FilterChip(
                        key: const Key('machine-include-archived'),
                        label: const Text('Include archived'),
                        selected: _includeArchived,
                        onSelected: (bool value) =>
                            setState(() => _includeArchived = value),
                        selectedColor: AppColors.folderChipBottom,
                        checkmarkColor: AppColors.blue600,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<MachineRow>>(
                    stream: repo.watchMachines(
                      search: _query,
                      includeArchived: _includeArchived,
                    ),
                    builder: (
                      BuildContext context,
                      AsyncSnapshot<List<MachineRow>> snapshot,
                    ) {
                      if (snapshot.hasError) {
                        return const Center(
                          child: Text('Equipment list unavailable.'),
                        );
                      }
                      final List<MachineRow> rows =
                          snapshot.data ?? <MachineRow>[];
                      if (snapshot.connectionState != ConnectionState.done &&
                          snapshot.data == null) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                      if (rows.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  _query.isEmpty && !_includeArchived
                                      ? 'No machines yet'
                                      : 'No machines match',
                                  style: AppTypography.emptyTitle,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Add an equipment record to keep service '
                                  'history, inspections and reminders against '
                                  'it.',
                                  style: AppTypography.emptyBody,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return StreamBuilder<List<MaintenanceScheduleRow>>(
                        stream: repo.watchSchedules(),
                        builder: (
                          BuildContext context,
                          AsyncSnapshot<List<MaintenanceScheduleRow>> snap,
                        ) {
                          final Map<String, MaintenanceScheduleRow> nextDue =
                              <String, MaintenanceScheduleRow>{};
                          final DateTime today = DateTime.now();
                          final DateTime todayOnly = DateTime(
                            today.year,
                            today.month,
                            today.day,
                          );
                          for (final MaintenanceScheduleRow s
                              in (snap.data ?? <MaintenanceScheduleRow>[])) {
                            if (s.status != 'pending') {
                              continue;
                            }
                            final MaintenanceScheduleRow? current =
                                nextDue[s.machineId];
                            if (current == null ||
                                s.dueDate.isBefore(current.dueDate)) {
                              nextDue[s.machineId] = s;
                            }
                          }
                          return ListView.separated(
                            key: const Key('machine-list'),
                            padding: const EdgeInsets.fromLTRB(
                              24,
                              8,
                              24,
                              96,
                            ),
                            itemCount: rows.length,
                            separatorBuilder: (_, __) => const SizedBox(
                              height: AppSpacing.cardGap,
                            ),
                            itemBuilder: (BuildContext context, int index) {
                              final MachineRow m = rows[index];
                              final MaintenanceScheduleRow? due =
                                  nextDue[m.id];
                              final bool dueNow = due != null &&
                                  !due.dueDate.isAfter(todayOnly);
                              return Material(
                                color: AppColors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                child: InkWell(
                                  key: Key('machine-row-${m.assetId}'),
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => context.pushNamed(
                                    'machineDetail',
                                    pathParameters: <String, String>{
                                      'id': m.id,
                                    },
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.lg,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                m.name,
                                                style:
                                                    AppTypography.lightCardTitle,
                                              ),
                                              const SizedBox(
                                                height: AppSpacing.xxs,
                                              ),
                                              Text(
                                                [
                                                  m.assetId,
                                                  if (m.model.isNotEmpty)
                                                    m.model,
                                                  m.family,
                                                ].join(' · '),
                                                style: AppTypography
                                                    .cardSubtitle
                                                    .copyWith(
                                                  color: AppColors.ink500,
                                                ),
                                              ),
                                              if (due != null) ...<Widget>[
                                                const SizedBox(
                                                  height: AppSpacing.xs,
                                                ),
                                                Row(
                                                  children: <Widget>[
                                                    Icon(
                                                      dueNow
                                                          ? Icons
                                                              .warning_amber_rounded
                                                          : Icons
                                                              .event_rounded,
                                                      size: 14,
                                                      color: dueNow
                                                          ? const Color(
                                                              0xFFB45309,
                                                            )
                                                          : AppColors.ink500,
                                                    ),
                                                    const SizedBox(
                                                      width: AppSpacing.xs,
                                                    ),
                                                    Expanded(
                                                      child: Text(
                                                      dueNow
                                                          ? 'Service due: '
                                                              '${due.name}'
                                                          : 'Next service: '
                                                              '${due.name} '
                                                              '(${_date(due.dueDate)})',
                                                      style: AppTypography
                                                          .cardSubtitle
                                                          .copyWith(
                                                        color: dueNow
                                                            ? const Color(
                                                                0xFFB45309,
                                                              )
                                                            : AppColors.ink500,
                                                        fontWeight:
                                                            dueNow
                                                                ? FontWeight
                                                                    .w700
                                                                : FontWeight
                                                                    .w400,
                                                      ),
                                                    ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (m.archivedAt != null)
                                          const Padding(
                                            padding: EdgeInsets.only(
                                              right: AppSpacing.sm,
                                            ),
                                            child: Text(
                                              'Archived',
                                              style:
                                                  AppTypography.statusChip,
                                            ),
                                          ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.ink400,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
