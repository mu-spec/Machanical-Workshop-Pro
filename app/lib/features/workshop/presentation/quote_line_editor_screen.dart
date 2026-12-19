/// mquote-lines — one quotation line, draft only. Quantity/price/cost are
/// entered in human units and stored as integers (micros/minors/ppm);
/// money never passes through a double. Source rows are read-only badges:
/// importing never copies geometry, only the numbers the source already
/// proved.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/quotation_repository.dart';
import '../domain/money.dart';

class QuoteLineEditorScreen extends ConsumerStatefulWidget {
  const QuoteLineEditorScreen({
    required this.quotationId,
    this.lineIndex,
    super.key,
  });

  final String quotationId;

  /// Null = new line.
  final int? lineIndex;

  @override
  ConsumerState<QuoteLineEditorScreen> createState() =>
      _QuoteLineEditorScreenState();
}

class _QuoteLineEditorScreenState extends ConsumerState<QuoteLineEditorScreen> {
  static const List<String> _kinds = <String>[
    'material', 'labour', 'machine', 'consumables', 'finishing',
    'service', 'other', 'overhead',
  ];

  late final TextEditingController _description;
  late final TextEditingController _quantity;
  late final TextEditingController _unit;
  late final TextEditingController _unitPrice;
  late final TextEditingController _unitCost;
  late final TextEditingController _discount;

  String _kind = 'material';
  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _description = TextEditingController();
    _quantity = TextEditingController();
    _unit = TextEditingController(text: 'pc');
    _unitPrice = TextEditingController();
    _unitCost = TextEditingController();
    _discount = TextEditingController(text: '0');
    if (widget.lineIndex != null) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<QuoteLineRow> lines =
        await ref.read(quotationRepositoryProvider).linesOf(widget.quotationId);
    if (!mounted) return;
    final int i = widget.lineIndex!;
    if (i < 0 || i >= lines.length) {
      setState(() {
        _loading = false;
        _error = 'That line no longer exists.';
      });
      return;
    }
    final QuoteLineRow l = lines[i];
    _kind = l.kind;
    _description.text = l.description;
    _quantity.text = formatQuantityMicros(l.quantityMicros);
    _unit.text = l.unit;
    // Price/cost are stored in minor units; show plain decimal text.
    _unitPrice.text = minorToInput(l.unitPriceMinor);
    _unitCost.text =
        l.unitCostMinor == null ? '' : minorToInput(l.unitCostMinor!);
    _discount.text = percentFromPpm(l.discountRatePpm);
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _description.dispose();
    _quantity.dispose();
    _unit.dispose();
    _unitPrice.dispose();
    _unitCost.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<void> _save({bool andAddAnother = false}) async {
    final String description = _description.text.trim();
    final int quantityMicros = parseToMicros(_quantity.text);
    final int unitPriceMinor = parseToMinor(_unitPrice.text);
    final int? unitCostMinor =
        _unitCost.text.trim().isEmpty ? null : parseToMinor(_unitCost.text);
    final int discountPpm = parsePercentToPpm(_discount.text);

    if (description.isEmpty) {
      setState(() => _error = 'Description is required.');
      return;
    }
    if (quantityMicros <= 0) {
      setState(() => _error = 'Quantity must be greater than zero.');
      return;
    }
    if (unitPriceMinor < 0) {
      setState(() => _error = 'Unit price cannot be negative.');
      return;
    }
    if (discountPpm < 0 || discountPpm > 1000000) {
      setState(() => _error = 'Discount must be between 0 and 100%.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final QuotationRepository repo =
          ref.read(quotationRepositoryProvider);
      final QuotationRow? quote = await repo.byId(widget.quotationId);
      if (quote == null || quote.status != 'draft') {
        setState(() {
          _saving = false;
          _error = 'Only draft quotations have editable lines.';
        });
        return;
      }
      final List<QuoteLineRow> existing =
          await repo.linesOf(widget.quotationId);
      final QuoteLineRow? current = widget.lineIndex != null &&
              widget.lineIndex! >= 0 &&
              widget.lineIndex! < existing.length
          ? existing[widget.lineIndex!]
          : null;

      final QuoteLineDraft draft = QuoteLineDraft(
        kind: _kind,
        description: description,
        quantityMicros: quantityMicros,
        unit: _unit.text.trim().isEmpty ? 'pc' : _unit.text.trim(),
        unitPriceMinor: unitPriceMinor,
        unitCostMinor: unitCostMinor,
        discountRatePpm: discountPpm,
        currency: quote.currency,
        sourceKind: current?.sourceKind,
        sourceRefId: current?.sourceRefId,
        sourceRevision: current?.sourceRevision,
        sortOrder: current?.sortOrder ?? existing.length,
      );

      final List<QuoteLineDraft> next = <QuoteLineDraft>[
        for (int i = 0; i < existing.length; i++)
          if (i != widget.lineIndex)
            QuoteLineDraft(
              kind: existing[i].kind,
              description: existing[i].description,
              quantityMicros: existing[i].quantityMicros,
              unit: existing[i].unit,
              unitPriceMinor: existing[i].unitPriceMinor,
              unitCostMinor: existing[i].unitCostMinor,
              discountRatePpm: existing[i].discountRatePpm,
              currency: existing[i].currency,
              sourceKind: existing[i].sourceKind,
              sourceRefId: existing[i].sourceRefId,
              sourceRevision: existing[i].sourceRevision,
              sortOrder: existing[i].sortOrder,
            ),
      ];
      // Preserve the edited slot's position.
      if (widget.lineIndex != null &&
          widget.lineIndex! >= 0 &&
          widget.lineIndex! <= next.length) {
        next.insert(widget.lineIndex!, draft);
      } else {
        next.add(draft);
      }
      await repo.replaceLines(widget.quotationId, next);
      if (!mounted) return;
      if (andAddAnother) {
        setState(() {
          _saving = false;
          _description.text = '';
          _quantity.text = '';
          _unitPrice.text = '';
          _unitCost.text = '';
          _discount.text = '0';
          _kind = 'material';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Line added — the totals were recalculated.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        context.pop();
      }
    } on Object catch (e) {
      setState(() {
        _saving = false;
        _error = '${e is QuotationImmutableException ? e.message : 'The line could not be saved.'}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(widget.lineIndex == null ? 'Add line' : 'Edit line'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _saving || _loading ? null : () => _save(),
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
                Text('Kind', style: AppTypography.fieldLabel),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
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
                _field(_description, 'Description *',
                    'What the customer is paying for'),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(child: _field(_quantity, 'Quantity *', '1')),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: _field(_unit, 'Unit', 'pc / hr / m')),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(child: _field(_unitPrice, 'Unit price *', '0.00')),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                        child: _field(_unitCost, 'Unit cost (estimate)',
                            'optional')),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _field(_discount, 'Discount (%)', '0 — up to 100'),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _saving ? null : () => _save(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_saving ? 'Saving…' : 'Save line'),
                ),
                if (widget.lineIndex == null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: _saving ? null : () => _save(andAddAnother: true),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                          AppSpacing.onboardingActionHeight),
                    ),
                    child: const Text('Save & add another'),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Stored as integer minor units — the same engine the '
                  'quotation totals and reports use. Cost is optional and '
                  'feeds the estimate block only.',
                  style: AppTypography.lightCardSubtitle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
        ),
      ],
    );
  }
}

/// Input helpers: decimal text ↔ integer minor / micro units. Parsing is
/// exact (string arithmetic), never `double.parse`.
int parseToMicros(String text) {
  final _Decimal? d = _Decimal.parse(text.trim());
  if (d == null) return 0;
  return d.scaled(6);
}

int parseToMinor(String text) {
  final _Decimal? d = _Decimal.parse(text.trim());
  if (d == null) return 0;
  return d.scaled(2);
}

int parsePercentToPpm(String text) {
  final _Decimal? d = _Decimal.parse(text.trim());
  if (d == null) return 0;
  return d.scaled(4); // 1.00% → 10000 ppm
}

String minorToInput(int minor) {
  final bool neg = minor < 0;
  final int abs = minor.abs();
  final String s = abs.toString().padLeft(3, '0');
  final String out = '${s.substring(0, s.length - 2)}.${s.substring(s.length - 2)}';
  return neg ? '-$out' : out;
}

/// Exact percent display: 10000 ppm = 1.00%. Trailing zeros are trimmed;
/// parsing the result back through [parsePercentToPpm] is lossless.
String percentFromPpm(int ppm) {
  final bool neg = ppm < 0;
  final int abs = ppm.abs();
  final int whole = abs ~/ 10000;
  final String frac = (abs % 10000).toString().padLeft(4, '0');
  String out = '$whole.$frac';
  while (out.endsWith('0')) {
    out = out.substring(0, out.length - 1);
  }
  if (out.endsWith('.')) out = out.substring(0, out.length - 1);
  return neg ? '-$out' : out;
}

/// Exact decimal parsing: "12.5" → sign, digits, exponent applied by
/// scaling the digit string. No floating point at any step.
class _Decimal {
  const _Decimal(this.negative, this.digits, this.pointPos);

  final bool negative;
  final String digits;
  final int pointPos;

  static _Decimal? parse(String text) {
    if (text.isEmpty) return null;
    String t = text;
    bool neg = false;
    if (t.startsWith('-')) {
      neg = true;
      t = t.substring(1);
    } else if (t.startsWith('+')) {
      t = t.substring(1);
    }
    if (t.isEmpty) return null;
    if (!RegExp(r'^\d*(\.\d*)?$').hasMatch(t) ||
        !t.contains(RegExp(r'\d'))) {
      return null;
    }
    final int dot = t.indexOf('.');
    final String intPart = dot < 0 ? t : t.substring(0, dot);
    final String fracPart = dot < 0 ? '' : t.substring(dot + 1);
    return _Decimal(neg, intPart + fracPart, dot < 0 ? intPart.length : dot);
  }

  /// Value × 10^[places], rounded half away from zero at the target
  /// scale. String arithmetic only — no floating point at any step.
  int scaled(int places) {
    // value = int(digits) × 10^(-(len - pointPos))
    final int shift = places - digits.length + pointPos;
    String work = digits;
    bool roundUp = false;
    if (shift >= 0) {
      work = work.padRight(work.length + shift, '0');
    } else {
      final int cut = work.length + shift;
      if (cut <= 0) {
        // Everything dropped: round up only when the dropped part ≥ half
        // of the last kept unit (e.g. 0.005 → 0.01 at 2 places).
        final String dropped = work;
        final bool atLeastHalf = dropped.isNotEmpty &&
            (dropped.codeUnitAt(0) > '5'.codeUnitAt(0) ||
                (dropped.codeUnitAt(0) == '5'.codeUnitAt(0) &&
                    dropped.substring(1).split('').any(
                        (String ch) => ch != '0')));
        final int v = atLeastHalf ? 1 : 0;
        return negative ? -v : v;
      }
      final String kept = work.substring(0, cut);
      final String rest = work.substring(cut);
      roundUp = rest.isNotEmpty &&
          (rest.codeUnitAt(0) > '5'.codeUnitAt(0) ||
              (rest.codeUnitAt(0) == '5'.codeUnitAt(0) &&
                  rest.substring(1).split('').any((String ch) => ch != '0')));
      work = kept;
    }
    int value = work.isEmpty ? 0 : int.parse(work);
    if (roundUp) value += 1;
    return negative ? -value : value;
  }
}
