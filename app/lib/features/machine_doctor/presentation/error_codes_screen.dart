/// Error-code finder — honest unavailable state (locked decision).
///
/// No verified manufacturer-specific records ship in this build: the
/// catalogue is empty by design and `lookupErrorCodes` returns
/// [ErrorCodeUnavailable] with the exact reason. This screen documents the
/// limitation and refuses to invent a table — reviewed records can drop
/// into `error_codes.dart` later without a screen change.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/error_codes.dart';

class ErrorCodesScreen extends StatelessWidget {
  const ErrorCodesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ErrorCodeLookupResult result = lookupErrorCodes(
      manufacturer: '',
      modelSeries: '',
      code: '',
    );
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('error-codes-back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.pushNamed('machineDoctor');
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text(
          'Error codes',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.block_rounded,
                    size: 44,
                    color: AppColors.ink400,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'No verified error-code table',
                    style: AppTypography.emptyTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    result is ErrorCodeUnavailable
                        ? result.reason
                        : kErrorCodeUnavailableReason,
                    style: AppTypography.emptyBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton.tonal(
                    key: const Key('error-codes-service-log'),
                    onPressed: () => context.pushNamed(
                      'serviceLog',
                      queryParameters: const <String, String>{},
                    ),
                    child: const Text('Record the code in the service log'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.pushNamed('machineDoctor');
                      }
                    },
                    child: const Text('Back to Machine Doctor'),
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
