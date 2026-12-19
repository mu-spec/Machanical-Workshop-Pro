/// m53 entry: the quotation list — drafts, issued, accepted, rejected,
/// superseded — with status/revision/source-outdated visibility and the
/// create action (from the active project or standalone). Nothing here
/// mutates stock; a quote is a document, not an inventory event.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../home/domain/project.dart';
import '../domain/workshop_profile.dart';

class QuotationsScreen extends ConsumerStatefulWidget {
  const QuotationsScreen({super.key});

  @override
  ConsumerState<QuotationsScreen> createState() => _QuotationsScreenState();
}

class _QuotationsScreenState extends ConsumerState<QuotationsScreen> {
  static const List<String> _statuses = <String>[
    'all', 'draft', 'issued', 'accepted', 'rejected', 'superseded',
  ];

  String _status = 'all';
  bool _outdatedOnly = false;

  Future<void> _newQuotation() async {
    final AsyncValue<List<Project>> projects =
        ref.watch(projectListProvider);
    final List<Project> open = (projects.valueOrNull ?? <Project>[])
        .where((Project p) =>
            p.status != 'completed' && p.status != 'cancelled')
        .toList();
    if (!mounted) return;
    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: const Text('New quotation'),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'project'),
            child: const Text('From an active project…'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'standalone'),
            child: const Text('Standalone quotation…'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'project' && open.isNotEmpty) {
      final Project? pick = await showDialog<Project>(
        context: context,
        builder: (BuildContext ctx) => SimpleDialog(
          title: const Text('Choose project'),
          children: <Widget>[
            for (final Project p in open)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p),
                child: Text(
                    '${p.jobNumber != null ? '${p.jobNumber} · ' : ''}${p.name}'),
              ),
          ],
        ),
      );
      if (pick == null || !mounted) return;
      final QuotationRow draft =
          await ref.read(quotationRepositoryProvider).createDraft(
                projectId: pick.id,
                customerId: pick.customerId,
                currency: _defaultCurrency(),
              );
      if (!mounted) return;
      await context.pushNamed('quoteBuilder',
          pathParameters: <String, String>{'id': draft.id});
    } else if (choice == 'project') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active project yet — create one first, or start '
              'a standalone quotation.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      final QuotationRow draft =
          await ref.read(quotationRepositoryProvider).createDraft(
                currency: _defaultCurrency(),
              );
      if (!mounted) return;
      await context.pushNamed('quoteBuilder',
          pathParameters: <String, String>{'id': draft.id});
    }
  }

  String _defaultCurrency() {
    final WorkshopProfile? p = ref.watch(workshopProfileProvider).valueOrNull;
    return (p?.defaultCurrency.isNotEmpty ?? false)
        ? p!.defaultCurrency
        : 'USD';
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<QuotationRow>> snapshot =
        ref.watch(quotationListProvider);
    final List<QuotationRow> all = snapshot.valueOrNull ?? <QuotationRow>[];
    final List<QuotationRow> rows = all
        .where((QuotationRow q) =>
            (_status == 'all' || q.status == _status) &&
            (!_outdatedOnly || q.sourceOutdated))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Quotations'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: _newQuotation,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New quotation'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 56 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 20.0).toDouble(),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter, vertical: AppSpacing.smm),
              children: <Widget>[
                for (final String s in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: Text(s == 'all' ? 'All' : s),
                      selected: _status == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: FilterChip(
                    label: const Text('Source changed'),
                    selected: _outdatedOnly,
                    onSelected: (bool v) =>
                        setState(() => _outdatedOnly = v),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: snapshot.hasError
                ? Center(
                    child: Text('Quotations could not be loaded.',
                        style: AppTypography.emptyBody))
                : (snapshot.valueOrNull == null)
                    ? const Center(child: CircularProgressIndicator())
                    : rows.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppRadius.emptyState),
                              child: Text(
                                all.isEmpty
                                    ? 'No quotations yet. Start one from an '
                                        'active project or standalone.'
                                    : 'No quotation matches this filter.',
                                style: AppTypography.emptyBody,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.gutter),
                            itemCount: rows.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: AppSpacing.cardGap),
                            itemBuilder: (BuildContext context, int i) {
                              final QuotationRow q = rows[i];
                              return Material(
                                color: AppColors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                                child: InkWell(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.card),
                                  onTap: () => context.pushNamed(
                                    'quotePreview',
                                    pathParameters: <String, String>{
                                      'id': q.id,
                                    },
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.lg),
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                q.number ??
                                                    (q.title.isEmpty
                                                        ? 'Untitled draft'
                                                        : q.title),
                                                style: AppTypography.lightCardTitle,
                                              ),
                                              const SizedBox(
                                                  height: AppSpacing.xxs),
                                              Text(
                                                <String>[
                                                  q.status,
                                                  'rev ${q.revision}',
                                                  if (q.sourceOutdated)
                                                    'SOURCE CHANGED',
                                                  if (q.customerSnapshotJson != null)
                                                    _snapshotName(
                                                        q.customerSnapshotJson!),
                                                ].join(' · '),
                                                style:
                                                    AppTypography.lightCardSubtitle,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${q.totalMinor} ${q.currency}',
                                          style: AppTypography.detailValue,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        const Icon(Icons.chevron_right,
                                            size: 20,
                                            color: AppColors.ink400),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  String _snapshotName(String json) {
    try {
      final Object? v = jsonDecode(json);
      if (v is Map && v['name'] is String) return v['name'] as String;
    } on Object {
      return '';
    }
    return '';
  }
}
