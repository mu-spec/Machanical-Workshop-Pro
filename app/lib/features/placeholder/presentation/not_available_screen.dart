/// The honest placeholder used by every not-yet-built destination.
///
/// This screen exists so that nothing in Batch 1 has to be faked. Tapping Tools,
/// Projects, Library, a task card, Settings or the bell lands here and is told
/// plainly what does not exist yet and why. It is not a "coming soon" splash
/// with invented mock-ups — there are no fake screenshots, no disabled buttons
/// that look functional and no fabricated sample data.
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

class NotAvailableScreen extends StatelessWidget {
  const NotAvailableScreen({
    required this.title,
    required this.body,
    required this.icon,
    super.key,
  });

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bool canPop = context.canPop();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: canPop
            ? IconButton(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_rounded),
                color: AppColors.navy900,
                tooltip: 'Back',
                // 48dp target (R1).
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
              )
            : null,
        title: Text(title, style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: const <Color>[
                          AppColors.folderChipTop,
                          AppColors.folderChipBottom,
                        ],
                      ),
                    ),
                    child: Icon(icon, size: 28, color: AppColors.blue600),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Not available yet',
                    style: AppTypography.stubTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    style: AppTypography.stubBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (canPop)
                    OutlinedButton(
                      onPressed: () => context.pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          AppSpacing.minTouchTarget,
                          AppSpacing.minTouchTarget,
                        ),
                        foregroundColor: AppColors.blue600,
                        side: const BorderSide(color: AppColors.borderStrong),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.action),
                        ),
                      ),
                      child: const Text('Go back'),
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
