/// The branded initialization state shown before the routed app appears.
///
/// The app must not paint Home or Welcome until the stored onboarding
/// preference has been read from SQLite — guessing in either direction is a
/// defect (Home flashes on a fresh install; Welcome flashes for a returning
/// user). This screen is what fills that window instead: the approved logo
/// mark and wordmark on the app canvas, with an honest indication that the
/// read is in flight ([StartupScreen]) or has failed ([StartupScreen.failed]).
///
/// There is no artificial delay and no decorative animation: the spinner only
/// exists while a real asynchronous read is pending, and it disappears the
/// moment the answer arrives.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

class StartupScreen extends StatelessWidget {
  /// The loading state: the preference read has not answered yet.
  const StartupScreen({super.key}) : onRetry = null;

  /// The failure state: the read failed with no value ever delivered.
  ///
  /// `onRetry` is what makes the failure honest rather than a dead end — it
  /// re-runs the same settings read instead of pretending the answer is known.
  const StartupScreen.failed({required this.onRetry, super.key});

  /// Invoked by the retry action in the failure state; null while loading.
  final VoidCallback? onRetry;

  bool get _failed => onRetry != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                // The approved logo mark, the same asset Welcome's lockup
                // uses, so the brand is identical across the launch sequence.
                SvgPicture.asset(
                  'assets/images/logo-mark.svg',
                  width: 56,
                  height: 56,
                  semanticsLabel: 'Mechanical Workshop Pro',
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Mechanical Workshop Pro',
                  style: AppTypography.pageTitle,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                if (!_failed) ...<Widget>[
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.blue600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Reading your saved preferences...',
                    style: AppTypography.pageSubtitle,
                    textAlign: TextAlign.center,
                  ),
                ] else ...<Widget>[
                  Text(
                    'Settings could not be opened',
                    style: AppTypography.sectionTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'The stored workshop preferences could not be read, so '
                        'the app cannot tell whether setup was finished. '
                        'Nothing has been lost. Try again.',
                    style: AppTypography.pageSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
