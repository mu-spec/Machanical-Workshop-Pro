/// Thread Reference (the hub's second row): the compiled fastener thread
/// standards browsable as a real catalogue list — designation, geometry,
/// source-backed tapping drill where one exists, honest gaps where not.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../domain/thread_matcher.dart';
import 'identify_widgets.dart';

class ThreadReferenceScreen extends ConsumerWidget {
  const ThreadReferenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: 'Thread Reference',
          onBack: () => context.pop(),
        ),
        Expanded(
          child: seed.when(
            loading: () => const IdentifyLoading(),
            error: (Object e, StackTrace _) => SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: CatalogueErrorState(
                message: '$e',
                onRetry: () => ref.invalidate(catalogueSeedProvider),
              ),
            ),
            data: (CatalogImportOutcome outcome) {
              if (!outcome.isSuccess) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  child: CatalogueErrorState(
                    message: outcome.error ?? 'unavailable',
                    onRetry: () => ref.invalidate(catalogueSeedProvider),
                  ),
                );
              }
              return FutureBuilder<List<CatalogRecord>>(
                future: ref
                    .read(catalogRepositoryProvider)
                    .familyRecords('fastener', limit: 200),
                builder: (BuildContext context,
                    AsyncSnapshot<List<CatalogRecord>> snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const IdentifyLoading();
                  }
                  final List<CatalogRecord> records =
                      snapshot.data ?? const <CatalogRecord>[];
                  if (records.isEmpty) {
                    return const SingleChildScrollView(
                      padding: EdgeInsets.all(AppSpacing.gutter),
                      child: NoMatchState(
                        explanation:
                            'The fastener catalogue is empty — nothing to '
                            'reference.',
                        onEditSearch: _noop,
                      ),
                    );
                  }
                  final Map<String, List<CatalogRecord>> grouped =
                      <String, List<CatalogRecord>>{};
                  for (final CatalogRecord r in records) {
                    grouped.putIfAbsent(r.subtype, () => <CatalogRecord>[])
                        .add(r);
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      0,
                      AppSpacing.gutter,
                      AppSpacing.xxl,
                    ),
                    children: <Widget>[
                      for (final MapEntry<String, List<CatalogRecord>> entry
                          in grouped.entries) ...<Widget>[
                        IdentifySectionTitle(
                            ThreadStandards.labelOf(entry.key)),
                        for (final CatalogRecord r in entry.value)
                          _ThreadTile(record: r),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

const void Function() _noop = _noOperation;
void _noOperation() {}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.record});

  final CatalogRecord record;

  @override
  Widget build(BuildContext context) {
    final CatalogDimensions d = record.dimensions;
    final String geometry = <String>[
      if (d.majorDiaM != null) '⌀${_mm(d.majorDiaM!)} mm',
      if (d.pitchM != null) 'pitch ${_mm(d.pitchM!)} mm',
      if (d.tpi != null) '${_trim(d.tpi!)} TPI',
      if (d.threadAngleDeg != null) '${_trim(d.threadAngleDeg!)}°',
    ].join(' · ');
    final String tap = d.tappingDrillM == null
        ? 'Tapping drill: not compiled'
        : 'Tap ${_mm(d.tappingDrillM!)} mm';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(record.designation, style: AppTypography.projectTitle),
          const SizedBox(height: 2),
          Text(geometry, style: AppTypography.projectMeta),
          const SizedBox(height: 2),
          Text(
            '$tap · ${record.description}',
            style: AppTypography.projectMeta.copyWith(
              color: d.tappingDrillM == null
                  ? AppColors.ink500
                  : AppColors.statusInfoFg,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  static String _mm(double metres) {
    final double mm = metres * 1000;
    String text = mm.toStringAsFixed(3);
    if (text.contains('.')) {
      text = text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return text;
  }

  static String _trim(double v) {
    String text = v.toStringAsFixed(2);
    if (text.contains('.')) {
      text =
          text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return text;
  }
}
