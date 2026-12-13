/// The one shared screen behind all six Tools tiles.
///
/// Six dedicated routes, one component. A per-module copy of this layout would
/// drift within a batch: six chances to forget the availability statement, six
/// places to fix a padding. [ToolModuleScreen] is parameterised by
/// [ToolModule], so the only thing that differs between routes is data.
///
/// It shows, in order:
///   1. the module's own artwork — the same file the tile uses, at a larger size
///   2. the module title and descriptor
///   3. an explicit **Not available yet** statement saying why
///   4. what the module will do, under an unmissable "Planned capabilities"
///      heading, so a reader cannot mistake it for a working feature
///   5. working back navigation, in the app bar and again at the end of the
///      content so a long scroll does not strand the reader
///
/// There are no inputs, no disabled fields, no sample results and no dead
/// controls anywhere on this screen. Nothing here can produce a number.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/tool_module.dart';

class ToolModuleScreen extends StatelessWidget {
  const ToolModuleScreen({required this.module, super.key});

  final ToolModule module;

  /// Back behaviour that survives a cold start.
  ///
  /// A deep link into `/tools/calculators` gives this screen nothing to pop. In
  /// that case going to the dashboard is the correct destination, and it is what
  /// the user would expect from "back" — leaving them on a screen with a
  /// back arrow that does nothing would be exactly the dead control the quality
  /// contract forbids.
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
          key: const Key('tool-module-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Tools',
          // 48dp target, per the owner's standing requirement.
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        // The title is in the body, at full size. An app-bar title would shrink
        // to 20sp and truncate "Materials Library" at 320dp / 200%.
        title: const Text('Tools', style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ModuleArtwork(module: module),
                  const SizedBox(height: 14),
                  Text(module.phase.toUpperCase(), style: AppTypography.eyebrow),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: Text(
                      module.name,
                      style: AppTypography.stubTitle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    module.descriptor,
                    style: AppTypography.toolTileDescriptor,
                  ),
                  const SizedBox(height: 18),
                  _AvailabilityCard(message: module.availability),
                  const SizedBox(height: 22),
                  const Text(
                    'Planned capabilities',
                    style: AppTypography.capabilityHeading,
                  ),
                  const SizedBox(height: 8),
                  for (final String item in module.capabilities)
                    _CapabilityRow(text: item),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    key: const Key('tool-module-back-button'),
                    onPressed: () => _back(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTouchTarget,
                      ),
                      foregroundColor: AppColors.blue600,
                      side: const BorderSide(color: AppColors.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.action),
                      ),
                    ),
                    child: const Text('Back to Tools'),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    _ArtworkNote.text,
                    style: AppTypography.toolTileDescriptor,
                    textAlign: TextAlign.center,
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

class _ModuleArtwork extends StatelessWidget {
  const _ModuleArtwork({required this.module});

  final ToolModule module;

  @override
  Widget build(BuildContext context) {
    // 150dp on a wide screen, shedding height on short ones, and never taking
    // more than a third of the viewport so the availability statement stays
    // visible without scrolling on a 320x480 device at 200% text.
    final double available = MediaQuery.sizeOf(context).height;
    final double size = (available * 0.26).clamp(96.0, 150.0).toDouble();

    return Center(
      child: SizedBox(
        height: size * AppSizes.toolArtworkMaxScale,
        child: Center(
          child: SizedBox(
            width: size * module.artworkScale,
            height: size * module.artworkScale,
            child: Image.asset(
              module.assetPath,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              // This is the module's only illustration and it is decorative once
              // the title has been announced, so it is excluded from semantics
              // rather than read out twice.
              excludeFromSemantics: true,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stack,
              ) {
                assert(() {
                  debugPrint(
                    'ToolModuleScreen artwork failed to load: '
                    '${module.assetPath} ($error)',
                  );
                  return true;
                }());
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The provenance line shown at the foot of every module screen.
///
/// Deliberately visible in the UI, not only in the docs: the artwork in this
/// build is rights-pending imagery from the project's own library, and that fact
/// should not be discoverable only by reading a CSV.
abstract final class _ArtworkNote {
  static const String text = 'Artwork is existing project-library imagery awaiting '
      'rights review. No module in this build performs a calculation.';
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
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
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              // A tinted chip rather than an amber warning banner: the design is
              // blue-and-white, and an availability notice is information, not
              // an error.
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.blue600,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Not available yet',
                  style: AppTypography.emptyTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: AppTypography.availabilityBody),
        ],
      ),
    );
  }
}

class _CapabilityRow extends StatelessWidget {
  const _CapabilityRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // A small rule, not a tick or a checkmark: a checkmark would read as
          // "done", which is precisely what these lines are not.
          Container(
            margin: const EdgeInsets.only(top: 9, right: 10),
            width: 12,
            height: 2,
            decoration: BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
          Expanded(
            child: Text(text, style: AppTypography.capabilityItem),
          ),
        ],
      ),
    );
  }
}
