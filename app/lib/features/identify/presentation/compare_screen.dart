/// m24 — Compare candidates: actual differences, unknowns marked honestly.
///
/// Reference: Screen_Specifications m24 — a row per property, one column per
/// selected candidate, `Source` required per column. Horizontal scroll (or
/// stacked columns at large text) keeps the approved composition without
/// inventing a new layout.
///
/// Rules: cells show the *catalogue* values; a property a record does not
/// carry renders `Not compiled` — never a blank that reads as zero, never a
/// derived guess. Candidates are not claimed interchangeable anywhere on
/// this screen.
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
import '../../catalog/domain/catalog_record.dart';
import '../application/identify_controller.dart';
import 'identify_widgets.dart';

class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key});

  static const String _unknown = 'Not compiled';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final IdentifyState state = ref.watch(identifyControllerProvider);
    final List<String> ids = state.compareSelection.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: 'Compare',
          onBack: () => context.pop(),
        ),
        Expanded(
          child: ids.length < 2
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  child: NoMatchState(
                    explanation:
                        'Select at least two candidates on the matches '
                        'screen to compare them. Nothing is pre-selected '
                        'here.',
                    onEditSearch: () =>
                        context.push(AppRoutes.identifyResults),
                  ),
                )
              : FutureBuilder<List<CatalogRecord>>(
                  future: Future.wait(<Future<CatalogRecord?>>[
                    for (final String id in ids)
                      ref.read(catalogRepositoryProvider).recordById(id),
                  ]).then(
                    (List<CatalogRecord?> rows) => rows
                        .whereType<CatalogRecord>()
                        .toList(growable: false),
                  ),
                  builder: (BuildContext context,
                      AsyncSnapshot<List<CatalogRecord>> snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const IdentifyLoading();
                    }
                    final List<CatalogRecord> records =
                        snapshot.data ?? const <CatalogRecord>[];
                    if (records.length < 2) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpacing.gutter),
                        child: NoMatchState(
                          explanation:
                              'One of the selected records is not in the '
                              'current catalogue bundle, so a two-way '
                              'comparison cannot be shown honestly. Clear '
                              'the selection and pick again.',
                          onEditSearch: () =>
                              context.push(AppRoutes.identifyResults),
                        ),
                      );
                    }
                    return _CompareTable(records: records);
                  },
                ),
        ),
      ],
    );
  }
}

class _CompareTable extends StatelessWidget {
  const _CompareTable({required this.records});

  final List<CatalogRecord> records;

  @override
  Widget build(BuildContext context) {
    // Property rows: only those at least one record actually carries.
    final List<(String, Object? Function(CatalogDimensions))> props =
        <(String, Object? Function(CatalogDimensions))>[
      ('d · bore', (CatalogDimensions d) => d.boreM),
      ('D · outer', (CatalogDimensions d) => d.outerM),
      ('B · width', (CatalogDimensions d) => d.widthM),
      ('Cross-section', (CatalogDimensions d) => d.crossSectionM),
      ('Major diameter', (CatalogDimensions d) => d.majorDiaM),
      ('Pitch', (CatalogDimensions d) => d.pitchM),
      ('TPI', (CatalogDimensions d) => d.tpi),
      ('Thread angle', (CatalogDimensions d) => d.threadAngleDeg),
      ('Tapping drill', (CatalogDimensions d) => d.tappingDrillM),
      ('Top width', (CatalogDimensions d) => d.topWidthM),
      ('Section height', (CatalogDimensions d) => d.profileHeightM),
      ('Groove angle', (CatalogDimensions d) => d.grooveAngleDeg),
      ('Length', (CatalogDimensions d) => d.lengthM),
    ];

    final List<(String, Object? Function(CatalogDimensions))> present =
        <(String, Object? Function(CatalogDimensions))>[];
    for (final entry in props) {
      final Object? Function(CatalogDimensions) get = entry.$2;
      if (records.any((CatalogRecord r) => get(r.dimensions) != null)) {
        present.add(entry);
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        0,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      child: DataTable(
        headingRowHeight: 56,
        columnSpacing: AppSpacing.lg,
        horizontalMargin: 0,
        border: TableBorder.all(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        ),
        columns: <DataColumn>[
          const DataColumn(label: Text('Property')),
          for (final CatalogRecord record in records)
            DataColumn(
              label: SizedBox(
                width: 108,
                child: Text(
                  record.designation,
                  style: AppTypography.projectTitle.copyWith(fontSize: 14),
                ),
              ),
            ),
        ],
        rows: <DataRow>[
          DataRow(
            cells: <DataCell>[
              const DataCell(Text('Type')),
              for (final CatalogRecord record in records)
                DataCell(Text(
                  record.description,
                  style: AppTypography.projectMeta.copyWith(fontSize: 12),
                )),
            ],
          ),
          for (final entry in present)
            DataRow(
              cells: <DataCell>[
                DataCell(Text(entry.$1, style: AppTypography.projectMeta)),
                for (final CatalogRecord record in records)
                  DataCell(Text(
                    entry.$2(record.dimensions) == null
                        ? CompareScreen._unknown
                        : _value(entry.$1, entry.$2(record.dimensions)!),
                    style: AppTypography.projectMeta.copyWith(
                      fontWeight: FontWeight.w700,
                      color: entry.$2(record.dimensions) == null
                          ? AppColors.ink400
                          : AppColors.navy800,
                    ),
                  )),
              ],
            ),
          DataRow(
            cells: <DataCell>[
              const DataCell(Text('Closure / variant')),
              for (final CatalogRecord record in records)
                DataCell(Text(
                  record.variantSuffix ??
                      (record.baseDesignation != null
                          ? 'Open (base record)'
                          : '—'),
                  style: AppTypography.projectMeta,
                )),
            ],
          ),
          DataRow(
            cells: <DataCell>[
              const DataCell(Text('Source')),
              for (final CatalogRecord record in records)
                DataCell(Text(
                  record.sourceId,
                  style: AppTypography.projectMeta.copyWith(fontSize: 12),
                )),
            ],
          ),
          DataRow(
            cells: <DataCell>[
              const DataCell(Text('Verification')),
              for (final CatalogRecord record in records)
                DataCell(Text(
                  record.verificationStatus.storageValue,
                  style: AppTypography.projectMeta.copyWith(fontSize: 12),
                )),
            ],
          ),
        ],
      ),
    );
  }

  static String _value(String label, Object value) {
    final double asDouble = value as double;
    if (label == 'TPI' || label == 'Thread angle' || label == 'Groove angle') {
      String text = asDouble.toStringAsFixed(2);
      if (text.contains('.')) {
        text = text
            .replaceAll(RegExp(r'0+$'), '')
            .replaceAll(RegExp(r'\.$'), '');
      }
      return text;
    }
    final double mm = asDouble * 1000.0;
    String text = mm.toStringAsFixed(3);
    if (text.contains('.')) {
      text = text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    if (text == '-0') text = '0';
    return '$text mm';
  }
}
