/// The Settings screen.
///
/// Reference: `13-settings.webp` — back chevron, "Settings", one white card of
/// rows, ghosted gear decoration confined to the header.
///
/// **Four rows, not the reference's five.** The reference's Appearance row is
/// omitted, not redesigned: Phase 01 is light-theme only and no dark reference was
/// ever supplied. That decision predates this batch and is recorded in
/// `docs/design/approved_visual_references.md` §7.
///
/// Three of the four rows lead to real, working screens. The remaining three lead
/// to the established honest placeholder — the same `NotAvailableScreen` that
/// Library, Notifications and all six Tools modules already use. They are kept
/// rather than removed because the approved reference shows them, and routing them
/// honestly is more truthful than deleting an approved row.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/unit_system.dart';
import 'widgets/settings_header_gear.dart';
import 'widgets/settings_row.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UnitSystem system = ref.watch(unitSystemProvider);

    // The Units row states the live stored value, so the screen cannot claim a
    // system the app is not actually set to.
    final String unitsSubtitle =
        system == UnitSystem.metric ? 'Metric (mm, kg)' : 'Imperial (in, lb)';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.xs,
                  AppSpacing.gutter,
                  AppSpacing.xxl,
                ),
                child: _Card(
                  children: <Widget>[
                    SettingsRow(
                      icon: Icons.factory_outlined,
                      title: 'Workshop',
                      subtitle: 'Identity, quotation defaults, numbering',
                      onTap: () => context.push(AppRoutes.settingsWorkshop),
                    ),
                    SettingsRow(
                      icon: Icons.people_outline_rounded,
                      title: 'Customers',
                      subtitle: 'Local records used by projects and quotes',
                      onTap: () => context.push(AppRoutes.customers),
                    ),
                    SettingsRow(
                      icon: Icons.warehouse_outlined,
                      title: 'Inventory',
                      subtitle: 'Stock items, thresholds, movement ledger',
                      onTap: () => context.push(AppRoutes.inventory),
                    ),
                    SettingsRow(
                      icon: Icons.straighten_rounded,
                      title: 'Units',
                      subtitle: unitsSubtitle,
                      onTap: () => context.pushNamed('settingsUnits'),
                    ),
                    const _RowDivider(),
                    SettingsRow(
                      icon: Icons.inventory_2_outlined,
                      title: 'Data & Storage',
                      subtitle: 'Back up and restore your projects.',
                      onTap: () => context.push(AppRoutes.settingsData),
                    ),
                    const _RowDivider(),
                    SettingsRow(
                      icon: Icons.picture_as_pdf_outlined,
                      title: 'Export & Reports',
                      subtitle: 'PDF and CSV reports from saved data',
                      onTap: () => context.push(AppRoutes.settingsReports),
                    ),
                    const _RowDivider(),
                    SettingsRow(
                      icon: Icons.info_outline_rounded,
                      title: 'About',
                      subtitle: 'Version and licences are not shown yet',
                      onTap: () => context.push(AppRoutes.settingsAbout),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back chevron + title, with the gear decoration behind the right edge.
///
/// The title is laid out in an `Expanded` and the decoration sits in a fixed-width
/// trailing box of the same row, so the title can never overlap the artwork no
/// matter how long it gets or how far the text scale pushes it — the overlap
/// constraint from the authorisation is satisfied structurally, not by tuning.
class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.settingsHeaderHeight),
      child: Stack(
        children: <Widget>[
          // Painted first, so it is behind everything.
          const Positioned(
            right: -34,
            top: -30,
            child: SettingsHeaderGear(),
          ),
          Padding(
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
                const SizedBox(width: AppSpacing.xs),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('Settings', style: AppTypography.pageTitle),
                  ),
                ),
                // Reserves the decoration's column so the title can never run
                // underneath it.
                const SizedBox(width: AppSizes.settingsGhostReserve),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The single white card the reference puts every row inside.
///
/// `Material` rather than a decorated `Container`: `InkWell` paints its ripple on
/// the nearest Material ancestor, and a bare Container would both hide the ink and
/// trip the framework's own assertion — the exact defect corrected in Batch 3's
/// bottom sheets.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

/// Hairline between rows, inset to start at the title rather than the card edge,
/// which is how the reference separates them.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: AppSpacing.lg + 40 + 12),
      child: Divider(height: 1, thickness: 1, color: AppColors.border),
    );
  }
}
