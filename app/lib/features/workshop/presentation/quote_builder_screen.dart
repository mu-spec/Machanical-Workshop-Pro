/// m53 — quotation builder (draft only): meta, rates, lines and the
/// import sheet. Imports read the existing project/BOM/stock data and
/// copy *quantities and prices only* — never geometry. Issue lives on the
/// preview (m54); issued rows are immutable here.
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
import '../../home/domain/project.dart';
import '../domain/money.dart';
import '../domain/quotation_totals.dart';
import '../export/quotation_document.dart';
import 'quote_line_editor_screen.dart' hide parsePercentToPpm;

class QuoteBuilderScreen extends ConsumerStatefulWidget {
  const QuoteBuilderScreen({required this.quotationId, super.key});

  final String quotationId;

  @override
  ConsumerState<QuoteBuilderScreen> createState() =>
      _QuoteBuilderScreenState();
}

class _QuoteBuilderScreenState extends ConsumerState<QuoteBuilderScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _terms = TextEditingController();
  final TextEditingController _tax = TextEditingController();
  final TextEditingController _discount = TextEditingController();
  final TextEditingController _overhead = TextEditingController();
  final TextEditingController _markup = TextEditingController();
  final TextEditingController _validity = TextEditingController();

  bool _metaLoaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _terms.dispose();
    _tax.dispose();
    _discount.dispose();
    _overhead.dispose();
    _markup.dispose();
    _validity.dispose();
    super.dispose();
  }

  void _fillMeta(QuotationRow q) {
    if (_metaLoaded) return;
    _metaLoaded = true;
    _title.text = q.title;
    _terms.text = q.terms;
    _tax.text = percentFromPpm(q.taxRatePpm);
    _discount.text = percentFromPpm(q.discountRatePpm);
    _overhead.text = minorToInput(q.overheadMinor);
    _markup.text = percentFromPpm(q.markupPpm);
    _validity.text = q.validityDays.toString();
  }

  Future<void> _saveMeta(QuotationRow q) async {
    setState(() => _saving = true);
    try {
      await ref.read(quotationRepositoryProvider).updateDraftMeta(
            q.id,
            title: _title.text.trim(),
            taxRatePpm: parsePercentToPpm(_tax.text),
            discountRatePpm: parsePercentToPpm(_discount.text),
            overheadMinor: parseToMinor(_overhead.text),
            markupPpm: parsePercentToPpm(_markup.text),
            validityDays: int.tryParse(_validity.text.trim()) ?? q.validityDays,
            terms: _terms.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quotation saved.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The quotation could not be saved.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickCustomer(QuotationRow q) async {
    final List<CustomerRow> customers =
        ref.watch(customerListProvider).valueOrNull ?? <CustomerRow>[];
    final CustomerRow? pick = await showDialog<CustomerRow>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: const Text('Choose customer'),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('No customer'),
          ),
          for (final CustomerRow c in customers.where(
              (CustomerRow c) => c.archivedAt == null || c.id == q.customerId))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, c),
              child: Text(c.name),
            ),
        ],
      ),
    );
    if (!mounted) return;
    await ref.read(quotationRepositoryProvider).updateDraftMeta(
          q.id,
          customerId: pick?.id ?? '',
        );
  }

  Future<void> _pickProject(QuotationRow q) async {
    final List<Project> projects =
        ref.watch(projectListProvider).valueOrNull ?? <Project>[];
    final Project? pick = await showDialog<Project>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: const Text('Attach project'),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('No project (standalone)'),
          ),
          for (final Project p in projects)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text(
                  '${p.jobNumber != null ? '${p.jobNumber} · ' : ''}${p.name}'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    await ref.read(quotationRepositoryProvider).updateDraftMeta(
          q.id,
          projectId: pick?.id ?? '',
        );
  }

  Future<void> _importBom(QuotationRow q) async {
    if (q.projectId == null || q.projectId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attach a project first — its saved parts come '
              'from there.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final List<SavedPartRow> parts = await ref
        .read(appDatabaseProvider)
        .watchSavedPartsForProject(q.projectId!)
        .first;
    if (!mounted) return;
    final Set<String> selected = <String>{};
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Import project parts (BOM)'),
          content: SizedBox(
            width: double.maxFinite,
            child: parts.isEmpty
                ? const Text(
                    'This project has no saved parts yet. Imports copy the '
                    'part name only — quantities and prices become editable '
                    'line fields; geometry never leaves its module.')
                : ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final SavedPartRow part in parts)
                        CheckboxListTile(
                          dense: true,
                          title: Text(part.designation),
                          subtitle: Text(part.description),
                          value: selected.contains(part.id),
                          onChanged: (bool? v) => setLocal(() {
                            if (v == true) {
                              selected.add(part.id);
                            } else {
                              selected.remove(part.id);
                            }
                          }),
                        ),
                    ],
                  ),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Import')),
          ],
        ),
      ),
    );
    if (ok != true || selected.isEmpty || !mounted) return;
    final List<QuoteLineRow> existing =
        await ref.read(quotationRepositoryProvider).linesOf(q.id);
    final List<QuoteLineDraft> next = _draftsOf(existing);
    int order = next.length;
    for (final SavedPartRow part in parts) {
      if (!selected.contains(part.id)) continue;
      next.add(QuoteLineDraft(
        kind: 'material',
        description:
            '${part.designation} — ${part.description}',
        quantityMicros: parseToMicros('1'),
        unit: 'pc',
        unitPriceMinor: 0,
        unitCostMinor: null,
        discountRatePpm: 0,
        currency: q.currency,
        sourceKind: 'part',
        sourceRefId: part.id,
        sourceRevision: null,
        sortOrder: order++,
      ));
    }
    await ref.read(quotationRepositoryProvider).replaceLines(q.id, next);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported ${next.length - existing.length} part '
              'line(s) at price 0 — set your price per line. Nothing else '
              'was copied.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _importStock(QuotationRow q) async {
    final List<StockItemRow> stock =
        await ref.read(stockServiceProvider).watchStock().first;
    if (!mounted) return;
    final Set<String> selected = <String>{};
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Import stock items'),
          content: SizedBox(
            width: double.maxFinite,
            child: stock.isEmpty
                ? const Text('No stock items yet.')
                : ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final StockItemRow item in stock)
                        CheckboxListTile(
                          dense: true,
                          title: Text(item.name),
                          subtitle: Text(
                              '${item.quantity} ${item.unit} available'),
                          value: selected.contains(item.id),
                          onChanged: (bool? v) => setLocal(() {
                            if (v == true) {
                              selected.add(item.id);
                            } else {
                              selected.remove(item.id);
                            }
                          }),
                        ),
                    ],
                  ),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Import')),
          ],
        ),
      ),
    );
    if (ok != true || selected.isEmpty || !mounted) return;
    final List<QuoteLineRow> existing =
        await ref.read(quotationRepositoryProvider).linesOf(q.id);
    final List<QuoteLineDraft> next = _draftsOf(existing);
    int order = next.length;
    for (final StockItemRow item in stock) {
      if (!selected.contains(item.id)) continue;
      next.add(QuoteLineDraft(
        kind: 'material',
        description: item.name,
        quantityMicros: parseToMicros('1'),
        unit: item.unit,
        unitPriceMinor: 0,
        unitCostMinor: null,
        discountRatePpm: 0,
        currency: q.currency,
        sourceKind: 'stock',
        sourceRefId: item.id,
        sourceRevision: null,
        sortOrder: order++,
      ));
    }
    await ref.read(quotationRepositoryProvider).replaceLines(q.id, next);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported ${next.length - existing.length} stock '
              'line(s) with quantity 1 — set the price per line. Stock '
              'balances were not changed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Existing lines as editable drafts — the shared shape for every
  /// import (wholesale replacement in one transaction).
  List<QuoteLineDraft> _draftsOf(List<QuoteLineRow> rows) {
    return <QuoteLineDraft>[
      for (final QuoteLineRow l in rows)
        QuoteLineDraft(
          kind: l.kind,
          description: l.description,
          quantityMicros: l.quantityMicros,
          unit: l.unit,
          unitPriceMinor: l.unitPriceMinor,
          unitCostMinor: l.unitCostMinor,
          discountRatePpm: l.discountRatePpm,
          currency: l.currency,
          sourceKind: l.sourceKind,
          sourceRefId: l.sourceRefId,
          sourceRevision: l.sourceRevision,
          sortOrder: l.sortOrder,
        ),
    ];
  }

  Future<void> _deleteLine(
      QuotationRow q, int index, List<QuoteLineRow> lines) async {
    final List<QuoteLineDraft> next = <QuoteLineDraft>[];
    for (int i = 0; i < lines.length; i++) {
      if (i == index) continue;
      next.addAll(_draftsOf(<QuoteLineRow>[lines[i]]));
    }
    await ref.read(quotationRepositoryProvider).replaceLines(q.id, next);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<QuotationRow>> snap =
        ref.watch(quotationListProvider);
    final QuotationRow? quote = snap.valueOrNull
        ?.where((QuotationRow q) => q.id == widget.quotationId)
        .firstOrNull;
    final AsyncValue<List<QuoteLineRow>> linesSnap =
        ref.watch(quotationLinesProvider(widget.quotationId));

    if ((snap.valueOrNull == null) || quote == null || (linesSnap.valueOrNull == null)) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Quotation'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final QuotationRow q = quote;
    if (q.status != 'draft') {
      // Immutability: issued rows open read-only on the preview instead.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.pushReplacementNamed('quotePreview',
              pathParameters: <String, String>{'id': q.id});
        }
      });
      return Scaffold(
        backgroundColor: AppColors.canvas,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    _fillMeta(q);
    final List<QuoteLineRow> lines = linesSnap.valueOrNull!;
    final QuotationTotals totals = computeQuotationTotals(
      lines: lines
          .map((QuoteLineRow l) => QuotationLineInput(
                id: l.id,
                currency: l.currency,
                quantityMicros: l.quantityMicros,
                unitPriceMinor: l.unitPriceMinor,
                unitCostMinor: l.unitCostMinor,
                discountRatePpm: l.discountRatePpm,
              ))
          .toList(),
      config: QuotationConfig(
        currency: q.currency,
        taxRatePpm: q.taxRatePpm,
        discountRatePpm: q.discountRatePpm,
        overheadMinor: q.overheadMinor,
      ),
    );
    final String currency = q.currency;
    final String? mismatchMessage = totals.hasCurrencyMismatch
        ? 'Lines in other currencies were excluded from these totals: '
            '${totals.currencyMismatches.join(', ')}. Fix the line '
            'currency before issuing.'
        : null;

    final CustomerRow? customer = (ref.watch(customerListProvider).valueOrNull ??
            <CustomerRow>[])
        .where((CustomerRow c) => c.id == q.customerId)
        .firstOrNull;
    final Project? project = (ref.watch(projectListProvider).valueOrNull ??
            <Project>[])
        .where((Project p) => p.id == q.projectId)
        .firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Build quotation'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : () => _saveMeta(q),
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
          TextButton(
            onPressed: () => context.pushNamed('quotePreview',
                pathParameters: <String, String>{'id': q.id}),
            child: const Text('Preview'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: <Widget>[
          if (mismatchMessage != null) _errorBox(mismatchMessage),
          _sectionCard('Details', <Widget>[
            _textField(_title, 'Title', 'Untitled quotation'),
            const SizedBox(height: AppSpacing.md),
            _tileRow(
              'Customer',
              customer?.name ?? 'No customer',
              () => _pickCustomer(q),
            ),
            _tileRow(
              'Project',
              project == null
                  ? 'None (standalone)'
                  : '${project.name}${project.jobNumber != null ? ' · ${project.jobNumber}' : ''}',
              () => _pickProject(q),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                    child: _textField(_tax, 'Tax (%)', '0',
                        numeric: true)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                    child: _textField(_discount, 'Quote discount (%)', '0',
                        numeric: true)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                    child: _textField(_overhead, 'Overhead (amount)', '0.00',
                        numeric: true)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                    child: _textField(_markup, 'Markup (%)', '0',
                        numeric: true)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                    child: _textField(_validity, 'Validity (days)', '30',
                        numeric: true)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _textField(_terms, 'Terms', 'Printed on the quotation',
                maxLines: 3),
          ]),
          const SizedBox(height: AppSpacing.md),
          _sectionCard('Import (no geometry copied)', <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => _importBom(q),
                  icon: const Icon(Icons.list_alt, size: 18),
                  label: const Text('Project parts (BOM)'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _importStock(q),
                  icon: const Icon(Icons.warehouse_outlined, size: 18),
                  label: const Text('Stock items'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Imports copy quantities and prices into editable lines. '
              'Quotes never change stock balances, and stock imports start '
              'at price 0 — you set the price.',
              style: AppTypography.lightCardSubtitle,
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          _sectionCard(
            'Lines (${lines.length})',
            <Widget>[
              if (lines.isEmpty)
                Text('No lines yet — add one or import above.',
                    style: AppTypography.lightCardSubtitle)
              else
                for (int i = 0; i < lines.length; i++)
                  _lineTile(q, lines, i),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.icon(
                onPressed: () => context.pushNamed('quoteLineEditor',
                    pathParameters: <String, String>{'id': q.id}),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add line'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionCard('Totals', <Widget>[
            _totalRow('Subtotal', Money(totals.subtotalMinor, currency).format()),
            if (totals.quoteDiscountMinor > 0)
              _totalRow('Discount',
                  '- ${Money(totals.quoteDiscountMinor, currency).format()}'),
            if (totals.taxMinor > 0)
              _totalRow('Tax', Money(totals.taxMinor, currency).format()),
            if (totals.overheadMinor > 0)
              _totalRow('Overhead',
                  Money(totals.overheadMinor, currency).format()),
            const Divider(color: AppColors.border),
            _totalRow('Total', Money(totals.totalMinor, currency).format(),
                bold: true),
            if (totals.costedLineCount > 0)
              Text(
                'Estimated cost ${Money(totals.estimatedCostMinor, currency).format()}'
                ' over ${totals.costedLineCount}/${totals.lineCount} costed '
                'lines · stored markup ${formatPpm(q.markupPpm)}'
                '${totals.marginPpm != null ? ' · derived margin ${formatPpm(totals.marginPpm!)}' : ''}'
                ' (estimates, not accounting).',
                style: AppTypography.lightCardSubtitle,
              ),
          ]),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: _saving ? null : () => _saveMeta(q),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blue600,
              minimumSize: const Size.fromHeight(
                  AppSpacing.onboardingActionHeight),
            ),
            child: Text(_saving ? 'Saving…' : 'Save quotation'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () => context.pushNamed('quotePreview',
                pathParameters: <String, String>{'id': q.id}),
            style: OutlinedButton.styleFrom(
              minimumSize:
                  const Size.fromHeight(AppSpacing.onboardingActionHeight),
            ),
            child: const Text('Preview & issue'),
          ),
        ],
      ),
    );
  }

  Widget _errorBox(String message) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.dangerBg,
          borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        ),
        child: Text(message,
            style: AppTypography.fieldError.copyWith(color: AppColors.danger)),
      );

  Widget _sectionCard(String title, List<Widget> children) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      );

  Widget _tileRow(String label, String value, VoidCallback onTap) =>
      InkWell(
        borderRadius: BorderRadius.circular(AppRadius.search),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.smm),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.search),
          ),
          child: Row(
            children: <Widget>[
              Text(label, style: AppTypography.fieldLabel),
              const Spacer(),
              Flexible(
                child: Text(value,
                    style: AppTypography.fieldValue,
                    overflow: TextOverflow.ellipsis),
              ),
              const Icon(Icons.unfold_more, size: 14, color: AppColors.ink400),
            ],
          ),
        ),
      );

  Widget _lineTile(QuotationRow q, List<QuoteLineRow> lines, int i) {
    final QuoteLineRow l = lines[i];
    final String source;
    switch (l.sourceKind) {
      case 'service':
        source = 'project service';
      case 'bom':
        source = 'BOM / cut-plan';
      case 'stock':
        source = 'stock';
      default:
        source = 'manual';
    }
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.smm),
      onTap: () => context.pushNamed('quoteLineEditor',
          pathParameters: <String, String>{'id': q.id},
          queryParameters: <String, String>{'index': '$i'}),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l.description, style: AppTypography.fieldValue),
                  Text(
                    '${QuotationDocument.kindLabel(l.kind)} · '
                    '${formatQuantityMicros(l.quantityMicros)} ${l.unit} · '
                    '$source',
                    style: AppTypography.lightCardSubtitle,
                  ),
                ],
              ),
            ),
            Text(minorToInput(l.unitPriceMinor),
                style: AppTypography.detailValue),
            IconButton(
              tooltip: 'Delete line',
              onPressed: () => _deleteLine(q, i, lines),
              icon: const Icon(Icons.delete_outline,
                  size: 18, color: AppColors.ink400),
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(label,
                style: bold
                    ? AppTypography.lightCardTitle
                    : AppTypography.fieldValue),
            Text(value,
                style:
                    bold ? AppTypography.lightCardTitle : AppTypography.detailValue),
          ],
        ),
      );

  Widget _textField(
    TextEditingController c,
    String label,
    String hint, {
    int maxLines = 1,
    bool numeric = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: c,
          maxLines: maxLines,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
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
