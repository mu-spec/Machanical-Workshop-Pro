/// mstock-move — explicit movement on one stock item: receive, consume,
/// adjust, return. Every action asks for the numbers, states its effect,
/// and lands in the ledger with its own operation id. Quotes and plans
/// never appear here — they don't move stock.
library;

import 'package:flutter/material.dart';
import '../../../core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/id.dart';
import '../../../data/database/app_database.dart';
import '../../cutting/application/stock_service.dart';

class StockMoveScreen extends ConsumerStatefulWidget {
  const StockMoveScreen({required this.stockItemId, super.key});

  final String stockItemId;

  @override
  ConsumerState<StockMoveScreen> createState() => _StockMoveScreenState();
}

class _StockMoveScreenState extends ConsumerState<StockMoveScreen> {
  String _action = 'receive';
  final TextEditingController _qty = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit(StockItemRow item) async {
    final int qty = int.tryParse(_qty.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(
          () => _error = 'Quantity must be a whole number above zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final StockService service = ref.read(stockServiceProvider);
    final String opId = newUuidV4();
    final StockOpResult result;
    switch (_action) {
      case 'receive':
        result = await service.receiveMore(
          opId: opId,
          stockItemId: widget.stockItemId,
          qty: qty,
          note: _reason.text.trim(),
        );
      case 'consume':
        if (_reason.text.trim().isEmpty) {
          setState(() {
            _busy = false;
            _error = 'Consumption needs a reason — history must be honest.';
          });
          return;
        }
        result = await service.consumeOut(
          opId: opId,
          stockItemId: widget.stockItemId,
          qty: qty,
          reason: _reason.text.trim(),
        );
      case 'adjust':
        if (_reason.text.trim().isEmpty) {
          setState(() {
            _busy = false;
            _error = 'An adjustment needs a reason — history must be honest.';
          });
          return;
        }
        result = await service.adjust(
          opId: opId,
          stockItemId: widget.stockItemId,
          newQuantity: qty,
          reason: _reason.text.trim(),
        );
      default:
        result = const StockOpResult(StockOpStatus.invalid,
            message: 'Unknown action.');
    }
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message ??
            'The movement was refused. Nothing changed.';
      });
      return;
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final StockService service = ref.watch(stockServiceProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Move stock'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
      ),
      body: StreamBuilder<List<StockItemRow>>(
        stream: service.watchStock(),
        builder:
            (BuildContext context, AsyncSnapshot<List<StockItemRow>> snap) {
          final StockItemRow? item = (snap.data ?? <StockItemRow>[])
              .where((StockItemRow r) => r.id == widget.stockItemId)
              .firstOrNull;
          if (item == null) {
            return Center(
              child: Text('This item no longer exists.',
                  style: AppTypography.emptyBody),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: <Widget>[
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius:
                        BorderRadius.circular(AppSpacing.optionCardRadius),
                  ),
                  child: Text(_error!,
                      style: AppTypography.fieldError
                          .copyWith(color: AppColors.danger)),
                ),
              Text(
                '${item.name} — ${item.quantity} ${item.unit} available',
                style: AppTypography.lightCardTitle,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Action', style: AppTypography.fieldLabel),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final (String, String, IconData) a in <(String, String, IconData)>[
                    ('receive', 'Receive', Icons.add_circle_outline),
                    ('consume', 'Consume', Icons.remove_circle_outline),
                    ('adjust', 'Adjust to', Icons.tune),
                  ])
                    ChoiceChip(
                      avatar: Icon(a.$3, size: 16),
                      label: Text(a.$2),
                      selected: _action == a.$1,
                      onSelected: (_) => setState(() => _action = a.$1),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                _action == 'adjust'
                    ? 'New absolute quantity (the ledger records the delta)'
                    : 'Quantity (${item.unit})',
                style: AppTypography.fieldLabel,
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _qty,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: AppTypography.searchHint,
                  filled: true,
                  fillColor: AppColors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.search),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                _action == 'consume' ? 'Reason *' : 'Note',
                style: AppTypography.fieldLabel,
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _reason,
                decoration: InputDecoration(
                  hintText: _action == 'consume'
                      ? 'Why is this leaving stock?'
                      : 'Optional context for the ledger',
                  hintStyle: AppTypography.searchHint,
                  filled: true,
                  fillColor: AppColors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.search),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _busy ? null : () => _submit(item),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                  minimumSize: const Size.fromHeight(
                      AppSpacing.onboardingActionHeight),
                ),
                child: Text(_busy ? 'Recording…' : 'Record movement'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Each movement gets its own operation id and can be '
                'reversed later — never silently edited. Adjust refuses to '
                'set quantity below what is reserved.',
                style: AppTypography.lightCardSubtitle,
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}
