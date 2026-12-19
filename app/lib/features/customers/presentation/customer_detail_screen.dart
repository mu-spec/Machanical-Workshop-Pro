/// Customer detail (m57): contact block, the projects that name this
/// customer, and their quotation / record history — real rows, newest
/// first, with honest empty states. Edit and archive/delete live here too.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({required this.customerId, super.key});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CustomerRow>> customers =
        ref.watch(customerListProvider);
    final CustomerRow? customer = customers.valueOrNull?.where(
        (CustomerRow r) => r.id == customerId).firstOrNull;

    if (customers.hasError) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Customer'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: Center(
          child: Text('Customer could not be loaded.',
              style: AppTypography.emptyBody),
        ),
      );
    }
    if ((customers.valueOrNull != null) && customer == null) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Customer'),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy900,
          elevation: 0.5,
        ),
        body: Center(
          child: Text('This customer no longer exists.',
              style: AppTypography.emptyBody),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(customer?.name ?? 'Customer'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          if (customer != null)
            TextButton.icon(
              onPressed: () => context.pushNamed(
                'customerEdit',
                pathParameters: <String, String>{'id': customerId},
              ),
              icon: const Icon(Icons.edit, size: 16),
              label: const Text('Edit'),
            ),
        ],
      ),
      body: customer == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: <Widget>[
                _contactCard(customer),
                const SizedBox(height: AppSpacing.md),
                _projectsSection(context, ref, customer),
                const SizedBox(height: AppSpacing.md),
                _quotesSection(context, ref, customer),
                const SizedBox(height: AppSpacing.md),
                _recordsSection(ref, customer),
                const SizedBox(height: AppSpacing.xl),
                if (customer.archivedAt == null)
                  OutlinedButton.icon(
                    onPressed: () => _archive(context, ref, customer),
                    icon: const Icon(Icons.archive_outlined, size: 18),
                    label: const Text('Archive customer'),
                  ),
                if (customer.archivedAt != null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(customerRepositoryProvider)
                          .unarchive(customerId);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Customer restored.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.unarchive_outlined, size: 18),
                    label: const Text('Restore from archive'),
                  ),
              ],
            ),
    );
  }

  Future<void> _archive(
      BuildContext context, WidgetRef ref, CustomerRow customer) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Archive customer?'),
        content: Text(
            '"${customer.name}" will be hidden from the list. Projects, '
            'quotations and records keep their link — nothing is broken.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Archive')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(customerRepositoryProvider).archive(customerId);
      if (context.mounted) context.pop();
    }
  }

  Widget _card(List<Widget> children) {
    return Container(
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
  }

  Widget _contactCard(CustomerRow c) {
    final List<({String label, String value})> rows = <({String label, String value})>[
      if (c.businessName != null) (label: 'Business', value: c.businessName!),
      if (c.phone != null) (label: 'Contact', value: c.phone!),
      if (c.email != null) (label: 'Email', value: c.email!),
      if (c.address != null) (label: 'Address', value: c.address!),
    ];
    return _card(<Widget>[
      Text(c.name, style: AppTypography.lightCardTitle),
      const SizedBox(height: AppSpacing.sm),
      if (rows.isEmpty)
        Text('No contact details entered.', style: AppTypography.lightCardSubtitle)
      else
        for (final ({String label, String value}) r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 84,
                  child: Text(r.label,
                      style: AppTypography.detailLabel.copyWith(
                          color: AppColors.ink500)),
                ),
                Expanded(child: Text(r.value, style: AppTypography.detailValue)),
              ],
            ),
          ),
      if (c.notes.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        const Divider(color: AppColors.border),
        const SizedBox(height: AppSpacing.sm),
        Text('Notes', style: AppTypography.fieldLabel),
        const SizedBox(height: AppSpacing.xs),
        Text(c.notes, style: AppTypography.lightCardSubtitle),
      ],
      if (c.archivedAt != null) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Text('Archived — still referenced by history above.',
            style: AppTypography.lightCardSubtitle),
      ],
    ]);
  }

  Widget _projectsSection(
      BuildContext context, WidgetRef ref, CustomerRow c) {
    return StreamBuilder<List<ProjectRow>>(
      stream: ref.watch(appDatabaseProvider).watchProjectList(
            search: '',
            now: DateTime.now(),
          ),
      builder:
          (BuildContext context, AsyncSnapshot<List<ProjectRow>> snap) {
        final List<ProjectRow> mine = (snap.data ?? <ProjectRow>[])
            .where((ProjectRow p) => p.customerId == c.id)
            .toList();
        return _card(<Widget>[
          Text('Projects', style: AppTypography.sectionTitle),
          const SizedBox(height: AppSpacing.sm),
          if (!snap.hasData)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: CircularProgressIndicator(),
            )
          else if (mine.isEmpty)
            Text('No live projects name this customer yet.',
                style: AppTypography.lightCardSubtitle)
          else
            for (final ProjectRow p in mine)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(p.name, style: AppTypography.fieldValue),
                subtitle: Text(
                  <String>[
                    if (p.jobNumber != null) p.jobNumber!,
                    p.status,
                  ].join(' · '),
                  style: AppTypography.lightCardSubtitle,
                ),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.pushNamed(
                  'projectDetail',
                  pathParameters: <String, String>{'id': p.id},
                ),
              ),
        ]);
      },
    );
  }

  Widget _quotesSection(BuildContext context, WidgetRef ref, CustomerRow c) {
    return StreamBuilder<List<QuotationRow>>(
      stream: ref.watch(quotationRepositoryProvider).watchList(
            customerId: c.id,
          ),
      builder: (BuildContext context, AsyncSnapshot<List<QuotationRow>> snap) {
        final List<QuotationRow> quotes = snap.data ?? <QuotationRow>[];
        return _card(<Widget>[
          Text('Quotation history', style: AppTypography.sectionTitle),
          const SizedBox(height: AppSpacing.sm),
          if (!snap.hasData)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: CircularProgressIndicator(),
            )
          else if (quotes.isEmpty)
            Text('No quotations for this customer yet.',
                style: AppTypography.lightCardSubtitle)
          else
            for (final QuotationRow q in quotes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  q.number ?? 'Draft — ${q.title.isEmpty ? 'Untitled' : q.title}',
                  style: AppTypography.fieldValue,
                ),
                subtitle: Text(
                  '${q.status} · rev ${q.revision}',
                  style: AppTypography.lightCardSubtitle,
                ),
                trailing: Text(
                  '${q.totalMinor} ${q.currency}',
                  style: AppTypography.fieldValue,
                ),
                onTap: () => context.pushNamed(
                  'quotePreview',
                  pathParameters: <String, String>{'id': q.id},
                ),
              ),
        ]);
      },
    );
  }

  Widget _recordsSection(WidgetRef ref, CustomerRow c) {
    return StreamBuilder<List<InvoiceRow>>(
      stream:
          ref.watch(quotationRepositoryProvider).watchInvoices(),
      builder: (BuildContext context, AsyncSnapshot<List<InvoiceRow>> snap) {
        final List<InvoiceRow> records = (snap.data ?? <InvoiceRow>[])
            .where((InvoiceRow v) => v.customerId == c.id)
            .toList();
        return _card(<Widget>[
          Text('Invoice & receipt records', style: AppTypography.sectionTitle),
          const SizedBox(height: AppSpacing.sm),
          if (!snap.hasData)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: CircularProgressIndicator(),
            )
          else if (records.isEmpty)
            Text('No records reference this customer.',
                style: AppTypography.lightCardSubtitle)
          else
            for (final InvoiceRow v in records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('${v.number} · ${v.kind}',
                    style: AppTypography.fieldValue),
                subtitle: Text(v.status, style: AppTypography.lightCardSubtitle),
                trailing: Text('${v.amountMinor} ${v.currency}',
                    style: AppTypography.fieldValue),
              ),
        ]);
      },
    );
  }
}
