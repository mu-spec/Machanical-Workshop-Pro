/// m63 — Machine record: the equipment profile workspace.
///
/// Sections are the approved set — Identification, Nameplate (confirm OCR),
/// Service history, Inspection, Maintenance reminders — plus the primary
/// "Add service entry" action. QR identification and nameplate capture are
/// confirmations, never inference; there is no automatic diagnosis here.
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

class MachineDetailScreen extends ConsumerWidget {
  const MachineDetailScreen({super.key, required this.machineId});

  final String machineId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.pushNamed('machineList');
    }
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
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('machine-detail-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Machine record', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('machine-detail-edit'),
            onPressed: () => context.pushNamed(
              'machineEdit',
              pathParameters: <String, String>{'id': machineId},
            ),
            icon: const Icon(Icons.edit_outlined),
            color: AppColors.blue600,
            tooltip: 'Edit record',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('machine-add-service'),
        onPressed: () => context.pushNamed(
          'serviceLog',
          queryParameters: <String, String>{'machine': machineId},
        ),
        backgroundColor: AppColors.blue600,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.build_outlined),
        label: const Text('Add service entry'),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: StreamBuilder<MachineRow?>(
              stream: repo.watchMachine(machineId),
              builder: (
                BuildContext context,
                AsyncSnapshot<MachineRow?> snapshot,
              ) {
                final MachineRow? m = snapshot.data;
                if (m == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
                  children: <Widget>[
                    Text(m.name, style: AppTypography.pageTitle),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      [m.assetId, m.family].join(' · '),
                      style: AppTypography.pageSubtitle
                          .copyWith(color: AppColors.ink500),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _SectionCard(
                      title: 'Identification',
                      icon: Icons.badge_outlined,
                      onTap: null,
                      children: <Widget>[
                        _detail('Manufacturer', m.manufacturer),
                        _detail('Model', m.model),
                        _detail('Serial number', m.serialNumber),
                        _detail('Location', m.location),
                        _detail('Notes', m.notes),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                    _SectionCard(
                      title: 'Nameplate',
                      icon: Icons.photo_camera_outlined,
                      subtitle: 'Confirm OCR',
                      onTap: () => context.pushNamed(
                        'nameplate',
                        queryParameters: <String, String>{
                          'machine': machineId,
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                    _SectionCard(
                      title: 'Service history',
                      icon: Icons.history_rounded,
                      subtitle: 'Actual records',
                      onTap: () => context.pushNamed(
                        'serviceHistory',
                        queryParameters: <String, String>{
                          'machine': machineId,
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                    _SectionCard(
                      title: 'Inspection',
                      icon: Icons.checklist_rounded,
                      subtitle: 'Reviewed checklist',
                      onTap: () => context.pushNamed(
                        'inspection',
                        queryParameters: <String, String>{
                          'machine': machineId,
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                    _SectionCard(
                      title: 'Maintenance reminders',
                      icon: Icons.notifications_none_rounded,
                      subtitle: 'Schedule',
                      onTap: () => context.pushNamed(
                        'reminders',
                        queryParameters: <String, String>{
                          'machine': machineId,
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                    _SectionCard(
                      title: 'QR label',
                      icon: Icons.qr_code_2_rounded,
                      subtitle: 'workshop-machine:${m.assetId}',
                      onTap: () => context.pushNamed(
                        'machineScan',
                        queryParameters: <String, String>{
                          'machine': machineId,
                        },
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

  static Widget _detail(String label, String value) {
    if (value.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 130,
            child: Text(label, style: AppTypography.detailLabel),
          ),
          Expanded(child: Text(value, style: AppTypography.detailValue)),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    this.children = const <Widget>[],
    this.subtitle,
    this.onTap,
  });

  final String title;
  final IconData icon;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget inner = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: <Widget>[
          Icon(icon, color: AppColors.blue600, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTypography.lightCardTitle),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: AppTypography.lightCardSubtitle
                        .copyWith(color: AppColors.ink500),
                  ),
                ],
                if (children.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  ...children,
                ],
              ],
            ),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right_rounded, color: AppColors.ink400),
        ],
      ),
    );
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: onTap == null
          ? inner
          : InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: inner,
            ),
    );
  }
}
