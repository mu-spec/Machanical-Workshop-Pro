/// m58 — reports from persisted data only: quotation summary, inventory
/// valuation, low stock, and invoice/receipt records. Export as PDF (the
/// same layout engine as documents) or CSV (hand-rolled, RFC 4180, formula
/// neutralised). QR labels render offline with `qr_flutter` — the label
/// shows the item id; nothing claims the camera can scan it back.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../cutting/application/stock_service.dart';
import '../domain/money.dart';
import '../domain/quotation_totals.dart';
import '../export/document_exporter.dart';
import '../export/document_layouts.dart';
import '../export/text_pdf.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  bool _busy = false;

  List<QuotationRow> _quotes() =>
      ref.read(quotationListProvider).valueOrNull ?? <QuotationRow>[];
  Future<
      (List<QuotationRow>, List<StockItemRow>, List<InvoiceRow>)>
      _loadAll() async {
    return (_quotes(), await _stockAsync(), await _invoices());
  }

  Future<List<StockItemRow>> _stockAsync() =>
      ref.read(stockServiceProvider).watchStock().first;
  Future<List<InvoiceRow>> _invoices() =>
      ref.read(quotationRepositoryProvider).watchInvoices().first;

  ({List<ReportBlock> blocks, String currencyNote, String subtitle,
      List<String> filters}) _compose(
    List<QuotationRow> quotes,
    List<StockItemRow> stock,
    List<InvoiceRow> invoices,
  ) {
    final List<ReportBlock> blocks = <ReportBlock>[];

    // Quotation summary by status.
    final Map<String, int> counts = <String, int>{};
    final Map<String, int> totalsByCurrency = <String, int>{};
    for (final QuotationRow q in quotes) {
      counts[q.status] = (counts[q.status] ?? 0) + 1;
      totalsByCurrency[q.currency] =
          (totalsByCurrency[q.currency] ?? 0) + q.totalMinor;
    }
    blocks.add(ReportBlock(
      title: 'Quotations by status',
      rows: <ReportRow>[
        for (final MapEntry<String, int> e in counts.entries)
          ReportRow(cells: <String>[e.key, '${e.value}']),
        const ReportRow(cells: <String>['—', '—'], emphasised: true),
        for (final MapEntry<String, int> e in totalsByCurrency.entries)
          ReportRow(
            cells: <String>['Total (${e.key})', Money(e.value, e.key).format()],
            emphasised: true,
          ),
      ],
    ));

    // Inventory valuation (only rows with a cost — others are not zero).
    int valuedCount = 0;
    int uncosted = 0;
    double valueSum = 0;
    final List<String> valueLines = <String>[];
    for (final StockItemRow item in stock) {
      if (item.unitCost == null || item.unitCost! <= 0) {
        uncosted += 1;
        continue;
      }
      valuedCount += 1;
      final double v = item.unitCost! * item.quantity;
      valueSum += v;
      valueLines.add(item.name);
    }
    blocks.add(ReportBlock(
      title: 'Inventory valuation (cost × quantity)',
      rows: <ReportRow>[
        ReportRow(cells: <String>['Costed items', '$valuedCount']),
        ReportRow(cells: <String>['Items without a cost', '$uncosted']),
        const ReportRow(cells: <String>['—', '—'], emphasised: true),
        ReportRow(
          cells: <String>[
            'Sum of costed value',
            valueSum.toStringAsFixed(2),
          ],
          emphasised: true,
        ),
      ],
    ));

    // Low stock.
    final List<StockItemRow> low = stock
        .where((StockItemRow i) =>
            i.minStock != null && i.minStock! <= i.quantity)
        .toList();
    blocks.add(ReportBlock(
      title: 'Low stock (threshold configured and reached)',
      rows: <ReportRow>[
        for (final StockItemRow i in low)
          ReportRow(cells: <String>[
            i.name,
            '${i.quantity} / ${i.minStock} ${i.unit}',
          ]),
      ],
    ));

    // Invoice/receipt records.
    final Map<String, int> invCounts = <String, int>{};
    for (final InvoiceRow v in invoices) {
      invCounts['${v.kind} · ${v.status}'] =
          (invCounts['${v.kind} · ${v.status}'] ?? 0) + 1;
    }
    blocks.add(ReportBlock(
      title: 'Invoice & receipt records',
      rows: <ReportRow>[
        for (final MapEntry<String, int> e in invCounts.entries)
          ReportRow(cells: <String>[e.key, '${e.value}']),
      ],
    ));

    final String subtitle =
        'Workshop reports · ${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
    return (
      blocks: blocks,
      currencyNote:
          'Money figures are exact integer minor units. Mixed currencies '
          'are never summed — totals are per currency. Estimates are not '
          'accounting, tax or banking advice.',
      subtitle: subtitle,
      filters: <String>[
        'Source: persisted data only (quotes: ${quotes.length}, '
            'stock: ${stock.length}, records: ${invoices.length})',
      ],
    );
  }

  Future<void> _exportPdf() async {
    setState(() => _busy = true);
    try {
      final List<QuotationRow> quotes = _quotes();
      final List<StockItemRow> stock = await _stockAsync();
      final List<InvoiceRow> invoices = await _invoices();
      final composed = _compose(quotes, stock, invoices);
      final List<PdfTextPage> pages = layoutReportPdf(
        title: 'Workshop report',
        subtitle: composed.subtitle,
        filters: composed.filters,
        blocks: composed.blocks,
        currencyNote: composed.currencyNote,
      );
      final Uint8List pdf = buildTextPdf(PdfTextDocument(
        pages: pages,
        title: 'Workshop report',
      ));
      if (!mounted) return;
      final DocumentExportOutcome outcome = await const DocumentExporter()
          .saveBytes(
        bytes: pdf,
        suggestedName: DocumentExporter.safeFileName('workshop-report', 'pdf'),
        dialogTitle: 'Save report PDF',
      );
      if (mounted) _report(outcome, 'PDF');
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The report PDF could not be produced.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv() async {
    setState(() => _busy = true);
    try {
      final List<QuotationRow> quotes = _quotes();
      final List<StockItemRow> stock = await _stockAsync();
      final List<InvoiceRow> invoices = await _invoices();
      final List<List<String>> rows = <List<String>>[
        <String>['Section', 'Key', 'Value'],
        for (final QuotationRow q in quotes)
          <String>[
            'quotation',
            q.number ?? 'draft:${q.id}',
            '${q.status};rev${q.revision};${q.totalMinor} ${q.currency}'
                '${q.sourceOutdated ? ';SOURCE CHANGED' : ''}',
          ],
        for (final StockItemRow i in stock)
          <String>[
            'stock',
            i.name,
            'qty ${i.quantity} ${i.unit};category ${i.category}'
                '${i.minStock != null ? ';lowAt ${i.minStock}' : ''}'
                '${i.supplier != null ? ';supplier ${i.supplier}' : ''}'
                '${i.binLocation != null ? ';bin ${i.binLocation}' : ''}',
          ],
        for (final InvoiceRow v in invoices)
          <String>[
            'record',
            v.number,
            '${v.kind};${v.status};${v.amountMinor} ${v.currency}',
          ],
      ];
      final String csv = DocumentExporter.buildCsv(rows);
      if (!mounted) return;
      final DocumentExportOutcome outcome = await const DocumentExporter()
          .saveText(
        text: csv,
        suggestedName: DocumentExporter.safeFileName('workshop-report', 'csv'),
        dialogTitle: 'Save report CSV',
      );
      if (mounted) _report(outcome, 'CSV');
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The report CSV could not be produced.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _report(DocumentExportOutcome outcome, String what) {
    final String message;
    switch (outcome) {
      case DocumentExportOutcome.saved:
        message = '$what report saved where you chose.';
      case DocumentExportOutcome.cancelled:
        message = 'Save cancelled — nothing was written.';
      case DocumentExportOutcome.failed:
        message = '$what could not be written there. Try another location.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _qrLabel(StockItemRow item) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Label — ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'QR label (offline). It encodes this item\'s id; scanning it '
              'back is not a feature of this app.',
              style: AppTypography.lightCardSubtitle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.white,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(AppSpacing.smm),
              ),
              child: QrImageView(
                data: 'workshop-stock:${item.id}',
                size: 180,
                backgroundColor: AppColors.white,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('${item.name} · ${item.quantity} ${item.unit} · bin '
                '${item.binLocation ?? '—'}',
                style: AppTypography.lightCardSubtitle,
                textAlign: TextAlign.center),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: _busy ? null : _exportCsv,
            icon: const Icon(Icons.table_chart_outlined, size: 18),
            label: const Text('CSV'),
          ),
          TextButton.icon(
            onPressed: _busy ? null : _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          ),
        ],
      ),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : FutureBuilder<(List<QuotationRow>, List<StockItemRow>,
              List<InvoiceRow>)>(
              future: _loadAll(),
              builder: (BuildContext context,
                  AsyncSnapshot<
                          (List<QuotationRow>, List<StockItemRow>,
                              List<InvoiceRow>)>
                      snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final composed =
                    _compose(snap.data!.$1, snap.data!.$2, snap.data!.$3);
                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  children: <Widget>[
                    Text('Reports', style: AppTypography.pageTitle),
                    const SizedBox(height: AppSpacing.xs),
                    Text(composed.subtitle,
                        style: AppTypography.pageSubtitle),
                    const SizedBox(height: AppSpacing.lg),
                    for (final ReportBlock block in composed.blocks)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _blockCard(block),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(composed.currencyNote,
                        style: AppTypography.lightCardSubtitle,
                        textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.xl),
                    Text('QR labels', style: AppTypography.sectionTitle),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Pick an item to render its offline QR label.',
                      style: AppTypography.lightCardSubtitle,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _qrPicker(snap.data!.$2),
                  ],
                );
              },
            ),
    );
  }

  Widget _blockCard(ReportBlock block) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(block.title, style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            if (block.rows.isEmpty)
              Text('No rows for the current data.',
                  style: AppTypography.lightCardSubtitle)
            else
              for (final ReportRow row in block.rows)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                          row.cells.isEmpty ? '' : row.cells.first,
                          style: row.emphasised
                              ? AppTypography.lightCardTitle
                              : AppTypography.fieldValue,
                      ),
                      for (int c = 1; c < row.cells.length; c++)
                        Text(
                          row.cells[c],
                          style: row.emphasised
                              ? AppTypography.lightCardTitle
                              : AppTypography.detailValue,
                        ),
                    ],
                  ),
                ),
          ],
        ),
      );

  Widget _qrPicker(List<StockItemRow> stock) {
    if (stock.isEmpty) {
      return Text('No stock items yet.', style: AppTypography.lightCardSubtitle);
    }
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          for (final StockItemRow item in stock)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: ActionChip(
                avatar: const Icon(Icons.qr_code_2, size: 16),
                label: Text(item.name),
                onPressed: () => _qrLabel(item),
              ),
            ),
        ],
      ),
    );
  }
}
