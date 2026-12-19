/// minfeasible — the honest no-solution state: every requested piece is
/// listed with what was asked for, plus an Edit setup action. It NEVER
/// claims all pieces fit, and it never shows a layout (there is none).
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/cut_types.dart';

class MinFeasibleScreen extends StatelessWidget {
  const MinFeasibleScreen({
    super.key,
    required this.refusal,
    required this.input,
  });

  final String refusal;
  final CutJobInput input;

  @override
  Widget build(BuildContext context) {
    final int total = input.pieces.fold<int>(
        0, (int a, PieceSpec p) => a + p.quantity);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Cut Plan'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy900,
        elevation: 0.5,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Icon(Icons.block, size: 48, color: AppColors.danger),
                const SizedBox(height: AppSpacing.md),
                Text('No feasible layout',
                    style: AppTypography.emptyTitle,
                    textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  refusal,
                  style: AppTypography.emptyBody,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                Card(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Requested pieces ($total units) — none of these '
                          'can be placed with the current setup:',
                          style: AppTypography.lightCardTitle,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final PieceSpec p in input.pieces)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Row(
                              children: <Widget>[
                                const Icon(Icons.crop_square,
                                    size: 14, color: AppColors.ink400),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text('${p.label} ×${p.quantity}',
                                      style: AppTypography.fieldValue),
                                ),
                                Text(
                                  input.mode == CutMode.cut1d
                                      ? '${p.lengthM} m'
                                      : '${p.widthM} × ${p.heightM} m',
                                  style: AppTypography.fieldLabel,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () =>
                      context.go(AppRoutes.toolCuttingSetup),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md),
                  ),
                  child: const Text('Edit setup'),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'This state does not claim every piece fits — it reports '
                  'that none could be placed within the solver bounds.',
                  style: AppTypography.fieldLabel,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
