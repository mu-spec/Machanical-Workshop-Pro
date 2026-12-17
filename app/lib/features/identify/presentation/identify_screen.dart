/// m19 — Identify: the Phase 02 dashboard.
///
/// Reference: Screen_Specifications m19 (list, "Choose a relevant
/// destination"). One row per mechanically supported family, each with its
/// *real* record count from the imported bundle — no fabricated counts, no
/// unavailable family rendered as working. Recent lookups are session-scoped
/// and contextual (never persisted). The scan row routes to the manual
/// confirmation flow; its OCR state is honest about availability.
///
/// A ShellRoute destination: no own Scaffold, the shell owns the bottom bar.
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
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../application/identify_controller.dart' show IdentifyState;
import 'identify_widgets.dart';

/// One dashboard row: family, honest descriptor, real count, destination.
class _FamilyRow {
  const _FamilyRow({
    required this.family,
    required this.route,
    required this.icon,
    required this.descriptor,
    required this.scope,
  });

  final PartFamily family;
  final String route;
  final IconData icon;
  final String descriptor;

  /// Honest per-family scope note (what is compiled / what is not).
  final String scope;
}

const List<_FamilyRow> _rows = <_FamilyRow>[
  _FamilyRow(
    family: PartFamily.bearing,
    route: '/identify/bearings',
    icon: Icons.circle_outlined,
    descriptor: 'Dimensions or designation',
    scope: 'Deep-groove 60/62/63 + NU204/205 compiled; tapered, spherical, '
        'needle, angular-contact and thrust stay unavailable until '
        'source-verified records exist.',
  ),
  _FamilyRow(
    family: PartFamily.fastener,
    route: '/identify/fasteners',
    icon: Icons.bolt_rounded,
    descriptor: 'Metric · UNC · UNF',
    scope: 'Coarse, fine, UNC and UNF thread geometry with source-backed '
        'tapping drills where compiled. No torque or load guidance.',
  ),
  _FamilyRow(
    family: PartFamily.seal,
    route: '/identify/seals',
    icon: Icons.donut_small_rounded,
    descriptor: 'Dimensions and profile',
    scope: 'Metric O-rings and common TC oil seals by size. Material, '
        'temperature and fluid suitability are never inferred.',
  ),
  _FamilyRow(
    family: PartFamily.belt,
    route: '/identify/belts',
    icon: Icons.timeline_rounded,
    descriptor: 'Profile and top width',
    scope: 'V-belt profiles (SPZ/SPA/SPB/SPC/A/B/C) by geometry. Length '
        'series and length-convention conversion are not compiled.',
  ),
  _FamilyRow(
    family: PartFamily.fitting,
    route: '/identify/fittings',
    icon: Icons.water_drop_outlined,
    descriptor: 'BSP · NPT · JIC',
    scope: 'Thread geometry and sealing method as facts. Never a universal '
        'compatibility or pressure claim.',
  ),
];

class IdentifyScreen extends ConsumerWidget {
  const IdentifyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);
    final List<String> recents =
        ref.watch(identifyControllerProvider.select((IdentifyState s) => s.recentLookups));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.lg,
            AppSpacing.gutter,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Identify', style: AppTypography.pageTitle),
              SizedBox(height: AppSpacing.xs),
              Text(
                'Find the right mechanical component from verified catalogue '
                'records.',
                style: AppTypography.pageSubtitle,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                switch (seed) {
                  AsyncError<CatalogImportOutcome>(:final error) =>
                    CatalogueErrorState(
                      message: '$error',
                      onRetry: () => ref.invalidate(catalogueSeedProvider),
                    ),
                  AsyncData<CatalogImportOutcome>(value: final outcome)
                      when !outcome.isSuccess =>
                    CatalogueErrorState(
                      message: outcome.error ?? 'unknown import failure',
                      onRetry: () => ref.invalidate(catalogueSeedProvider),
                    ),
                  AsyncData<CatalogImportOutcome>() =>
                    _CatalogueStatus(outcome: seed.value!),
                  _ => const IdentifyLoading(
                          label: 'Loading the parts catalogue…',
                        ),
                },
                const SizedBox(height: AppSpacing.lg),
                Text('Component families', style: AppTypography.sectionTitle),
                const SizedBox(height: AppSpacing.smm),
                for (final _FamilyRow row in _rows) ...<Widget>[
                  _FamilyRowTile(
                    row: row,
                    count: seed.valueOrNull?.recordCounts[row.family],
                    onTap: () => context.push(row.route),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.xs),
                _ScanRow(
                  onTap: () => context.push(AppRoutes.identifyScan),
                ),
                if (recents.isNotEmpty) ...<Widget>[
                  const IdentifySectionTitle('Recent lookups'),
                  Wrap(
                    spacing: AppSpacing.smm,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final String lookup in recents)
                        ActionChip(
                          label: Text(
                            lookup,
                            style: AppTypography.projectMeta.copyWith(
                              color: AppColors.blue700,
                            ),
                          ),
                          onPressed: () =>
                              context.push(AppRoutes.identifyResults),
                          backgroundColor: AppColors.statusInfoBg,
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.optionChipRadius,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CatalogueStatus extends StatelessWidget {
  const _CatalogueStatus({required this.outcome});

  final CatalogImportOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final int total =
        outcome.recordCounts.values.fold<int>(0, (int a, int b) => a + b);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.statusInfoBg,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Catalogue ready — $total verified records, '
            '${outcome.bundle?.sources.length ?? 0} sources, '
            'bundle v${outcome.bundle?.version ?? 0}',
            style: AppTypography.projectTitle
                .copyWith(color: AppColors.statusInfoFg),
          ),
          const SizedBox(height: 2),
          Text(
            'Source-reviewed only: no technical reviewer sign-off yet '
            '(release blocker). Counts are what the sources support.',
            style: AppTypography.projectMeta.copyWith(
              color: AppColors.ink600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _FamilyRowTile extends StatelessWidget {
  const _FamilyRowTile({
    required this.row,
    required this.count,
    required this.onTap,
  });

  final _FamilyRow row;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surface100,
                  borderRadius:
                      BorderRadius.circular(AppSpacing.settingsIconTileRadius),
                ),
                child: Icon(row.icon, color: AppColors.blue700, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            row.family.label,
                            style: AppTypography.projectTitle,
                          ),
                        ),
                        Text(
                          count == null
                              ? '—'
                              : '$count record${count == 1 ? '' : 's'}',
                          style: AppTypography.projectMeta.copyWith(
                            color: AppColors.statusInfoFg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(row.descriptor, style: AppTypography.projectMeta),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      row.scope,
                      style: AppTypography.projectMeta.copyWith(
                        fontSize: 12,
                        color: AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.ink400,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanRow extends StatelessWidget {
  const _ScanRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.photo_camera_outlined,
            color: AppColors.blue700),
        title: Text('Scan part number', style: AppTypography.projectTitle),
        subtitle: Text(
          'Capture or import a marking, confirm the text, then search.',
          style: AppTypography.projectMeta,
        ),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.ink400),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        ),
      ),
    );
  }
}
