/// One project row on the dashboard (reference C011).
///
/// Layout follows the approved reference: a 76dp thumbnail well on the left, the
/// name and a date chip stacked to its right, and a kebab menu for row actions.
/// The well holds a premium neutral folder glyph for every project in Phase 01,
/// per the owner's ruling: we hold no per-project artwork, and inferring a
/// component type from a project's name would be a guess dressed as a
/// thumbnail. The reducer artwork we do own stays unused here and keeps its
/// proper place in Home's illustration set.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../home/domain/project.dart';
import 'date_chip.dart';

class ProjectCard extends StatelessWidget {
  const ProjectCard({
    required this.project,
    required this.tone,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final Project project;
  final DateChipTone tone;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${project.name}. Last modified '
          '${_spokenDate(project.updatedAt)}',
      // The kebab is a second action inside this node's subtree, so the row's
      // own semantics are excluded and the menu keeps its own label.
      container: true,
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x0A0A1930),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
            BoxShadow(
              color: Color(0x140A1930),
              blurRadius: 22,
              offset: Offset(0, 9),
              spreadRadius: -18,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
              ),
              child: Row(
                // Centre-aligned, as the reference is: the name and the date sit
                // as one block optically centred against the 76dp thumbnail,
                // rather than pinned to the top of it.
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  const _ThumbnailWell(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          project.name,
                          style: AppTypography.projectTitle,
                          // Never truncated to one line: the name is how a user
                          // tells two jobs apart, and at 200% text a longer name
                          // needs two lines. The card grows instead.
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.smm),
                        // The reference stacks a status chip and then a plain
                        // date beneath it. There is no status column in this
                        // phase's schema, and the owner directed that the date
                        // itself be carried by the chip rather than by a
                        // fabricated status word. So the chip holds the real
                        // last-modified date, and the second line is not
                        // duplicated below it - printing the same date twice
                        // would be worse than one clear statement.
                        Align(
                          alignment: Alignment.centerLeft,
                          child: DateChip(
                            key: ValueKey<String>('project-date-${project.id}'),
                            date: project.updatedAt,
                            tone: tone,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Semantics(
                    button: true,
                    label: 'Actions for ${project.name}',
                    excludeSemantics: true,
                    // `container: true` is required, not decorative. The card
                    // above sets `explicitChildNodes: true`, but a child still
                    // only becomes its own node if it is itself a container.
                    // Without this the kebab's label was MERGED into the card
                    // node, producing a single node with a single tap action
                    // ("<name>, <date>, Actions for <name>") whose tap opened
                    // the detail screen. A screen-reader user could not reach
                    // the row menu at all. Verified: node actions were
                    // 4194305 with one tap before, two nodes after.
                    container: true,
                    child: InkResponse(
                      onTap: onMenu,
                      radius: 24,
                      child: const SizedBox(
                        width: AppSizes.rowActionTarget,
                        height: AppSizes.rowActionTarget,
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: AppColors.ink500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// `12 December 2026` - spelled out for a screen reader, which should not have
  /// to interpret `12 Dec 2026` as a date.
  static String _spokenDate(DateTime value) {
    const List<String> months = <String>[
      'January', 'February', 'March', 'April', 'May', 'June', //
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final DateTime local = value.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}

class _ThumbnailWell extends StatelessWidget {
  const _ThumbnailWell();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.projectThumb,
      height: AppSizes.projectThumb,
      decoration: const BoxDecoration(
        color: AppColors.surface100,
        borderRadius: BorderRadius.all(
          Radius.circular(AppRadius.thumbWell),
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.folder_rounded,
          size: 32,
          color: AppColors.blue600,
        ),
      ),
    );
  }
}
