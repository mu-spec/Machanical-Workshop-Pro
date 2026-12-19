/// m40 — Fabrication Studio: the eight-family grid.
///
/// Every tile routes to the real editor for that family. Families whose flat
/// pattern is unavailable in this build (square-to-round) still open the
/// editor — the refusal is stated inside, on the pattern surface, where the
/// evidence belongs (m47), not hidden behind a dead tile.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/repositories/fabrication_repository.dart';
import '../domain/families/family_spec.dart';

class FamilyGridScreen extends StatelessWidget {
  const FamilyGridScreen({super.key});

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.tools);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('fabrication-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Tools',
        ),
        title: Text(
          'Fabrication Studio',
          style: AppTypography.pageTitle?.copyWith(
            color: AppColors.navy900,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: <Widget>[
            Text(
              'Choose a family',
              style: AppTypography.pageTitle?.copyWith(
                color: AppColors.navy900,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Each family generates a true-scale, closed pattern from the '
              'dimensions you enter. Allowances, BOM and export follow the '
              'pattern — nothing is pre-filled with sample geometry.',
              style: AppTypography.pageSubtitle?.copyWith(
                color: AppColors.ink600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final FamilySpec spec in kFamilySpecs)
              _FamilyCard(spec: spec),
            const SizedBox(height: AppSpacing.lg),
            const _SavedDesignsSection(),
          ],
        ),
      ),
    );
  }
}

/// Saved designs (Phase 04 wiring): list, reopen, duplicate, rename,
/// delete — every operation goes through the fabrication repository,
/// so the database and backup layers stay the single source of truth.
class _SavedDesignsSection extends ConsumerWidget {
  const _SavedDesignsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream =
        ref.watch(fabricationRepositoryProvider).watchList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Saved designs',
          style: AppTypography.pageTitle?.copyWith(color: AppColors.navy900),
        ),
        const SizedBox(height: AppSpacing.xs),
        StreamBuilder<List<SavedFabricationDesign>>(
          stream: stream,
          builder: (BuildContext context,
              AsyncSnapshot<List<SavedFabricationDesign>> snap) {
            if (snap.hasError) {
              return Text('Could not read saved designs: ${snap.error}',
                  style: AppTypography.projectMeta);
            }
            final List<SavedFabricationDesign> list =
                snap.data ?? <SavedFabricationDesign>[];
            if (list.isEmpty) {
              return Text(
                'No saved designs yet — open a family, generate a pattern '
                'and press Save.',
                style: AppTypography.projectMeta,
              );
            }
            return Column(
              children: <Widget>[
                for (final SavedFabricationDesign d in list)
                  _DesignRow(design: d),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DesignRow extends ConsumerWidget {
  const _DesignRow({required this.design});

  final SavedFabricationDesign design;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      color: AppColors.white,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          design.status == 'valid'
              ? Icons.check_circle_outline
              : Icons.error_outline,
          size: 18,
          color: design.status == 'valid'
              ? AppColors.statusSuccessFg
              : AppColors.statusWarningFg,
        ),
        title: Text(design.name, style: AppTypography.lightCardTitleCompact),
        subtitle: Text(
          '${design.familyId} · rev ${design.revision} · ${design.status} · '
          'qty ${design.quantity}',
          style: AppTypography.projectMeta,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (String v) async {
            final FabricationRepository repo =
                ref.read(fabricationRepositoryProvider);
            switch (v) {
              case 'open':
                context.push(
                    '${AppRoutes.toolFabrication}/f/${design.familyId}?design=${design.id}');
              case 'duplicate':
                final SavedFabricationDesign? copy =
                    await repo.duplicate(design.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(copy == null
                          ? 'Duplicate failed.'
                          : 'Duplicated as "${copy.name}".')));
                }
              case 'rename':
                final TextEditingController ctl =
                    TextEditingController(text: design.name);
                final String? name = await showDialog<String>(
                  context: context,
                  builder: (BuildContext ctx) => AlertDialog(
                    title: const Text('Rename design'),
                    content: TextField(
                      controller: ctl,
                      maxLength: 80,
                      decoration:
                          const InputDecoration(labelText: 'Design name'),
                    ),
                    actions: <Widget>[
                      TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () =>
                              Navigator.of(ctx).pop(ctl.text.trim()),
                          child: const Text('Rename')),
                    ],
                  ),
                );
                if (name != null && name.isNotEmpty) {
                  await repo.rename(design.id, name);
                }
              case 'delete':
                final bool? ok = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext ctx) => AlertDialog(
                    title: Text('Delete "${design.name}"?'),
                    content: const Text(
                        'The design row is removed. This cannot be undone '
                        'from here (backups still hold prior versions).'),
                    actions: <Widget>[
                      TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel')),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.danger),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await repo.delete(design.id);
                }
            }
          },
          itemBuilder: (BuildContext context) =>
              const <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
                value: 'open', child: Text('Open in editor')),
            PopupMenuItem<String>(value: 'duplicate', child: Text('Duplicate')),
            PopupMenuItem<String>(value: 'rename', child: Text('Rename')),
            PopupMenuItem<String>(
                value: 'delete',
                child: Text('Delete', style: TextStyle(color: AppColors.danger))),
          ],
        ),
      ),
    );
  }
}

class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.spec});

  final FamilySpec spec;

  @override
  Widget build(BuildContext context) {
    final bool refused = spec.familyId == 'squareRound';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.md),
        child: InkWell(
          key: Key('family-${spec.familyId}'),
          borderRadius: BorderRadius.circular(AppSpacing.md),
          onTap: () => context.push(AppRoutes.fabricationFamilyPath(spec.familyId)),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.navy900.withOpacity(0.08)),
              borderRadius: BorderRadius.circular(AppSpacing.md),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 72,
                  height: 72,
                  child: CustomPaint(
                    painter: _ShapePainter(spec.previewShape),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              spec.title,
                              style: AppTypography.cardHeading?.copyWith(
                                color: AppColors.navy900,
                              ),
                            ),
                          ),
                          if (refused)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Pattern pending',
                                style: AppTypography.statusChip?.copyWith(
                                  color: AppColors.navy900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        spec.blurb,
                        style: AppTypography.cardSubtitle?.copyWith(
                          color: AppColors.ink600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${spec.fields.length} dimensions · seam '
                        '${spec.rules.seamApplies ? "applies" : "not applicable"}',
                        style: AppTypography.projectMeta?.copyWith(
                          color: AppColors.ink500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small line-art glyphs drawn from the approved shape identifiers — no
/// raster assets, no fake previews of real geometry.
class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape);
  final String shape;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = AppColors.navy900
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final Rect r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final Path path = Path();
    switch (shape) {
      case 'cylinder':
        path.addOval(r);
        path.moveTo(r.left, r.top);
        path.lineTo(r.right, r.top);
        break;
      case 'cone':
        path.moveTo(r.left, r.top);
        path.lineTo(r.right, r.top);
        path.lineTo(r.center.dx, r.bottom);
        path.close();
        break;
      case 'elbow':
        path.arcTo(r, 3.1416, 1.5708, false);
        path.moveTo(r.left, r.top + r.height / 2);
        path.arcTo(
          r.deflate(8),
          3.1416,
          1.5708,
          false,
        );
        break;
      case 'offset':
        path.moveTo(r.left + 6, r.bottom);
        path.lineTo(r.left + 6, r.top + 10);
        path.lineTo(r.right - 6, r.top + 26);
        path.lineTo(r.right - 6, r.bottom - 10);
        break;
      case 'hopper':
        path.moveTo(r.left, r.top);
        path.lineTo(r.right, r.top);
        path.lineTo(r.center.dx + r.width / 5, r.bottom);
        path.lineTo(r.center.dx - r.width / 5, r.bottom);
        path.close();
        break;
      case 'transition':
        path.addRect(Rect.fromLTWH(r.left, r.top + 8, r.width, r.height - 16));
        path.addOval(Rect.fromCircle(
          center: Offset(r.right - 14, r.center.dy),
          radius: 12,
        ));
        break;
      case 'branch':
        path.addRRect(RRect.fromRectAndRadius(
          r.deflate(6),
          const Radius.circular(4),
        ));
        path.moveTo(r.left + 12, r.center.dy);
        path.quadraticBezierTo(
            r.center.dx, r.center.dy - 14, r.right - 12, r.center.dy);
        break;
      case 'flange':
        path.addOval(r.deflate(4));
        path.addOval(Rect.fromCircle(
          center: r.center,
          radius: r.width / 5,
        ));
        for (int i = 0; i < 6; i++) {
          final double a = i * 6.2832 / 6;
          path.addOval(Rect.fromCircle(
            center: Offset(
              r.center.dx + (r.width / 2.6) * _cos(a),
              r.center.dy + (r.height / 2.6) * _sin(a),
            ),
            radius: 3,
          ));
        }
        break;
      default:
        path.addRect(r);
    }
    canvas.drawPath(path, p);
  }

  static double _cos(double a) => _table(a, true);
  static double _sin(double a) => _table(a, false);

  static double _table(double a, bool cos) {
    // Tiny helper to avoid importing dart:math just for six glyph points.
    const List<double> c = <double>[
      1.0, 0.5, -0.5, -1.0, -0.5, 0.5, 1.0,
    ];
    const List<double> s = <double>[
      0.0, 0.866, 0.866, 0.0, -0.866, -0.866, 0.0,
    ];
    int i = (a / (6.2832 / 6)).round() % 6;
    if (i < 0) i += 6;
    return cos ? c[i] : s[i];
  }

  @override
  bool shouldRepaint(covariant _ShapePainter old) => old.shape != shape;
}
