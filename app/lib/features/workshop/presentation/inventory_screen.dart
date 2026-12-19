/// m55 — Inventory: the Phase 05 stock list extended with categories,
/// low-stock filter, supplier/bin metadata and an honest link to the
/// movement ledger. One stock system (Phase 05 `stock_items`) — this is a
/// richer view of it, never a second balance.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../cutting/application/stock_service.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final TextEditingController _search = TextEditingController();
  String _category = '';
  bool _lowOnly = false;
  String _sort = 'name';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final StockService service = ref.watch(stockServiceProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Inventory'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => context.pushNamed('stockNew'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add item'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 0),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search name, category, supplier, bin…',
                hintStyle: AppTypography.searchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: AppColors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.search),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 56 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 20.0).toDouble(),
            child: StreamBuilder<List<StockItemRow>>(
              stream: service.watchStock(),
              builder: (BuildContext context,
                  AsyncSnapshot<List<StockItemRow>> snap) {
                final List<String> categories = <String>{
                  for (final StockItemRow r in snap.data ?? <StockItemRow>[])
                    r.category,
                }.toList()
                  ..sort();
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutter,
                      vertical: AppSpacing.smm),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: FilterChip(
                        label: const Text('All'),
                        selected: _category.isEmpty,
                        onSelected: (_) =>
                            setState(() => _category = ''),
                      ),
                    ),
                    for (final String c in categories)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: FilterChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(left: AppSpacing.xs),
                      child: FilterChip(
                        label: const Text('Low stock'),
                        selected: _lowOnly,
                        onSelected: (bool v) => setState(() => _lowOnly = v),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: AppSpacing.xs),
                      child: FilterChip(
                        label: Text(_sort == 'name' ? 'Name ↑' : 'Quantity ↓'),
                        selected: true,
                        onSelected: (_) => setState(() => _sort =
                            _sort == 'name' ? 'qty' : 'name'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<List<StockItemRow>>(
              stream: service.watchStock(
                category: _category.isEmpty ? null : _category,
                lowStockOnly: _lowOnly,
                search: _search.text.trim(),
              ),
              builder: (BuildContext context,
                  AsyncSnapshot<List<StockItemRow>> snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text('Inventory could not be loaded.',
                        style: AppTypography.emptyBody),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                List<StockItemRow> rows = snap.data!;
                if (_sort == 'qty') {
                  rows = rows.toList()
                    ..sort((StockItemRow a, StockItemRow b) =>
                        b.quantity.compareTo(a.quantity));
                }
                if (rows.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppRadius.emptyState),
                      child: Text(
                        'No stock items match. Inventory is the Phase 05 '
                        'stock — add items here or accept a cut plan to '
                        'create offcuts.',
                        style: AppTypography.emptyBody,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.cardGap),
                  itemBuilder: (BuildContext context, int i) {
                    final StockItemRow r = rows[i];
                    final bool low =
                        r.minStock != null && r.minStock! <= r.quantity;
                    return Material(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        onTap: () => context.pushNamed('stockItem',
                            pathParameters: <String, String>{'id': r.id}),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(r.name,
                                        style: AppTypography.lightCardTitle),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      <String>[
                                        r.category,
                                        if (r.supplier != null)
                                          'from ${r.supplier}',
                                        if (r.binLocation != null)
                                          'bin ${r.binLocation}',
                                      ].join(' · '),
                                      style: AppTypography.lightCardSubtitle,
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Text(
                                    '${r.quantity} ${r.unit}',
                                    style: AppTypography.detailValue,
                                  ),
                                  if (low)
                                    Text('LOW',
                                        style: AppTypography.statusChip
                                            .copyWith(
                                                color: AppColors
                                                    .statusWarningFg)),
                                ],
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              const Icon(Icons.chevron_right,
                                  size: 20, color: AppColors.ink400),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
