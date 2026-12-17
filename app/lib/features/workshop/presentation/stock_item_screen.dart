/// m56 — one inventory item: metadata (category, threshold, supplier,
/// bin), its append-only movement ledger with operation ids and reversals,
/// and the edit / move / reverse actions. Nothing here deletes history.
library;

import 'package:flutter/material.dart';
import '../../../core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../core/utils/id.dart';
import '../../cutting/application/stock_service.dart';

class StockItemScreen extends ConsumerWidget {
  const StockItemScreen({required this.stockItemId, super.key});

  final String stockItemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final StockService service = ref.watch(stockServiceProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Stock item'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => context.pushNamed('stockEdit',
                pathParameters: <String, String>{'id': stockItemId}),
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Edit'),
          ),
        ],
      ),
      body: StreamBuilder<List<StockItemRow>>(
        stream: service.watchStock(),
        builder:
            (BuildContext context, AsyncSnapshot<List<StockItemRow>> snap) {
          final StockItemRow? item = (snap.data ?? <StockItemRow>[])
              .where((StockItemRow r) => r.id == stockItemId)
              .firstOrNull;
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (item == null) {
            return Center(
              child: Text('This item no longer exists.',
                  style: AppTypography.emptyBody),
            );
          }
          final bool low =
              item.minStock != null && item.minStock! <= item.quantity;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: <Widget>[
              _card(<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(item.name, style: AppTypography.cardTitle),
                    ),
                    if (low)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.optionChipPadH,
                            vertical: AppSpacing.optionChipPadV),
                        decoration: BoxDecoration(
                          color: AppColors.statusWarningBg,
                          borderRadius: BorderRadius.circular(
                              AppSpacing.optionChipRadius),
                        ),
                        child: Text('LOW STOCK',
                            style: AppTypography.statusChip.copyWith(
                                color: AppColors.statusWarningFg)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${item.quantity} ${item.unit} available · '
                  '${item.reserved} reserved',
                  style: AppTypography.detailValue,
                ),
                const SizedBox(height: AppSpacing.md),
                _kv('Category', item.category),
                _kv('Threshold',
                    item.minStock == null
                        ? 'Not set'
                        : '${item.minStock} ${item.unit}'),
                _kv('Supplier', item.supplier ?? 'Not set'),
                _kv('Bin', item.binLocation ?? 'Not set'),
                _kv('Kind', item.isOffcut ? 'Offcut (from an accepted plan)' : item.kind),
              ]),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: () => context.pushNamed('stockMove',
                        pathParameters: <String, String>{'id': item.id}),
                    icon: const Icon(Icons.swap_vert, size: 18),
                    label: const Text('Move stock'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _reverseLast(context, ref, service, item),
                    icon: const Icon(Icons.undo, size: 18),
                    label: const Text('Reverse last'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _card(<Widget>[
                Text('Movement ledger', style: AppTypography.sectionTitle),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Append-only, one operation id per entry. Reversals add a '
                  'new entry — history is never rewritten.',
                  style: AppTypography.cardSubtitle,
                ),
                const SizedBox(height: AppSpacing.sm),
                StreamBuilder<List<StockMovementRow>>(
                  stream: service.watchMovements(stockItemId: item.id),
                  builder: (BuildContext context,
                      AsyncSnapshot<List<StockMovementRow>> m) {
                    if (!m.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(AppSpacing.sm),
                        child: CircularProgressIndicator(),
                      );
                    }
                    if (m.data!.isEmpty) {
                      return Text('No movements yet.',
                          style: AppTypography.cardSubtitle);
                    }
                    return Column(
                      children: <Widget>[
                        for (final StockMovementRow mv in m.data!)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xs),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        '${_kindLabel(mv.kind)} '
                                        '${mv.deltaQty > 0 ? '+' : ''}'
                                        '${mv.deltaQty} ${item.unit}',
                                        style: AppTypography.fieldValue,
                                      ),
                                    ),
                                    Text(_date(mv.createdAt),
                                        style: AppTypography.cardSubtitle),
                                  ],
                                ),
                                if (mv.note.isNotEmpty)
                                  Text(mv.note,
                                      style: AppTypography.cardSubtitle),
                                Text('op ${mv.id}',
                                    style: AppTypography.cardSubtitle
                                        .copyWith(fontSize: 10)),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ]),
            ],
          );
        },
      ),
    );
  }

  Future<void> _reverseLast(BuildContext context, WidgetRef ref,
      StockService service, StockItemRow item) async {
    final List<StockMovementRow> moves =
        await service.watchMovements(stockItemId: item.id).first;
    final StockMovementRow? last = moves
        .where((StockMovementRow m) => m.kind != 'reverse')
        .firstOrNull;
    if (last == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nothing left to reverse on this item.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final StockOpResult result = await service.reverse(
      opId: last.id,
      newOpId: newUuidV4(),
      note: 'Reversed from item detail',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.ok
            ? 'Reversed op ${last.id} — a new entry was added.'
            : result.message ?? 'That movement cannot be reversed.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _kindLabel(String kind) {
    switch (kind) {
      case 'receive':
        return 'Received';
      case 'reserve':
        return 'Reserved';
      case 'consume':
        return 'Consumed';
      case 'release':
        return 'Released';
      case 'adjust':
        return 'Adjusted to';
      case 'transfer':
        return 'Transferred';
      case 'return':
        return 'Returned';
      case 'reverse':
        return 'Reversed';
      default:
        return kind;
    }
  }

  String _date(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Widget _card(List<Widget> children) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );

  Widget _kv(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 84,
              child: Text(label,
                  style: AppTypography.detailLabel
                      .copyWith(color: AppColors.ink500)),
            ),
            Expanded(child: Text(value, style: AppTypography.detailValue)),
          ],
        ),
      );
}
