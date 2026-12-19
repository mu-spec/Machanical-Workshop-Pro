/// m51 — Stock & offcuts: sheets, bars and reusable offcuts with
/// available vs reserved tracking, explicit reserve/consume/release/
/// reverse actions (each with its own operation id — never a silent
/// deduction), and the movement log. Offcut rows exist only because a
/// plan was accepted against real consumed geometry.
library;

import 'package:flutter/material.dart';
import '../../../core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/id.dart';
import '../application/stock_service.dart';
import '../../../data/database/app_database.dart';

class CutStockScreen extends ConsumerStatefulWidget {
  const CutStockScreen({super.key});

  @override
  ConsumerState<CutStockScreen> createState() => _CutStockScreenState();
}

class _CutStockScreenState extends ConsumerState<CutStockScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final StockService service = ref.watch(stockServiceProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Stock & offcuts'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: _addStock,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add stock'),
          ),
        ],
      ),
      body: StreamBuilder<List<StockItemRow>>(
        stream: service.watchStock(),
        builder: (BuildContext context,
            AsyncSnapshot<List<StockItemRow>> snapshot) {
          final List<StockItemRow> all = snapshot.data ?? <StockItemRow>[];
          final List<StockItemRow> rows = <StockItemRow>[
            for (final StockItemRow r in all)
              if (_filter == 'all' ||
                  (_filter == 'offcut' && r.isOffcut) ||
                  (_filter == 'sheet' && r.kind == 'sheet' && !r.isOffcut) ||
                  (_filter == 'bar' && r.kind == 'bar' && !r.isOffcut))
                r,
          ];
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(value: 'all', label: Text('All')),
                    ButtonSegment<String>(value: 'sheet', label: Text('Sheets')),
                    ButtonSegment<String>(value: 'bar', label: Text('Bars')),
                    ButtonSegment<String>(
                        value: 'offcut', label: Text('Offcuts')),
                  ],
                  selected: <String>{_filter},
                  onSelectionChanged: (Set<String> v) =>
                      setState(() => _filter = v.first),
                ),
              ),
              Expanded(
                child: rows.isEmpty
                    ? Center(
                        child: Text(
                          'No stock rows yet. Offcuts appear here only after '
                          'a plan is accepted against consumed stock.',
                          style: AppTypography.emptyBody,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        itemCount: rows.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (BuildContext context, int i) =>
                            _stockCard(rows[i]),
                      ),
              ),
              const Divider(height: 1),
              SizedBox(
                height: 148,
                child: StreamBuilder<List<StockMovementRow>>(
                  stream: service.watchMovements(limit: 30),
                  builder: (BuildContext context,
                      AsyncSnapshot<List<StockMovementRow>> snap) {
                    final List<StockMovementRow> mv =
                        snap.data ?? <StockMovementRow>[];
                    return ListView(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      children: <Widget>[
                        Text('Movement log (operation ids)',
                            style: AppTypography.lightCardTitle),
                        if (mv.isEmpty)
                          Text('No stock movements yet.',
                              style: AppTypography.fieldLabel),
                        for (final StockMovementRow m in mv.take(12))
                          Text(
                            '${m.kind} ${m.deltaQty > 0 ? '+${m.deltaQty}' : m.deltaQty}'
                            ' · ${m.stockItemId} · ${m.id}',
                            style: AppTypography.fieldLabel,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stockCard(StockItemRow r) {
    final int available = r.quantity - r.reserved;
    return Card(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: r.isOffcut ? AppColors.statusSuccessBg : AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(r.isOffcut ? Icons.content_cut : Icons.square_foot,
                    size: 16,
                    color: r.isOffcut
                        ? AppColors.statusSuccessFg
                        : AppColors.blue600),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(r.name, style: AppTypography.lightCardTitle),
                ),
                Text(
                  r.kind == 'bar'
                      ? 'Bar · ${r.lengthM} m'
                      : 'Sheet · ${r.widthM}×${r.heightM} m',
                  style: AppTypography.fieldLabel,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                Text('Qty ${r.quantity}',
                    style: AppTypography.fieldValue),
                Text('Available $available',
                    style: AppTypography.fieldValue.copyWith(
                        color: available > 0
                            ? AppColors.statusSuccessFg
                            : AppColors.danger)),
                Text('Reserved ${r.reserved}',
                    style: AppTypography.fieldValue.copyWith(
                        color: r.reserved > 0
                            ? AppColors.statusWarningFg
                            : AppColors.ink500)),
                if (r.unitCost != null)
                  Text('Cost ${r.unitCost} ${r.currency}',
                      style: AppTypography.fieldLabel),
                if (r.isOffcut && r.sourceCutJobId != null)
                  Text('Source job ${r.sourceCutJobId}',
                      style: AppTypography.fieldLabel),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: <Widget>[
                OutlinedButton(
                  onPressed: available > 0
                      ? () => _act('reserve', r, 1)
                      : null,
                  child: const Text('Reserve 1'),
                ),
                OutlinedButton(
                  onPressed: r.reserved > 0
                      ? () => _act('release', r, 1)
                      : null,
                  child: const Text('Release 1'),
                ),
                OutlinedButton(
                  onPressed: r.quantity > 0
                      ? () => _act('consume', r, 1)
                      : null,
                  child: const Text('Consume 1'),
                ),
                OutlinedButton(
                  onPressed: () => _reverseLast(r),
                  child: const Text('Reverse last op'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _act(String kind, StockItemRow r, int qty) async {
    final StockService svc = ref.read(stockServiceProvider);
    final String opId = '${newUuidV4()}';
    final StockOpResult result;
    if (kind == 'reserve') {
      result = await svc.reserve(opId: opId, stockItemId: r.id, qty: qty);
    } else if (kind == 'release') {
      result = await svc.release(opId: opId, stockItemId: r.id, qty: qty);
    } else {
      result = await svc.consume(opId: opId, stockItemId: r.id, qty: qty);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.ok
          ? '$kind applied — op ${opId.substring(0, 8)}…'
          : '$kind refused: ${result.message ?? result.status.name}'),
    ));
  }

  Future<void> _reverseLast(StockItemRow r) async {
    final StockService svc = ref.read(stockServiceProvider);
    StockMovementRow? last;
    await for (final List<StockMovementRow> rows
        in svc.watchMovements(limit: 50).take(1)) {
      for (final StockMovementRow m in rows) {
        if (m.stockItemId == r.id && m.kind != 'reverse') {
          last = m;
          break;
        }
      }
    }
    if (last == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No reversible movement for this stock item.')));
      }
      return;
    }
    final StockOpResult result = await svc.reverse(
      opId: last.id,
      newOpId: newUuidV4(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.ok
          ? 'Reversed ${last.id.substring(0, 8)}…'
          : 'Reverse refused: ${result.message ?? result.status.name}'),
    ));
  }

  Future<void> _addStock() async {
    final TextEditingController name = TextEditingController(text: 'New sheet');
    final TextEditingController w = TextEditingController(text: '2440');
    final TextEditingController h = TextEditingController(text: '1220');
    final TextEditingController len = TextEditingController(text: '6000');
    final TextEditingController qty = TextEditingController(text: '1');
    String kind = 'sheet';
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setD) => AlertDialog(
          title: const Text('Add stock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SegmentedButton<String>(
                segments: const <ButtonSegment<String>>[
                  ButtonSegment<String>(value: 'sheet', label: Text('Sheet')),
                  ButtonSegment<String>(value: 'bar', label: Text('Bar')),
                ],
                selected: <String>{kind},
                onSelectionChanged: (Set<String> v) =>
                    setD(() => kind = v.first),
              ),
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name')),
              if (kind == 'sheet') ...<Widget>[
                TextField(
                    controller: w,
                    decoration:
                        const InputDecoration(labelText: 'Width (mm)')),
                TextField(
                    controller: h,
                    decoration:
                        const InputDecoration(labelText: 'Height (mm)')),
              ] else
                TextField(
                    controller: len,
                    decoration:
                        const InputDecoration(labelText: 'Length (mm)')),
              TextField(
                  controller: qty,
                  decoration: const InputDecoration(labelText: 'Quantity')),
            ],
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final double toM = 0.001;
                final StockOpResult r = await ref
                    .read(stockServiceProvider)
                    .upsertStock(
                      opId: newUuidV4(),
                      id: newUuidV4(),
                      name: name.text.trim(),
                      kind: kind,
                      widthM: kind == 'sheet'
                          ? (double.tryParse(w.text) ?? 0) * toM
                          : 0,
                      heightM: kind == 'sheet'
                          ? (double.tryParse(h.text) ?? 0) * toM
                          : 0,
                      lengthM: kind == 'bar'
                          ? (double.tryParse(len.text) ?? 0) * toM
                          : 0,
                      quantity: int.tryParse(qty.text) ?? 1,
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(r.ok
                          ? 'Stock added.'
                          : 'Refused: ${r.message ?? r.status.name}')));
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}
