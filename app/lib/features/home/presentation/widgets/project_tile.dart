/// A single Recent Projects row.
///
/// Thumbnail well is optional by asset availability: the only supplied thumbnail
/// is `project-thumb-reducer.webp`, which belongs to a specific machine, so it is
/// **not** used as a generic icon for every project. Projects without a known
/// thumbnail get a neutral folder glyph instead of a misleading image.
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
import '../../domain/project.dart';

class ProjectTile extends StatelessWidget {
  const ProjectTile({
    required this.project,
    required this.onTap,
    this.thumbnailAsset,
    super.key,
  });

  final Project project;
  final VoidCallback onTap;

  /// Set only when a project genuinely has an artwork for it.
  final String? thumbnailAsset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${project.name}. Project',
      excludeSemantics: true,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          // Comfortably past the 48dp minimum; rows are 64dp.
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: AppSizes.thumbWell,
                height: AppSizes.thumbWell,
                decoration: const BoxDecoration(
                  color: AppColors.surface100,
                  borderRadius: BorderRadius.all(
                    Radius.circular(AppRadius.thumbWell),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: thumbnailAsset == null
                    ? const Icon(
                        Icons.folder_outlined,
                        size: 20,
                        color: Color(0xFF9DB0C6),
                      )
                    : Image.asset(
                        thumbnailAsset!,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        excludeFromSemantics: true,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      project.name,
                      style: AppTypography.projectTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _subtitle(project),
                      style: AppTypography.projectMeta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFF9DB0C6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Relative time, because an absolute date on a recent list is noise. Falls
  /// back to a real date once the item is a week old.
  static String _subtitle(Project p) {
    final Duration age = DateTime.now().difference(p.updatedAt);
    if (age.inMinutes < 1) return 'Just now';
    if (age.inMinutes < 60) return '${age.inMinutes} min ago';
    if (age.inHours < 24) return '${age.inHours} h ago';
    if (age.inDays < 7) return '${age.inDays} d ago';
    final String d = p.updatedAt.day.toString().padLeft(2, '0');
    final String m = p.updatedAt.month.toString().padLeft(2, '0');
    return '$d/$m/${p.updatedAt.year}';
  }
}
