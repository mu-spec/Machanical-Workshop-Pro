/// The Phase 03 calculator library: grouped by category, searchable, and
/// deliberately **not** a wall of tiles.
///
/// PRD: "No calculator wall on Home. Users can locate a specific tool within
/// two taps or search." This screen is the second tap from the Tools
/// dashboard — categories group the fourteen calculators the way the registry
/// declares them ([kCalculatorCategories] is the single source of truth), and
/// the search field filters titles, descriptions and categories live.
///
/// Every row pushes the one shared calculator template
/// (`CalculatorDetailScreen`) with the registry id — there is no per-
/// calculator screen to drift.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/calculators/calculator_spec.dart';
import '../../domain/calculators/registry.dart';

class CalculatorLibraryScreen extends StatefulWidget {
  const CalculatorLibraryScreen({super.key});

  @override
  State<CalculatorLibraryScreen> createState() =>
      _CalculatorLibraryScreenState();
}

class _CalculatorLibraryScreenState extends State<CalculatorLibraryScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<CalculatorSpec> _filtered(String category) {
    final String q = _query.trim().toLowerCase();
    return kCalculatorRegistry.where((CalculatorSpec spec) {
      if (spec.category != category) return false;
      if (q.isEmpty) return true;
      if (spec.title.toLowerCase().contains(q)) return true;
      if (spec.description.toLowerCase().contains(q)) return true;
      if (spec.category.toLowerCase().contains(q)) return true;
      // Keywords from the spec's own id keep "gear" or "weld" finding their
      // calculator even when the title spells it differently.
      return spec.id.toLowerCase().contains(q);
    }).toList(growable: false);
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
    int visibleCount = 0;
    for (final CalculatorSpec spec in kCalculatorRegistry) {
      if (_matches(spec)) visibleCount++;
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('calculator-library-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Tools',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Calculators', style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('calculator-library-formulas'),
            onPressed: () => context.push(AppRoutes.toolFormulas),
            icon: const Icon(Icons.functions_rounded),
            color: AppColors.navy900,
            tooltip: 'Custom formulas',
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
                // ── Search ────────────────────────────────────────────────
                TextField(
                  key: const Key('calculator-search'),
                  controller: _search,
                  onChanged: (String value) =>
                      setState(() => _query = value),
                  style: AppTypography.searchValue,
                  decoration: InputDecoration(
                    hintText: 'Search calculators — gear, belt, tolerance…',
                    hintStyle: AppTypography.searchHint,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.ink400,
                    ),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            key: const Key('calculator-search-clear'),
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
                const SizedBox(height: AppSpacing.lg),
                if (visibleCount == 0)
                  _EmptySearchResult(query: q)
                else
                  for (final String category in kCalculatorCategories) ...<Widget>[
                    if (_filtered(category).isNotEmpty) ...<Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              category,
                              style: AppTypography.toolsSectionTitle,
                            ),
                          ),
                          Text(
                            '${_filtered(category).length}',
                            style: AppTypography.projectMeta
                                .copyWith(color: AppColors.ink400),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final CalculatorSpec spec in _filtered(category))
                        _CalculatorTile(
                          spec: spec,
                          onTap: () =>
                              context.push(AppRoutes.calculatorDetail(spec.id)),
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

  bool _matches(CalculatorSpec spec) {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return spec.title.toLowerCase().contains(q) ||
        spec.description.toLowerCase().contains(q) ||
        spec.category.toLowerCase().contains(q) ||
        spec.id.toLowerCase().contains(q);
  }
}

class _CalculatorTile extends StatelessWidget {
  const _CalculatorTile({required this.spec, required this.onTap});

  final CalculatorSpec spec;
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
          key: Key('calculator-tile-${spec.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: ConstrainedBox(
            // 48dp floor: the whole row is the target.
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
                        Text(spec.title,
                            style: AppTypography.toolTileTitle),
                        const SizedBox(height: 3),
                        Text(
                          spec.description,
                          style: AppTypography.toolTileDescriptor,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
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

class _EmptySearchResult extends StatelessWidget {
  const _EmptySearchResult({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Text('No calculator matches “$query”',
              style: AppTypography.emptyTitle),
          const SizedBox(height: 6),
          Text(
            'Try a part name (gear, belt, spring) or a quantity '
            '(torque, volume, tolerance).',
            style: AppTypography.emptyBody,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
