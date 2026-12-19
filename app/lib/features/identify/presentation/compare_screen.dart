/// m24 — Compare candidates: actual differences, unknowns marked honestly.
///
/// Reference: Screen_Specifications m24 — a row per property, one column per
/// selected candidate, `Source` required per candidate. Mobile cards retain
/// the same catalogue properties and keep each value with its designation.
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xxl),
      children: <Widget>[
        for (final CatalogRecord record in records)
          Container(
            key: Key('compare-record-${record.id}'),
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(record.designation, style: AppTypography.projectTitle),
                const SizedBox(height: AppSpacing.sm),
                _CompareValue('Type', record.description),
                for (final entry in present)
                  _CompareValue(entry.$1, entry.$2(record.dimensions) == null
                      ? CompareScreen._unknown
                      : _value(entry.$1, entry.$2(record.dimensions)!)),
                _CompareValue('Closure / variant', record.variantSuffix ??
                    (record.baseDesignation != null ? 'Open (base record)' : '—')),
                _CompareValue('Source', record.sourceId),
                _CompareValue('Verification', record.verificationStatus.storageValue),
              ],
            ),
          ),
      ],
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

class _CompareValue extends StatelessWidget {
  const _CompareValue(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Text(label, style: AppTypography.projectMeta),
      Text(value, style: AppTypography.projectMeta.copyWith(
          color: value == CompareScreen._unknown ? AppColors.ink400 : AppColors.navy800,
          fontWeight: FontWeight.w700)),
    ]),
  );
}
