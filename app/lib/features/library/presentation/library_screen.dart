/// Library — the foundation.
///
/// Reference: V4 `Library` review view. The reference shows three category rows
/// (Mechanical parts, Materials, 3D models) plus a "Saved references" row, each
/// with existing mechanical artwork and a chevron. That structure is preserved.
///
/// **Every category is honest about being empty.** The reference's rows are
/// navigation into catalogues that do not exist yet — bearings and fasteners
/// arrive in Phase 02, materials and calculators in Phase 03, validated 3D models
/// in Phase 08. So each row here opens a real destination that says what will be
/// there, which phase owns it, and that nothing is there yet. There are no
/// fabricated entries, counts, specifications, grades or saved records — and no
/// placeholder cards shaped like real data.
///
/// **The structure is the extension point.** The categories are data, not layout:
/// when Phase 02 ships a validated catalogue, its rows replace the honest empty
/// state without changing this screen's shape, its navigation, or the reference's
/// composition. That is what "foundation" means here.
///
/// Artwork reused: the existing tool/product renders already in
/// `assets/images/` and `assets/images/tools/` — a bearing image for Mechanical
/// parts, the materials render for Materials, the exploded assembly for 3D
/// models. No new artwork is generated.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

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
    availability: 'Parts catalogue arrives in Phase 02.',
    asset: 'assets/images/tools/part-identifier.webp',
    route: '/library/parts',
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
    availability: 'Validated models arrive in Phase 08.',
    asset: 'assets/images/tools/exploded-assembly.webp',
    route: '/library/models',
  ),
  LibraryCategory(
    id: 'saved',
    title: 'Saved references',
    subtitle: 'Records you have bookmarked',
    availability: 'Nothing saved yet. Bookmarks arrive with the catalogue.',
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
            child: Row(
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
          SizedBox(
            height: AppSizes.settingsHeaderHeight,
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
