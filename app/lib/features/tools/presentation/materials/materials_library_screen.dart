/// The shipped material library: seven source-reviewed records, grouped by
/// family, searchable, with a compare entry point.
///
/// PRD: "specific grade, condition … source and usage caveats; compare
/// grades." Every figure on the detail screens comes from the record's own
/// basis-aware display — this screen never renders a number of its own, so
/// there is nowhere for an AI-guessed value to appear.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/materials/material_library.dart';

class MaterialsLibraryScreen extends StatefulWidget {
  const MaterialsLibraryScreen({super.key});

  @override
  State<MaterialsLibraryScreen> createState() =>
      _MaterialsLibraryScreenState();
}

class _MaterialsLibraryScreenState extends State<MaterialsLibraryScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(MaterialRecord record) {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return record.designation.toLowerCase().contains(q) ||
        record.commonName.toLowerCase().contains(q) ||
        record.family.toLowerCase().contains(q) ||
        record.condition.toLowerCase().contains(q) ||
        record.id.toLowerCase().contains(q);
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.tools);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String q = _query.trim();
    final List<String> families = materialFamilies();
    int visible = 0;
    for (final MaterialRecord record in kMaterialLibrary) {
      if (_matches(record)) visible++;
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('materials-library-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Tools',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title:
            const Text('Materials', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('materials-compare'),
            onPressed: () => context.push(AppRoutes.toolMaterialCompare),
            icon: const Icon(Icons.compare_arrows_rounded),
            color: AppColors.navy900,
            tooltip: 'Compare grades',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: <Widget>[
                Text('Materials Library', style: AppTypography.pageTitle),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const Key('materials-search'),
                  controller: _search,
                  onChanged: (String value) => setState(() => _query = value),
                  style: AppTypography.searchValue,
                  decoration: InputDecoration(
                    hintText: 'Search grades — A36, 6061, HDPE…',
                    hintStyle: AppTypography.searchHint,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.ink400,
                    ),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            key: const Key('materials-search-clear'),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                            color: AppColors.ink500,
                            tooltip: 'Clear search',
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.smm,
                    ),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(AppSizes.searchRadius),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(AppSizes.searchRadius),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(AppSizes.searchRadius),
                      borderSide: const BorderSide(color: AppColors.blue600),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${kMaterialLibrary.length} source-reviewed records · '
                  'every figure carries its basis and source',
                  style: AppTypography.projectMeta,
                ),
                const SizedBox(height: AppSpacing.md),
                if (visible == 0)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          Icons.search_off_rounded,
                          size: 36,
                          color: AppColors.ink400,
                        ),
                        const SizedBox(height: 10),
                        Text('No grade matches “$q”',
                            style: AppTypography.emptyTitle),
                        const SizedBox(height: 6),
                        Text(
                          'Try a designation (A36, 304, 6061) or a family '
                          '(steel, aluminium, polymer).',
                          style: AppTypography.emptyBody,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  for (final String family in families) ...<Widget>[
                    if (kMaterialLibrary.any((MaterialRecord r) =>
                        r.family == family && _matches(r))) ...<Widget>[
                      Text(family, style: AppTypography.toolsSectionTitle),
                      const SizedBox(height: AppSpacing.sm),
                      for (final MaterialRecord record in kMaterialLibrary)
                        if (record.family == family && _matches(record))
                          _MaterialTile(
                            record: record,
                            onTap: () => context.push(
                              AppRoutes.materialDetail(record.id),
                            ),
                          ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({required this.record, required this.onTap});

  final MaterialRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.cardGap),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          key: Key('material-tile-${record.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(record.designation,
                            style: AppTypography.toolTileTitle),
                        const SizedBox(height: 3),
                        Text(
                          '${record.commonName} · ${record.condition}',
                          style: AppTypography.toolTileDescriptor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.ink400,
                    size: 26,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
