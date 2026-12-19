/// Global search — the destination.
///
/// Reference: V4 `Global search` review view. Its shape, preserved here:
/// a search pill at the top with a clear button, four filter segments
/// (All · Tools · Parts · Projects), and results grouped under category
/// headings. No redesign: the structure is the reference's, rendered in the
/// app's existing tokens.
///
/// **One implementation, two entry points.** The Home search pill opens this
/// screen pre-filled with what the user typed, so Home's pill and this
/// destination cannot disagree about how search behaves. See
/// `home_search_bar.dart` and `home_screen.dart`.
///
/// The `Parts` segment now searches the bundled Phase 02 catalogue: bounded
/// SQL LIKE over designation, description and family words (max 30 rows),
/// opening the part's detail screen. An empty query, an unmatched marking or
/// a failed seed each render their own honest state — nothing is invented and
/// tools are never relabelled as parts.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../machine_doctor/domain/knowledge_catalog.dart';
import '../../machine_doctor/domain/knowledge_types.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../home/domain/project.dart';
import '../../tools/domain/search_entries.dart';
import '../../fabrication/domain/search_entries.dart';
import '../domain/search_index.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({this.initialQuery = '', super.key});

  /// What the user had already typed on Home. Empty when opened from elsewhere.
  final String initialQuery;

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);

  /// Null is "All". The reference's four segments map onto this plus the three
  /// concrete categories.
  SearchCategory? _category;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _controller.clear();
      _category = null;
    });
  }

  void _open(SearchEntry entry) {
    // Named routes are pushed so Back returns to the search with the query
    // intact — the reference's flow says "return with original query".
    final String? name = entry.routeName;
    if (name != null) {
      context.pushNamed(
        name,
        pathParameters: entry.pathParameters,
      );
    } else {
      context.push(entry.route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Project>> projects =
        ref.watch(allProjectsForSearchProvider);
    // Phase 06: quotations, customers and stock are searched from their
    // live rows — real documents and records, never fabricated suggestions.
    final List<QuotationRow> quotes =
        ref.watch(quotationListProvider).valueOrNull ??
            const <QuotationRow>[];
    final List<CustomerRow> customers =
        ref.watch(customerListProvider).valueOrNull ??
            const <CustomerRow>[];
    final List<StockItemRow> stock =
        ref.watch(stockListProvider).valueOrNull ?? const <StockItemRow>[];
    // Phase 07: machines from their live rows; knowledge records are the
    // reviewed code registry (All segment only, Phase 06 pattern).
    final List<MachineRow> machines =
        ref.watch(machineListProvider).valueOrNull ?? const <MachineRow>[];
    final List<SearchableProject> searchable = projects.valueOrNull
            ?.map(
              (Project p) => SearchableProject(
                id: p.id,
                name: p.name,
                updatedAt: p.updatedAt,
              ),
            )
            .toList() ??
        const <SearchableProject>[];

    final String query = _controller.text;
    final SearchResults results = runSearch(
      // Phase 03: registry-derived calculator, formula and material
      // entries, contributed here because those registries are code.
      buildSearchIndex(
        searchable,
        extraEntries: <SearchEntry>[
          ...phase03SearchEntries(),
          ...phase04SearchEntries(),
          ...<SearchEntry>[
            for (final QuotationRow q in quotes)
              SearchEntry(
                category: SearchCategory.destinations,
                title: q.number ??
                    (q.title.isEmpty ? 'Untitled draft' : q.title),
                subtitle: 'Quotation · ${q.status}',
                keywords: <String>[
                  'quote', 'quotation', q.status, 'rev ${q.revision}',
                  if (q.sourceOutdated) 'source changed',
                ],
                route: '/quotes/${q.id}',
                routeName: 'quotePreview',
                pathParameters: <String, String>{'id': q.id},
              ),
            for (final CustomerRow c in customers)
              SearchEntry(
                category: SearchCategory.destinations,
                title: c.name,
                subtitle: c.businessName == null || c.businessName!.isEmpty
                    ? 'Customer'
                    : 'Customer · ${c.businessName}',
                keywords: <String>[
                  'customer', c.name,
                  if (c.phone != null) c.phone!,
                  if (c.email != null) c.email!,
                ],
                route: '/customers/${c.id}',
                routeName: 'customerDetail',
                pathParameters: <String, String>{'id': c.id},
              ),
            for (final StockItemRow item in stock)
              SearchEntry(
                category: SearchCategory.destinations,
                title: item.name,
                subtitle: 'Stock · ${item.quantity} ${item.unit}',
                keywords: <String>[
                  'stock', 'inventory', item.category, item.name,
                  if (item.supplier != null) item.supplier!,
                  if (item.binLocation != null) item.binLocation!,
                ],
                route: '/inventory/${item.id}',
                routeName: 'stockItem',
                pathParameters: <String, String>{'id': item.id},
              ),
            for (final MachineRow m in machines)
              SearchEntry(
                category: SearchCategory.destinations,
                title: m.name,
                subtitle: 'Machine · ${m.assetId}',
                keywords: <String>[
                  'machine', 'equipment', m.assetId, m.family,
                  if (m.model.isNotEmpty) m.model,
                  if (m.serialNumber.isNotEmpty) m.serialNumber,
                  if (m.location.isNotEmpty) m.location,
                ],
                route: '/tools/machine-doctor/machines/${m.id}',
                routeName: 'machineDetail',
                pathParameters: <String, String>{'id': m.id},
              ),
            for (final KnowledgeRecord r in kKnowledgeRecords)
              if (r.runnable)
                SearchEntry(
                  category: SearchCategory.destinations,
                  title: '${r.family.label} — ${r.symptomText}',
                  subtitle: 'Guidance · symptom check',
                  keywords: <String>[
                    'machine', 'doctor', 'diagnose', 'fault',
                    r.family.label, r.symptom.label, ...r.components,
                  ],
                  route: '/tools/machine-doctor/fault-tree',
                  routeName: 'faultTree',
                ),
          ],
        ],
      ),
      query: query,
      category: _category,
    );
    // Phase 02: genuine catalogue results (bounded SQL LIKE, 30 rows).
    // valueOrNull keeps a loading or failed parts query from blocking the
    // rest of search — projects, tools and destinations stay live either way.
    final List<SearchEntry> parts = ref
            .watch(partsSearchProvider(query))
            .valueOrNull ??
        const <SearchEntry>[];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(onBack: () => context.pop()),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.xs,
                AppSpacing.gutter,
                0,
              ),
              child: _SearchField(
                controller: _controller,
                onChanged: (_) => setState(() {}),
                onClear: _clear,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: _FilterSegments(
                selected: _category,
                onSelect: (SearchCategory? c) => setState(() => _category = c),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.xs,
                  AppSpacing.gutter,
                  AppSpacing.xxl,
                ),
                child: _Results(
                  query: query,
                  category: _category,
                  results: results,
                  parts: parts,
                  onOpen: _open,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back chevron + "Global search", matching the reference's bar.
class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.settingsHeaderHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.md,
          AppSpacing.gutter,
          AppSpacing.smm,
        ),
        child: Row(
          children: <Widget>[
            Semantics(
              button: true,
              label: 'Back',
              excludeSemantics: true,
              child: InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(AppRadius.thumbWell),
                child: const SizedBox(
                  width: AppSpacing.minTouchTarget,
                  height: AppSpacing.minTouchTarget,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 24,
                    color: AppColors.navy900,
                  ),
                ),
              ),
            ),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Global search', style: AppTypography.pageTitle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The search pill: one interactive surface, 48dp minimum, with a clear button
/// that appears only when there is something to clear.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    // The label goes on the TextField itself, not on a wrapper around the whole
    // pill: a wrapper merged the clear button into the field's own semantics
    // node, so a screen reader could not reach "Clear search" at all.
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      decoration: BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: AppSpacing.md),
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.ink500,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Semantics(
              label: 'Search parts, tools or projects',
              textField: true,
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: AppTypography.searchValue,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  hintText: 'Find a part, tool or calculation',
                  hintStyle: AppTypography.searchHint,
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Semantics(
              button: true,
              label: 'Clear search',
              excludeSemantics: true,
              child: InkWell(
                onTap: onClear,
                borderRadius: BorderRadius.circular(AppRadius.thumbWell),
                child: const SizedBox(
                  width: AppSpacing.minTouchTarget,
                  height: AppSpacing.minTouchTarget,
                  child: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.ink500,
                  ),
                ),
              ),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
    );
  }
}

/// The reference's four segments: All, Tools, Parts, Projects.
///
/// A horizontal row of chips that scrolls when text is large, so 200% text
/// pushes the row sideways rather than overflowing it.
class _FilterSegments extends StatelessWidget {
  const _FilterSegments({required this.selected, required this.onSelect});

  final SearchCategory? selected;
  final ValueChanged<SearchCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final List<(String, SearchCategory?)> segments =
        <(String, SearchCategory?)>[
      ('All', null),
      ('Tools', SearchCategory.tools),
      ('Parts', SearchCategory.parts),
      ('Projects', SearchCategory.projects),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final (String label, SearchCategory? value)
              in segments) ...<Widget>[
            _SegmentChip(
              label: label,
              selected: selected == value,
              onTap: () => onSelect(value),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          constraints:
              const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.blue600 : AppColors.surface100,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? AppColors.blue600 : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.segment.copyWith(
              color: selected ? AppColors.white : AppColors.ink700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.query,
    required this.category,
    required this.results,
    required this.parts,
    required this.onOpen,
  });

  final String query;
  final SearchCategory? category;
  final SearchResults results;
  final List<SearchEntry> parts;
  final ValueChanged<SearchEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final bool emptyQuery = query.trim().isEmpty;

    // ── Parts: real catalogue rows (Phase 02) with honest empty states ─────
    // Checked before "no results": "nothing in the catalogue matches" and
    // "your query matched nothing anywhere" are different statements.
    if (category == SearchCategory.parts) {
      if (emptyQuery) {
        return const _StateCard(
          icon: Icons.inventory_2_outlined,
          title: 'Search the parts catalogue',
          body: 'Type a designation or partial name — e.g. 6204, M6×1, '
              'G1/2, SPZ. Results come from the bundled, source-reviewed '
              'catalogue; families without verified records stay '
              'unavailable.',
        );
      }
      if (parts.isEmpty) {
        return const _StateCard(
          icon: Icons.search_off_rounded,
          title: 'No catalogue record matches',
          body: 'Nothing in the compiled catalogue matches this query. '
              'Check the marking, try the designation without the suffix, '
              'or search by dimensions from the identify screens.',
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              'PARTS (${parts.length})',
              style: AppTypography.fieldSectionLabel,
            ),
          ),
          for (final SearchEntry e in parts)
            _ResultRow(entry: e, onTap: () => onOpen(e)),
        ],
      );
    }

    // Choosing a category with an empty box is a browse, not an empty search:
    // the reference lists the group's items in that state, and showing a "type
    // something" hint while Projects is selected would look like the filter did
    // nothing.
    if (emptyQuery && category == null) {
      return const _StateCard(
        icon: Icons.search_rounded,
        title: 'Search your workshop',
        body: 'Find a saved project, a tool, a part, or a destination. Type '
            'above, or pick a category.',
      );
    }

    if (results.isEmpty && parts.isEmpty) {
      return const _StateCard(
        icon: Icons.search_off_rounded,
        title: 'No matching results',
        body: 'Try another term or change the filter.',
      );
    }

    final List<Widget> sections = <Widget>[];

    void addSection(String heading, List<SearchEntry> entries) {
      if (entries.isEmpty) return;
      sections.add(
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            heading.toUpperCase(),
            style: AppTypography.fieldSectionLabel,
          ),
        ),
      );
      for (final SearchEntry e in entries) {
        sections.add(
          _ResultRow(entry: e, onTap: () => onOpen(e)),
        );
      }
    }

    addSection('Parts', parts);
    addSection('Projects', results.projects);
    addSection('Tools', results.tools);
    addSection('Destinations', results.destinations);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.entry, required this.onTap});

  final SearchEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon = switch (entry.category) {
      SearchCategory.projects => Icons.folder_outlined,
      SearchCategory.parts => Icons.inventory_2_outlined,
      SearchCategory.tools => Icons.build_outlined,
      SearchCategory.destinations => Icons.explore_outlined,
    };

    return Semantics(
      button: true,
      label: '${entry.title}. ${entry.subtitle}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Material(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Container(
              constraints:
                  const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.border),
              ),
              child: MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                      Row(children: <Widget>[
                        Icon(icon, size: 20, color: AppColors.blue600),
                        const Spacer(),
                        const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.ink400),
                      ]),
                      const SizedBox(height: AppSpacing.xs),
                      Text(entry.title, style: AppTypography.projectTitle),
                      const SizedBox(height: 2),
                      Text(entry.subtitle, style: AppTypography.projectMeta.copyWith(color: AppColors.ink500)),
                    ])
                  : Row(
                children: <Widget>[
                  Icon(icon, size: 20, color: AppColors.blue600),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // ink tokens, not `cardTitle`/`cardSubtitle`: those two
                        // are white, for Home's task cards over artwork. On a
                        // white result row they were invisible.
                        Text(
                          entry.title,
                          style: AppTypography.projectTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.subtitle,
                          style: AppTypography.projectMeta.copyWith(
                            color: AppColors.ink500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.ink400,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The shared centred state — empty query, no results, or parts-unavailable.
class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 44, color: AppColors.ink400),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.sectionTitle,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppTypography.emptyBody,
          ),
        ],
      ),
    );
  }
}
