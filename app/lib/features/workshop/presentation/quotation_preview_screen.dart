/// m54 — quotation preview: the same document model the PDF is built
/// from, so what is on screen is what is exported. Status actions (issue,
/// revise, accept, reject, supersede) act on real repository transitions;
/// share writes a PDF to the cache first (no fake share). Stock is never
/// touched from here.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/quotation_repository.dart';
import '../../home/domain/project.dart';
import '../export/document_exporter.dart';
import '../export/document_layouts.dart';
import '../export/text_pdf.dart';
import '../export/quotation_document.dart';

class QuotationPreviewScreen extends ConsumerWidget {
  const QuotationPreviewScreen({required this.quotationId, super.key});

  final String quotationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<QuotationRow>> snap =
        ref.watch(quotationListProvider);
    final QuotationRow? quote = snap.valueOrNull
        ?.where((QuotationRow q) => q.id == quotationId)
        .firstOrNull;
    final AsyncValue<List<QuoteLineRow>> linesSnap =
        ref.watch(quotationLinesProvider(quotationId));

    if (snap.hasError) {
      return _shell(
        context,
        title: 'Quotation',
        body: Center(
          child: Text('Quotation could not be loaded.',
              style: AppTypography.emptyBody),
        ),
      );
    }
    if ((snap.valueOrNull == null) || quote == null || (linesSnap.valueOrNull == null)) {
      return _shell(
        context,
        title: 'Quotation',
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final QuotationDocument doc = QuotationDocument.fromRows(
      quote: quote,
      lines: linesSnap.valueOrNull!,
      liveCustomer: _findCustomer(ref, quote.customerId),
      liveProfile: ref.watch(workshopProfileProvider).valueOrNull,
      liveProject: _findProject(ref, quote.projectId),
    );

    return _shell(
      context,
      title: 'Quotation preview',
      actions: <Widget>[
        IconButton(
          tooltip: 'Share PDF',
          onPressed: () => _sharePdf(context, doc),
          icon: const Icon(Icons.ios_share, size: 20),
        ),
        IconButton(
          tooltip: 'Save PDF',
          onPressed: () => _savePdf(context, doc),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: <Widget>[
          _statusCard(context, ref, quote, linesSnap.valueOrNull!),
          const SizedBox(height: AppSpacing.md),
          _documentCard(doc),
          const SizedBox(height: AppSpacing.md),
          _totalsCard(doc),
          if (quote.status != 'draft') ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _invoiceCard(context, ref, quote),
          ],
        ],
      ),
    );
  }

  Scaffold _shell(
    BuildContext context, {
    required String title,
    required Widget body,
    List<Widget>? actions,
  }) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: actions,
      ),
      body: body,
    );
  }

  CustomerRow? _findCustomer(WidgetRef ref, String? id) {
    if (id == null || id.isEmpty) return null;
    final List<CustomerRow> rows =
        ref.watch(customerListProvider).valueOrNull ?? <CustomerRow>[];
    for (final CustomerRow r in rows) {
      if (r.id == id) return r;
    }
    return null;
  }

  Project? _findProject(WidgetRef ref, String? id) {
    if (id == null || id.isEmpty) return null;
    final List<Project> rows =
        ref.watch(projectListProvider).valueOrNull ?? <Project>[];
    for (final Project p in rows) {
      if (p.id == id) return p;
    }
    return null;
  }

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

  Widget _statusCard(BuildContext context, WidgetRef ref, QuotationRow q,
      List<QuoteLineRow> lines) {
    final Color chipBg;
    final Color chipFg;
    switch (q.status) {
      case 'draft':
        chipBg = AppColors.statusInfoBg;
        chipFg = AppColors.statusInfoFg;
      case 'accepted':
        chipBg = AppColors.statusSuccessBg;
        chipFg = AppColors.statusSuccessFg;
      case 'rejected':
      case 'superseded':
        chipBg = AppColors.dangerBg;
        chipFg = AppColors.dangerLine;
      default:
        chipBg = AppColors.statusWarningBg;
        chipFg = AppColors.statusWarningFg;
    }
    return _card(<Widget>[
      Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.optionChipPadH,
                vertical: AppSpacing.optionChipPadV),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
            ),
            child: Text(q.status.toUpperCase(),
                style: AppTypography.statusChip.copyWith(color: chipFg)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text('revision ${q.revision}', style: AppTypography.lightCardSubtitle),
          const Spacer(),
          if (q.number != null)
            Text(q.number!, style: AppTypography.detailValue),
        ],
      ),
      if (q.sourceOutdated) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Text(
          'SOURCE CHANGED — the project has been updated since this '
          'quotation was built from it. This is recorded here; nothing '
          'was applied automatically. Start a new revision to work from '
          'the current sources.',
          style: AppTypography.cardSubtitle.copyWith(color: AppColors.danger),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          if (q.status == 'draft') ...<Widget>[
            FilledButton.icon(
              onPressed:
                  lines.isEmpty ? null : () => _issue(context, ref, q),
              icon: const Icon(Icons.verified_outlined, size: 18),
              label: const Text('Issue quotation'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.pushNamed('quoteLineEditor',
                  pathParameters: <String, String>{'id': q.id}),
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit lines'),
            ),
          ],
          if (q.status == 'issued') ...<Widget>[
            FilledButton.icon(
              onPressed: () => _transition(context, ref, q, 'accepted'),
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Mark accepted'),
            ),
            OutlinedButton.icon(
              onPressed: () => _transition(context, ref, q, 'rejected'),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Mark rejected'),
            ),
          ],
          if (q.status == 'accepted')
            FilledButton.icon(
              onPressed: () => _transition(context, ref, q, 'superseded'),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Supersede'),
            ),
          if (q.status != 'draft' && q.status != 'superseded')
            OutlinedButton.icon(
              onPressed: () => _revise(context, ref, q),
              icon: const Icon(Icons.content_copy, size: 18),
              label: const Text('New revision'),
            ),
          if (q.status == 'superseded' || q.status == 'rejected')
            OutlinedButton.icon(
              onPressed: () => _duplicate(context, ref, q),
              icon: const Icon(Icons.copy_all, size: 18),
              label: const Text('Copy as draft'),
            ),
        ],
      ),
    ]);
  }

  Future<void> _issue(
      BuildContext context, WidgetRef ref, QuotationRow q) async {
    try {
      await ref.read(quotationRepositoryProvider).issue(q.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quotation issued — number and snapshots frozen.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on QuotationImmutableException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _transition(
      BuildContext context, WidgetRef ref, QuotationRow q, String target) async {
    try {
      await ref.read(quotationRepositoryProvider).transition(q.id, target);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Marked $target.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on QuotationImmutableException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _revise(
      BuildContext context, WidgetRef ref, QuotationRow q) async {
    final QuotationRow? next =
        await ref.read(quotationRepositoryProvider).revise(q.id);
    if (context.mounted && next != null) {
      context.pushReplacementNamed('quoteBuilder',
          pathParameters: <String, String>{'id': next.id});
    }
  }

  Future<void> _duplicate(
      BuildContext context, WidgetRef ref, QuotationRow q) async {
    final QuotationRow next =
        await ref.read(quotationRepositoryProvider).duplicateDraft(q.id);
    if (context.mounted) {
      context.pushReplacementNamed('quoteBuilder',
          pathParameters: <String, String>{'id': next.id});
    }
  }

  Widget _documentCard(QuotationDocument doc) {
    return _card(<Widget>[
      Text(doc.title, style: AppTypography.lightCardTitle),
      const SizedBox(height: AppSpacing.xs),
      Text('${doc.numberLine} · ${doc.revisionText} · ${doc.status}',
          style: AppTypography.lightCardSubtitle),
      const SizedBox(height: AppSpacing.md),
      const Divider(color: AppColors.border),
      const SizedBox(height: AppSpacing.sm),
      Text('Bill to', style: AppTypography.fieldLabel),
      const SizedBox(height: AppSpacing.xs),
      Text(doc.customerTitle, style: AppTypography.fieldValue),
      for (final String line in doc.customerLines)
        Text(line, style: AppTypography.lightCardSubtitle),
      const SizedBox(height: AppSpacing.md),
      Text('From', style: AppTypography.fieldLabel),
      const SizedBox(height: AppSpacing.xs),
      for (final String line in doc.workshopLines)
        Text(line, style: AppTypography.lightCardSubtitle),
      if (doc.projectLine.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.md),
        Text('Project', style: AppTypography.fieldLabel),
        Text(doc.projectLine, style: AppTypography.fieldValue),
      ],
      const SizedBox(height: AppSpacing.md),
      const Divider(color: AppColors.border),
      const SizedBox(height: AppSpacing.sm),
      for (final QuotationLineView line in doc.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${line.quantityText} ${line.unit} × ${line.unitPriceText}'
                ' = ${line.amountText}'
                '${line.discountText == '—' ? '' : ' (−${line.discountText})'}',
                style: AppTypography.fieldValue,
              ),
              Text('${line.kindLabel} · ${line.description}',
                  style: AppTypography.lightCardSubtitle),
            ],
          ),
        ),
    ]);
  }

  Widget _totalsCard(QuotationDocument doc) {
    final QuotationTotalsView t = doc.totals;
    Widget row(String label, String value, {bool bold = false}) => Padding(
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
    return _card(<Widget>[
      Text('Totals', style: AppTypography.sectionTitle),
      const SizedBox(height: AppSpacing.sm),
      row('Subtotal', '${t.currency} ${t.subtotalText}'),
      if (t.discountText != '—')
        row('Discount', '- ${t.currency} ${t.discountText}'),
      if (t.taxText != '—') row('Tax', '${t.currency} ${t.taxText}'),
      if (t.overheadText != '—')
        row('Overhead', '${t.currency} ${t.overheadText}'),
      const Divider(color: AppColors.border),
      row('Total', '${t.currency} ${t.totalText}', bold: true),
      if (t.hasMarkup) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Cost analysis (estimates): cost ${t.currency} ${t.costText}, '
          'markup ${t.markupText}, margin ${t.marginText} — cost figures '
          'are estimated from entered line costs, not verified '
          'accounting.',
          style: AppTypography.lightCardSubtitle,
        ),
      ],
    ]);
  }

  Widget _invoiceCard(BuildContext context, WidgetRef ref, QuotationRow q) {
    return _card(<Widget>[
      Text('Invoice / receipt record', style: AppTypography.sectionTitle),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'A record copies this quotation\'s number, customer, amount and '
        'status. It never sends anything or takes a payment.',
        style: AppTypography.lightCardSubtitle,
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        children: <Widget>[
          FilledButton.icon(
            onPressed: () => _createFromQuote(context, ref, q, 'invoice'),
            icon: const Icon(Icons.receipt_long, size: 18),
            label: const Text('Create invoice record'),
          ),
          OutlinedButton.icon(
            onPressed: () => _createFromQuote(context, ref, q, 'receipt'),
            icon: const Icon(Icons.receipt, size: 18),
            label: const Text('Create receipt record'),
          ),
        ],
      ),
    ]);
  }

  Future<void> _createFromQuote(
      BuildContext context, WidgetRef ref, QuotationRow q, String kind) async {
    try {
      final InvoiceRow invoice = await ref
          .read(quotationRepositoryProvider)
          .createFromQuote(
            quoteId: q.id,
            kind: kind,
            issuedDate: DateTime.now(),
          );
      if (context.mounted) {
        context.pushNamed('invoiceEditor',
            pathParameters: <String, String>{'id': invoice.id});
      }
    } on QuotationImmutableException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  String _fileBase(QuotationDocument doc) {
    final String number = doc.numberLine;
    if (number == 'Not issued yet' || number.isEmpty) return 'quotation';
    return number;
  }

  Future<void> _savePdf(BuildContext context, QuotationDocument doc) async {
    final Uint8List bytes = buildTextPdf(PdfTextDocument(
      pages: layoutQuotationPdf(doc),
      title: doc.title,
    ));
    final DocumentExportOutcome outcome = await const DocumentExporter()
        .saveBytes(
      bytes: bytes,
      suggestedName: DocumentExporter.safeFileName(_fileBase(doc), 'pdf'),
      dialogTitle: 'Save quotation PDF',
    );
    if (!context.mounted) return;
    _reportExport(context, outcome, 'PDF');
  }

  Future<void> _sharePdf(BuildContext context, QuotationDocument doc) async {
    try {
      final Uint8List bytes = buildTextPdf(PdfTextDocument(
        pages: layoutQuotationPdf(doc),
        title: doc.title,
      ));
      final Directory dir = await getTemporaryDirectory();
      final String path =
          '${dir.path}/${DocumentExporter.safeFileName(_fileBase(doc), 'pdf')}';
      final File file = File(path);
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(
        files: <XFile>[XFile(path)],
        text: 'Quotation ${_fileBase(doc)}',
      ));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Share sheet opened — the app did not send '
                'anything itself.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The PDF could not be prepared for sharing.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _reportExport(
      BuildContext context, DocumentExportOutcome outcome, String what) {
    final String message;
    switch (outcome) {
      case DocumentExportOutcome.saved:
        message = '$what saved where you chose.';
      case DocumentExportOutcome.cancelled:
        message = 'Save cancelled — nothing was written.';
      case DocumentExportOutcome.failed:
        message = '$what could not be written there. Try another location.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}
