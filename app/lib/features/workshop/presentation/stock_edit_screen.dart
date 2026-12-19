/// Add / edit one inventory item (m55/m56). Creation goes through the
/// stock service's `upsertStock` (which also writes the first ledger
/// entry); metadata through `updateMetadata` (never a movement — editing a
/// bin location does not move stock).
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

class StockEditScreen extends ConsumerStatefulWidget {
  const StockEditScreen({this.stockItemId, super.key});

  final String? stockItemId;

  @override
  ConsumerState<StockEditScreen> createState() => _StockEditScreenState();
}

class _StockEditScreenState extends ConsumerState<StockEditScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _category = TextEditingController();
  final TextEditingController _supplier = TextEditingController();
  final TextEditingController _bin = TextEditingController();
  final TextEditingController _threshold = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  static const List<String> _kinds = <String>['sheet', 'bar', 'other'];
  static const List<String> _categories = <String>[
    'raw', 'spare', 'consumable', 'offcut', 'other',
  ];

  String _kind = 'sheet';
  String _categoryValue = 'raw';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.stockItemId != null) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<StockItemRow> rows = await ref
        .read(stockServiceProvider)
        .watchStock()
        .first;
    final StockItemRow? item = rows
        .where((StockItemRow r) => r.id == widget.stockItemId)
        .firstOrNull;
    if (!mounted) return;
    if (item == null) {
      setState(() {
        _loading = false;
        _error = 'That item no longer exists.';
      });
      return;
    }
    _name.text = item.name;
    _kind = _kinds.contains(item.kind) ? item.kind : 'other';
    _categoryValue =
        _categories.contains(item.category) ? item.category : 'other';
    _supplier.text = item.supplier ?? '';
    _bin.text = item.binLocation ?? '';
    _threshold.text = item.minStock?.toString() ?? '';
    _unit.text = item.unit;
    _notes.text = item.notes;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _supplier.dispose();
    _bin.dispose();
    _threshold.dispose();
    _unit.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Name is required.');
      return;
    }
    final double? threshold =
        _threshold.text.trim().isEmpty ? null : double.tryParse(_threshold.text.trim());
    if (_threshold.text.trim().isNotEmpty && threshold == null) {
      setState(() => _error = 'Threshold must be a number or left empty.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final StockService service = ref.read(stockServiceProvider);
    try {
      if (widget.stockItemId == null) {
        final String id = newUuidV4();
        final StockOpResult created = await service.upsertStock(
          opId: newUuidV4(),
          id: id,
          name: name,
          kind: _kind,
        );
        if (!created.ok) {
          setState(() {
            _busy = false;
            _error = created.message ?? 'The item could not be created.';
          });
          return;
        }
        await service.updateMetadata(
          stockItemId: id,
          category: _categoryValue,
          supplier: _supplier.text.trim(),
          binLocation: _bin.text.trim(),
          minStock: threshold,
          clearMinStock: threshold == null,
          unit: _unit.text.trim().isEmpty ? 'ea' : _unit.text.trim(),
          notes: _notes.text.trim(),
        );
      } else {
        await service.updateMetadata(
          stockItemId: widget.stockItemId!,
          name: name,
          kind: _kind,
          category: _categoryValue,
          supplier: _supplier.text.trim(),
          binLocation: _bin.text.trim(),
          minStock: threshold,
          clearMinStock: threshold == null,
          unit: _unit.text.trim().isEmpty ? 'ea' : _unit.text.trim(),
          notes: _notes.text.trim(),
        );
      }
      if (mounted) context.pop();
    } on Object {
      setState(() {
        _busy = false;
        _error = 'The item could not be saved. Nothing changed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(widget.stockItemId == null
            ? 'Add inventory item'
            : 'Edit inventory item'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _busy || _loading ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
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
                _label('Name *'),
                _field(_name, 'e.g. Mild steel sheet 1220×2440'),
                const SizedBox(height: AppSpacing.md),
                _label('Kind'),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String k in _kinds)
                      ChoiceChip(
                        label: Text(k),
                        selected: _kind == k,
                        onSelected: (_) => setState(() => _kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Category'),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String c in _categories)
                      ChoiceChip(
                        label: Text(c),
                        selected: _categoryValue == c,
                        onSelected: (_) =>
                            setState(() => _categoryValue = c),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Supplier'),
                _field(_supplier, 'Optional'),
                const SizedBox(height: AppSpacing.md),
                _label('Bin / shelf'),
                _field(_bin, 'Optional location label'),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _label('Low-stock threshold'),
                          _field(_threshold, 'Empty = never flagged'),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _label('Unit'),
                          _field(_unit, 'ea'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Notes'),
                _field(_notes, 'Optional', maxLines: 3),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_busy ? 'Saving…' : 'Save item'),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Editing metadata never changes the quantity — numbers '
                  'move only through explicit movements on the item screen.',
                  style: AppTypography.lightCardSubtitle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  Widget _label(String text) => Text(text, style: AppTypography.fieldLabel);

  Widget _field(TextEditingController c, String hint, {int maxLines = 1}) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.searchHint,
        filled: true,
        fillColor: AppColors.white,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.search),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}
