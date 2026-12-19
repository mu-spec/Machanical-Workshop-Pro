/// m57 — Customers: local records with search, create, open, archive and
/// (only when nothing references them) delete. No cloud, no contact
/// scraping: every row here was typed by the user.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/customer_repository.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(CustomerRow customer) async {
    final CustomerRepository repo = ref.read(customerRepositoryProvider);
    final CustomerUsage usage = await repo.usage(customer.id);
    if (!mounted) return;
    if (usage.isReferenced) {
      // No dangling references: archive is the only honest option.
      final bool? archive = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Archive customer?'),
          content: Text(
            '"${customer.name}" is used by ${usage.projectCount} project(s), '
            '${usage.quotationCount} quotation(s) or '
            '${usage.invoiceCount} record(s). Those documents keep their '
            'customer — archive hides the row instead of breaking a link.',
          ),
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
      if (archive == true) {
        await repo.archive(customer.id);
      }
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete customer?'),
        content: Text(
          '"${customer.name}" is not linked to any project, quotation or '
          'record. Deleting removes the row permanently — this cannot be '
          'undone.',
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await repo.delete(customer.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Customer deleted.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } on CustomerInUseException {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'That customer gained a reference while the dialog was '
                  'open — archived instead would be safer. Nothing was '
                  'deleted.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String search = ref.watch(customerSearchProvider);
    final bool includeArchived = ref.watch(customerIncludeArchivedProvider);
    final AsyncValue<List<CustomerRow>> snapshot =
        ref.watch(customerListProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => context.pushNamed('customerNew'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add customer'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 0),
            child: TextField(
              controller: _search,
              onChanged: (String v) =>
                  ref.read(customerSearchProvider.notifier).state = v,
              decoration: InputDecoration(
                hintText: 'Search by name, business, phone or email',
                hintStyle: AppTypography.searchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: AppColors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.search),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
            child: Row(
              children: <Widget>[
                FilterChip(
                  label: const Text('Include archived'),
                  selected: includeArchived,
                  onSelected: (bool v) => ref
                      .read(customerIncludeArchivedProvider.notifier)
                      .state = v,
                ),
                const Spacer(),
                if ((snapshot.valueOrNull != null))
                  Text(
                    '${snapshot.valueOrNull!.length} shown',
                    style: AppTypography.projectMeta,
                  ),
              ],
            ),
          ),
          Expanded(
            child: snapshot.hasError
                ? Center(
                    child: Text(
                      'Customers could not be loaded.',
                      style: AppTypography.emptyBody,
                    ),
                  )
                : !(snapshot.valueOrNull != null)
                    ? const Center(child: CircularProgressIndicator())
                    : snapshot.valueOrNull!.isEmpty
                        ? Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.all(AppRadius.emptyState),
                              child: Text(
                                search.isEmpty
                                    ? 'No customers yet. Add the first one — '
                                        'name is the only required field.'
                                    : 'No customer matches "$search".',
                                style: AppTypography.emptyBody,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.gutter),
                            itemCount: snapshot.valueOrNull!.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: AppSpacing.cardGap),
                            itemBuilder: (BuildContext context, int i) {
                              final CustomerRow c = snapshot.valueOrNull![i];
                              final bool archived = c.archivedAt != null;
                              return Material(
                                color: AppColors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                                child: InkWell(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.card),
                                  onTap: () => context.pushNamed(
                                    'customerDetail',
                                    pathParameters: <String, String>{
                                      'id': c.id,
                                    },
                                  ),
                                  onLongPress: () => _confirmDelete(c),
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.lg),
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(c.name,
                                                  style:
                                                      AppTypography.lightCardTitle),
                                              if (c.businessName != null ||
                                                  c.phone != null)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: AppSpacing.xxs),
                                                  child: Text(
                                                    <String>[
                                                      if (c.businessName
                                                              ?.isNotEmpty ??
                                                          false)
                                                        c.businessName!,
                                                      if (c.phone?.isNotEmpty ??
                                                          false)
                                                        c.phone!,
                                                    ].join(' · '),
                                                    style: AppTypography
                                                        .cardSubtitle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (archived)
                                          Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                              horizontal:
                                                  AppSpacing.optionChipPadH,
                                              vertical:
                                                  AppSpacing.optionChipPadV,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.statusWarningBg,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppSpacing
                                                          .optionChipRadius),
                                            ),
                                            child: Text('ARCHIVED',
                                                style: AppTypography.statusChip
                                                    .copyWith(
                                                        color: AppColors
                                                            .statusWarningFg)),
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
}
