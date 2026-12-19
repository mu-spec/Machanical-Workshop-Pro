/// Library — foundation plus the Phase 02 catalogue surfaces.
///
/// Reference: V4 `Library` review view. The reference shows three category rows
/// (Mechanical parts, Materials, 3D models) plus a "Saved references" row, each
/// with existing mechanical artwork and a chevron. That structure is preserved.
///
/// **Phase 02 made two rows real:**
///
///  * *Mechanical parts* opens the shared Identify system (scope notes state
///    exactly which families are compiled in the loaded bundle);
///  * *Saved references* lists the user's saved candidates with their
///    catalogue-version snapshots, notes and removal — genuine user data.
///
/// *Materials* and *3D models* remain honest empty states (Phases 03/08):
/// there is still no validated data for them, and example entries would be
/// invented. No fabricated counts or placeholder cards anywhere.
///
/// Artwork reused: the existing tool/product renders already in
/// `assets/images/` and `assets/images/tools/` — a bearing image for Mechanical
/// parts, the materials render for Materials, the exploded assembly for 3D
/// models. No new artwork is generated.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../library3d/presentation/model_library_screen.dart';
import '../../studio/presentation/studio_hub_screen.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../../identify/application/saved_parts.dart' show PartSnapshot;

/// One Library category.
///
/// [asset] is a bundled artwork already in the repository. [availability] states
/// plainly what is or is not there — rendered on the row and repeated on the
/// category's own destination so the two can never disagree.
class LibraryCategory {
  const LibraryCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.availability,
    required this.asset,
    required this.route,
  });

  final String id;
  final String title;
  final String subtitle;
  final String availability;
  final String asset;
  final String route;
}

/// The four approved categories, in the reference's order.
const List<LibraryCategory> kLibraryCategories = <LibraryCategory>[
  LibraryCategory(
    id: 'parts',
    title: 'Mechanical parts',
    subtitle: 'Bearings, fasteners, seals and more',
    availability: 'The identify system opens with the loaded catalogue.',
    asset: 'assets/images/tools/part-identifier.webp',
    route: AppRoutes.identify,
  ),
  LibraryCategory(
    id: 'materials',
    title: 'Materials',
    subtitle: 'Properties, grades and sizes',
    availability: 'Material data arrives in Phase 03.',
    asset: 'assets/images/tools/materials-library.webp',
    route: '/library/materials',
  ),
  LibraryCategory(
    id: 'models',
    title: '3D models',
    subtitle: 'Explore mechanical components in 3D',
    availability: 'Browse licensed verified-scale models and your imports.',
    asset: 'assets/images/tools/exploded-assembly.webp',
    route: '/library/models',
  ),
  LibraryCategory(
    id: 'studio',
    title: 'Design Studio',
    subtitle: 'Assemblies, motion simulation and BOM',
    availability: 'Build and simulate mechanical assemblies with honest, '
        'ideal kinematics.',
    asset: 'assets/images/tools/exploded-assembly.webp',
    route: AppRoutes.designStudio,
  ),
  LibraryCategory(
    id: 'saved',
    title: 'Saved references',
    subtitle: 'Records you have bookmarked',
    availability: 'Your saved part references live here.',
    asset: 'assets/images/tools/engineering-calculator.webp',
    route: '/library/saved',
  ),
];

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // No Scaffold of its own: this is a ShellRoute destination, and the shell
    // owns the background, the status-bar inset and the bottom navigation. A
    // second Scaffold here would draw a second nav bar.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.lg,
            AppSpacing.gutter,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Library', style: AppTypography.pageTitle),
              SizedBox(height: AppSpacing.xs),
              Text(
                'Mechanical references and material data.',
                style: AppTypography.pageSubtitle,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final LibraryCategory c in kLibraryCategories) ...<Widget>[
                  _CategoryRow(category: c),
                  const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.sm),
                const _Notice(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category});

  final LibraryCategory category;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${category.title}. ${category.subtitle}. ${category.availability}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: () => context.pushNamed(
            'libraryCategory',
            pathParameters: <String, String>{'id': category.id},
          ),
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: MediaQuery.textScalerOf(context).scale(1) > 1.3
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    Row(children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.settingsIconTileRadius),
                        child: SizedBox(width: 52, height: 52, child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Image.asset(category.asset, fit: BoxFit.contain, semanticLabel: ''),
                        )),
                      ),
                      const Spacer(),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.ink400),
                    ]),
                    const SizedBox(height: AppSpacing.sm),
                    Text(category.title, style: AppTypography.projectTitle),
                    const SizedBox(height: 2),
                    Text(category.subtitle, style: AppTypography.projectMeta.copyWith(color: AppColors.ink500)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(category.availability, style: AppTypography.fieldError.copyWith(
                        color: AppColors.ink500, fontWeight: FontWeight.w600)),
                  ])
                : Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(AppSpacing.settingsIconTileRadius),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    // Optical containment: the approved renders fill their
                    // square frames edge to edge, so full-tile `cover` jammed
                    // the subject against the rounded clip. The tile footprint
                    // — and with it the row's layout — is unchanged; the
                    // artwork is contained and centred at the same 40dp
                    // optical size Settings' icon tiles use.
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Image.asset(
                        category.asset,
                        fit: BoxFit.contain,
                        semanticLabel: '',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // ink tokens: `cardTitle`/`cardSubtitle` are white, for
                      // Home's task cards over artwork. On this white card they
                      // were invisible.
                      Text(category.title, style: AppTypography.projectTitle),
                      const SizedBox(height: 2),
                      Text(
                        category.subtitle,
                        style: AppTypography.projectMeta.copyWith(
                          color: AppColors.ink500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        category.availability,
                        style: AppTypography.fieldError.copyWith(
                          color: AppColors.ink500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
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
    );
  }
}

/// The Library's one honest statement about its own state.
class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.ink500,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'The Library holds reference material once validated catalogue '
              'data exists. Nothing is shown here until it is real.',
              style:
                  AppTypography.projectMeta.copyWith(color: AppColors.ink600),
            ),
          ),
        ],
      ),
    );
  }
}

/// The category destination: what will be here, and what is not.
class LibraryCategoryScreen extends StatelessWidget {
  const LibraryCategoryScreen({required this.categoryId, super.key});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final LibraryCategory? category = kLibraryCategories
        .where((LibraryCategory c) => c.id == categoryId)
        .firstOrNull;

    // Pushed on top of the shell, so it draws its own Scaffold and header.
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ConstrainedBox(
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
                      onTap: () => context.pop(),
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
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        category?.title ?? 'Library',
                        style: AppTypography.pageTitle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.xs,
                AppSpacing.gutter,
                AppSpacing.xxl,
              ),
              child: category == null
                  ? const _NotACategory()
                  : _CategoryBody(category: category),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBody extends StatelessWidget {
  const _CategoryBody({required this.category});

  final LibraryCategory category;

  @override
  Widget build(BuildContext context) {
    // Phase 02 rows are real screens; the other categories keep the honest
    // "not available yet" body below.
    if (category.id == 'parts') return const _PartsCategoryBody();
    if (category.id == 'saved') return const _SavedReferencesBody();
    // Phase 08: the 3D model library is a real destination.
    if (category.id == 'models') return const ModelLibraryScreen();
    // Phase 09: the Design Studio workspace is a real destination.
    if (category.id == 'studio') return const DesignStudioHubScreen();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.asset(
            category.asset,
            height: 160,
            // `contain`, not `cover`: the sources are square, so `cover`
            // scaled them to the full banner width and showed only a middle
            // slice — the artwork came out roughly twice life-size and cut off
            // top and bottom. `contain` shows the whole approved render,
            // centred, in the same box; the screen layout is untouched.
            fit: BoxFit.contain,
            alignment: Alignment.center,
            semanticLabel: '',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(category.title, style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.sm),
        Text(category.subtitle, style: AppTypography.pageSubtitle),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface100,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.hourglass_empty_rounded,
                    size: 18,
                    color: AppColors.ink500,
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Not available yet',
                      style: AppTypography.projectTitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${category.availability} Until then this screen stays empty: '
                'there is no validated data to show, and example entries would be '
                'invented.',
                style:
                    AppTypography.projectMeta.copyWith(color: AppColors.ink600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NotACategory extends StatelessWidget {
  const _NotACategory();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.search_off_rounded,
            size: 44,
            color: AppColors.ink400,
          ),
          SizedBox(height: AppSpacing.md),
          Text(
            'Nothing here',
            textAlign: TextAlign.center,
            style: AppTypography.sectionTitle,
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            'This Library category does not exist.',
            textAlign: TextAlign.center,
            style: AppTypography.emptyBody,
          ),
        ],
      ),
    );
  }
}

// ── Phase 02: Mechanical parts → the Identify system ─────────────────────────

class _PartsCategoryBody extends ConsumerWidget {
  const _PartsCategoryBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.asset(
            'assets/images/tools/part-identifier.webp',
            height: 160,
            fit: BoxFit.contain,
            semanticLabel: '',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Mechanical parts', style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Identify bearings, fasteners, seals, belts and fittings against '
          'the bundled, source-reviewed catalogue.',
          style: AppTypography.pageSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface100,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: seed.when(
            loading: () => Text(
              'Checking the catalogue…',
              style:
                  AppTypography.projectMeta.copyWith(color: AppColors.ink600),
            ),
            error: (Object e, StackTrace _) => Text(
              'Catalogue unavailable ($e).',
              style:
                  AppTypography.projectMeta.copyWith(color: AppColors.ink600),
            ),
            data: (CatalogImportOutcome outcome) {
              if (!outcome.isSuccess) {
                return Text(
                  'Catalogue not loaded: ${outcome.error ?? 'unknown error'} '
                  '— identification stays unavailable rather than guessing.',
                  style: AppTypography.projectMeta
                      .copyWith(color: AppColors.ink600),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final MapEntry<PartFamily, int> e
                      in outcome.recordCounts.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${e.key.storageValue[0].toUpperCase()}'
                        '${e.key.storageValue.substring(1)}: '
                        '${e.value} record${e.value == 1 ? '' : 's'} '
                        'compiled',
                        style: AppTypography.projectMeta
                            .copyWith(color: AppColors.ink600),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Deep-groove, cylindrical and needle families are '
                    'covered; angular-contact, tapered, spherical-roller and '
                    'thrust bearings stay unavailable until their own '
                    'verified records exist.',
                    style: AppTypography.projectMeta
                        .copyWith(color: AppColors.ink500, fontSize: 12.5),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          onPressed: () => context.push(AppRoutes.identify),
          icon: const Icon(Icons.search_rounded, size: 18),
          label: const Text('Open Mechanical Parts Finder'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue600,
            foregroundColor: AppColors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Phase 02: Saved references ───────────────────────────────────────────────

class _SavedReferencesBody extends ConsumerStatefulWidget {
  const _SavedReferencesBody();

  @override
  ConsumerState<_SavedReferencesBody> createState() =>
      _SavedReferencesBodyState();
}

class _SavedReferencesBodyState extends ConsumerState<_SavedReferencesBody> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    // The query lives in a provider so the list stream re-runs while typing;
    // re-entering the screen restores whatever filter was last applied rather
    // than showing an empty box over a filtered list.
    _search = TextEditingController(
      text: ref.read(savedPartsSearchProvider),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(SavedPartRow row) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: const Text('Delete saved reference?'),
        content: Text(
          '“${row.designation}” and its note will be removed. Project '
          'associations of this reference are dropped too. This cannot be '
          'undone.',
          style: AppTypography.projectMeta,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(appDatabaseProvider).deleteSavedPart(row.id);
      ref.invalidate(savedPartsListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<SavedPartRow>> list =
        ref.watch(savedPartsListProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.asset(
            'assets/images/tools/engineering-calculator.webp',
            height: 140,
            fit: BoxFit.contain,
            semanticLabel: '',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Saved references', style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: _search,
          onChanged: (String value) {
            ref.read(savedPartsSearchProvider.notifier).state = value;
            setState(() {});
          },
          style: AppTypography.projectTitle,
          decoration: InputDecoration(
            hintText: 'Search your saved references',
            hintStyle:
                AppTypography.projectMeta.copyWith(color: AppColors.ink400),
            prefixIcon: const Icon(Icons.search_rounded,
                color: AppColors.ink500, size: 20),
            filled: true,
            fillColor: AppColors.white,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.smm,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        list.when(
          loading: () => const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xl),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (Object e, StackTrace _) => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Text(
              'Could not load saved references ($e).',
              style: AppTypography.projectMeta,
            ),
          ),
          data: (List<SavedPartRow> rows) {
            if (rows.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: AppSpacing.xl),
                child: Column(
                  children: <Widget>[
                    Icon(Icons.bookmark_outline_rounded,
                        size: 40, color: AppColors.ink400),
                    SizedBox(height: AppSpacing.sm),
                    Text('No saved references yet',
                        style: AppTypography.emptyTitle),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      'Save a candidate from any results screen and it '
                      'appears here with its full specification snapshot.',
                      textAlign: TextAlign.center,
                      style: AppTypography.emptyBody,
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: <Widget>[
                for (final SavedPartRow row in rows)
                  _SavedTile(row: row, onDelete: () => _confirmDelete(row)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SavedTile extends ConsumerWidget {
  const _SavedTile({required this.row, required this.onDelete});

  final SavedPartRow row;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PartSnapshot? snapshot = PartSnapshot.tryParse(row.specSnapshotJson);
    final String dims = snapshot == null
        ? 'Snapshot unreadable — report this; the row still exists.'
        : snapshot.specSummary;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        // Opens the catalogue detail when the record still exists — the
        // snapshot view inside is the fallback for retired records (their
        // snapshot is still shown inline below either way).
        onTap: () => context.push(AppRoutes.identifyPartPath(row.partId)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.bookmark_rounded,
                      size: 18, color: AppColors.blue700),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(row.designation,
                        style: AppTypography.projectTitle),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.statusInfoBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'v${row.catalogueVersion}',
                      style: AppTypography.projectMeta
                          .copyWith(fontSize: 11, color: AppColors.statusInfoFg),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                snapshot?.description ??
                    row.designation, // designation alone is honest too
                style: AppTypography.projectMeta,
              ),
              const SizedBox(height: 4),
              Text(
                dims,
                style: AppTypography.projectMeta
                    .copyWith(color: AppColors.ink500, fontSize: 12.5),
              ),
              if (row.note != null && row.note!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Note: ${row.note}',
                  style: AppTypography.projectMeta
                      .copyWith(fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: <Widget>[
                  Text(
                    'Saved ${row.createdAt.toLocal()}'.split(' ').first,
                    style: AppTypography.projectMeta
                        .copyWith(color: AppColors.ink400, fontSize: 11),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Delete saved reference',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded,
                        size: 18, color: AppColors.danger),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
