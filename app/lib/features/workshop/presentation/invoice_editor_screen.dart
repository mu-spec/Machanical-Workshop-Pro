/// Invoice / receipt record editor (PRD §9): amounts, dates, status and
/// notes on an already-created record. "Paid" means the user recorded it
/// as paid — the app never touches a bank, sends an email or files tax.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../export/document_exporter.dart';
import '../export/document_layouts.dart';
import '../export/text_pdf.dart';
import 'quote_line_editor_screen.dart';

class InvoiceEditorScreen extends ConsumerStatefulWidget {
  const InvoiceEditorScreen({required this.invoiceId, super.key});

  final String invoiceId;

  @override
  ConsumerState<InvoiceEditorScreen> createState() =>
      _InvoiceEditorScreenState();
}

class _InvoiceEditorScreenState extends ConsumerState<InvoiceEditorScreen> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _paidDate = TextEditingController();

  DateTime? _issuedDate;
  DateTime? _dueDate;
  DateTime? _paidAt;
  String _status = 'recorded';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<InvoiceRow> rows = await ref
        .read(quotationRepositoryProvider)
        .watchInvoices()
        .first;
    final InvoiceRow? invoice = rows
        .where((InvoiceRow r) => r.id == widget.invoiceId)
        .firstOrNull;
    if (!mounted) return;
    if (invoice == null) {
      setState(() {
        _loading = false;
        _error = 'This record no longer exists.';
      });
      return;
    }
    _amount.text = minorToInput(invoice.amountMinor);
    _reference.text = invoice.reference;
    _notes.text = invoice.notes;
    _issuedDate = invoice.issuedDate;
    _dueDate = invoice.dueDate;
    _paidAt = invoice.paidDate;
    _paidDate.text = invoice.paidDate == null ? '' : _date(invoice.paidDate!);
    _status = invoice.status;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    _paidDate.dispose();
    super.dispose();
  }

  String _date(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(DateTime? current, void Function(DateTime) set) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) set(picked);
  }

  Future<void> _save() async {
    final int amount = parseToMinor(_amount.text);
    if (amount <= 0) {
      setState(() => _error = 'Amount must be greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(quotationRepositoryProvider).updateInvoice(
            widget.invoiceId,
            amountMinor: amount,
            issuedDate: _issuedDate,
            dueDate: _dueDate,
            paidDate: _paidAt,
            clearPaidDate: _paidAt == null,
            status: _status,
            reference: _reference.text,
            notes: _notes.text,
          );
      if (mounted) context.pop();
    } on Object {
      setState(() {
        _busy = false;
        _error = 'The record could not be saved. Nothing changed.';
      });
    }
  }

  Future<void> _exportPdf() async {
    final List<InvoiceRow> rows = await ref
        .read(quotationRepositoryProvider)
        .watchInvoices()
        .first;
    final InvoiceRow? invoice = rows
        .where((InvoiceRow r) => r.id == widget.invoiceId)
        .firstOrNull;
    if (invoice == null || !mounted) return;
    final QuotationRow? quote = invoice.quoteId == null
        ? null
        : await ref
            .read(quotationRepositoryProvider)
            .byId(invoice.quoteId!);
    final List<PdfTextPage> layout = layoutInvoicePdf(
      number: invoice.number,
      kindLabel: invoice.kind == 'receipt' ? 'Receipt' : 'Invoice',
      status: invoice.status,
      issuedDateText: _date(invoice.issuedDate),
      dueDateText: invoice.dueDate == null ? '—' : _date(invoice.dueDate!),
      workshopName: '',
      workshopLines: <String>[],
      customerTitle: invoice.customerId == null
          ? 'No customer'
          : _customerName(invoice.customerId!),
      customerLines: <String>[],
      projectLine: '',
      amountText: minorToInput(invoice.amountMinor),
      currency: invoice.currency,
      reference: invoice.reference,
      notes: invoice.notes,
      quoteNumber: quote?.number ?? '',
    );
    final Uint8List pdf = buildTextPdf(PdfTextDocument(
      pages: layout,
      title: invoice.number,
    ));
    final DocumentExportOutcome outcome = await const DocumentExporter()
        .saveBytes(
      bytes: pdf,
      suggestedName:
          DocumentExporter.safeFileName(invoice.number, 'pdf'),
      dialogTitle: 'Save record PDF',
    );
    if (!mounted) return;
    final String message;
    switch (outcome) {
      case DocumentExportOutcome.saved:
        message = 'PDF saved where you chose.';
      case DocumentExportOutcome.cancelled:
        message = 'Save cancelled — nothing was written.';
      case DocumentExportOutcome.failed:
        message = 'PDF could not be written there. Try another location.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _customerName(String id) {
    final List<CustomerRow> rows =
        ref.watch(customerListProvider).valueOrNull ?? <CustomerRow>[];
    for (final CustomerRow c in rows) {
      if (c.id == id) return c.name;
    }
    return 'Customer (archived)';
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _loading) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Record'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: Center(
            child: Text(_error!, style: AppTypography.emptyBody)),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Record'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          IconButton(
            tooltip: 'Save PDF',
            onPressed: _loading ? null : _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
          ),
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
                Text('Invoice / receipt record', style: AppTypography.pageTitle),
                const SizedBox(height: AppSpacing.md),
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
                _label('Amount'),
                TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _decoration('0.00'),
                ),
                const SizedBox(height: AppSpacing.md),
                _label('Status'),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String st in <String>[
                      'recorded', 'partial', 'paid',
                    ])
                      ChoiceChip(
                        label: Text(st),
                        selected: _status == st,
                        onSelected: (_) => setState(() => _status = st),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _dateRow('Issued date', _issuedDate,
                    () => _pickDate(_issuedDate, (DateTime d) {
                          setState(() => _issuedDate = d);
                        })),
                _dateRow('Due date', _dueDate,
                    () => _pickDate(_dueDate, (DateTime d) {
                          setState(() => _dueDate = d);
                        })),
                _dateRow('Paid date', _paidAt, () {
                  if (_paidAt == null) {
                    setState(() => _paidAt = DateTime.now());
                  } else {
                    setState(() => _paidAt = null);
                  }
                }),
                const SizedBox(height: AppSpacing.md),
                _label('Reference'),
                TextField(controller: _reference, decoration: _decoration('Optional')),
                const SizedBox(height: AppSpacing.md),
                _label('Notes'),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: _decoration('Optional context'),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    minimumSize: const Size.fromHeight(
                        AppSpacing.onboardingActionHeight),
                  ),
                  child: Text(_busy ? 'Saving…' : 'Save record'),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'A record only: it does not send an invoice, take a '
                  'payment, or file anything. "Paid" is what you recorded.',
                  style: AppTypography.lightCardSubtitle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  Widget _label(String t) => Text(t, style: AppTypography.fieldLabel);

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.searchHint,
        filled: true,
        fillColor: AppColors.white,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.search),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );

  Widget _dateRow(String label, DateTime? value, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.search),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.smm),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.search),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Text(label, style: AppTypography.fieldLabel),
            Row(children: <Widget>[
              Expanded(child: Text(value == null ? 'Not set' : _date(value), style: AppTypography.fieldValue)),
              const Icon(Icons.calendar_today, size: 14, color: AppColors.ink400),
            ]),
          ]),
        ),
      ),
    );
  }
}
