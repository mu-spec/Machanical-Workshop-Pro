/// The Tools dashboard — Phase 01 Batch 2.
///
/// Six tiles in a fixed two-column order, each opening its own module route:
///
///     Calculators        Part Identifier
///     Fabrication Tools  Cutting Optimizer
///     Materials Library  3D Viewer
///
/// Layout discipline is the same as Home's, because the two screens have to read
/// as one product:
///   * the heading block is fixed at the top of the scroll view
///   * the grid is the only scrolling content and always scrolls, so it does not
///     feel dead on a tall screen
///   * the column is capped at [AppSizes.contentMaxWidth] and centred, so a
///     tablet does not get six stretched tiles
///   * the page gutter is [AppSpacing.gutter] / [AppSpacing.gutterCompact], the
///     identical tokens Home uses
///
/// There is no `Scaffold` here: the shell already provides the surface, the
/// safe area and the bottom navigation, and mounting a second one would double
/// the inset. The approved bottom bar is untouched and shows Tools as active
/// because `AppShell` maps `/tools*` to [HomeSection.tools].
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/tool_module.dart';
import 'tools_layout_metrics.dart';
import 'widgets/tool_tile.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ToolsLayoutMetrics metrics = ToolsLayoutMetrics.resolve(context);

    return ColoredBox(
      color: AppColors.canvas,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.contentMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    metrics.gutter,
                    10,
                    metrics.gutter,
                    22,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const _ToolsHeader(),
                      const SizedBox(height: 14),
                      _ToolsGrid(metrics: metrics),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolsHeader extends StatelessWidget {
  const _ToolsHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // NOT const: [Semantics] has no const constructor. Its child Text
        // can be, because Text does.
        Semantics(
          header: true,
          child: const Text(
            'Tools & Utilities',
            style: AppTypography.toolsSectionTitle,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Engineering tools for design, calculation and workshop tasks.',
          style: AppTypography.toolTileDescriptor,
        ),
      ],
    );
  }
}

class _ToolsGrid extends StatelessWidget {
  const _ToolsGrid({required this.metrics});

  final ToolsLayoutMetrics metrics;

  @override
  Widget build(BuildContext context) {
    // Rows are built explicitly rather than with a GridView, for three reasons:
    // the page needs exactly one scroll parent (the CustomScrollView), a
    // GridView with a fixed aspect ratio would clip the descriptor at 200% text
    // instead of letting the tile grow, and a shrink-wrapped grid inside a
    // scroll view would lay out all six tiles on every rebuild.
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < ToolModule.all.length; i += 2) {
      final ToolModule left = ToolModule.all[i];
      final ToolModule right = ToolModule.all[i + 1];
      if (i > 0) rows.add(const SizedBox(height: AppSpacing.toolTileGap));

      // One title region for the whole row.
      //
      // The two titles wrap independently, so "Materials Library" can take two
      // lines while "3D Viewer" takes one; without a shared region the second
      // tile's descriptor starts 17dp higher. The region is measured with a real
      // TextPainter against the tile's actual text width, so it is correct for
      // whatever font is in play - Manrope on device, Flutter's fixed-advance
      // test font under `flutter test`.
      final RowTitlePlan titles = resolveRowTitlePlan(
        names: <String>[left.name, right.name],
        compact: metrics.compact,
        textScale: metrics.textScale,
        textWidth: metrics.tileWidth - 20,
      );

      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _tile(context, left, titles.regionHeight)),
              const SizedBox(width: AppSpacing.toolTileGap),
              Expanded(child: _tile(context, right, titles.regionHeight)),
            ],
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _tile(BuildContext context, ToolModule module, double titleHeight) {
    return ToolTile(
      key: Key('tool-tile-${module.id}'),
      module: module,
      compact: metrics.compact,
      artworkSize: metrics.artworkSize,
      minHeight: metrics.minTileHeight,
      titleHeight: titleHeight,
      // Named, not a path literal: a typo becomes a router exception rather than
      // a silent no-op tap.
      onTap: () => context.pushNamed('tool-${module.id}'),
    );
  }
}
