/// m29 / mcapture — Confirm scanned part number.
///
/// The flow the specification requires, with the honest OCR boundary
/// (blocker B-OCR-1, see `ocr_reader.dart`):
///
///   * capture/select region exists as a real, user-initiated action wired
///     to the [OcrReader] port — the default adapter returns
///     [OcrUnavailable] with the specific reason, so the state on screen is
///     the truth about this build, never a simulated recognition;
///   * manual entry of the recognized text is the working path — the user
///     types or corrects the marking, optionally adds a manufacturer, and
///     the confirmation step happens *before* any catalogue search
///     (task §7: confirmation before search);
///   * permission-denied and cancelled outcomes are first-class states the
///     UI already renders, so a future reader needs no screen changes.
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
import '../../catalog/domain/catalog_import.dart';
import '../application/identify_controller.dart';
import '../domain/bearing_matcher.dart';
import '../domain/identify_types.dart';
import '../domain/ocr_reader.dart';
import 'identify_widgets.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  late final TextEditingController _recognized;
  late final TextEditingController _manufacturer;

  OcrOutcome? _outcome;
  bool _busy = false;
  final Map<String, String> _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _recognized = TextEditingController();
    _manufacturer = TextEditingController();
  }

  @override
  void dispose() {
    _recognized.dispose();
    _manufacturer.dispose();
    super.dispose();
  }

  /// User-initiated capture. The port answers honestly; no image source is
  /// fabricated and no text is invented.
  Future<void> _capture() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // No image source (camera/gallery plugin) is integrated in this build
      // either — see the reader's answer, which states the whole boundary.
      final OcrOutcome outcome = await ref
          .read(ocrReaderProvider)
          .recognizeText(imagePath: '');
      setState(() => _outcome = outcome);
      if (outcome is OcrText) {
        _recognized.text = outcome.text;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _search() async {
    _errors.clear();
    final String raw = _recognized.text.trim();
    if (raw.isEmpty) {
      _errors['text'] =
          'Enter or correct the marking before searching — recognition is '
          'never assumed.';
    }
    setState(() {});
    if (_errors.isNotEmpty) return;

    final BearingMatcher matcher =
        BearingMatcher(ref.read(catalogRepositoryProvider));
    final MatchResult result = await matcher.find(
      BearingQuery.byDesignation(
        designation: raw,
        suffix: null,
      ),
    );
    if (!mounted) return;
    final String suffix =
        _manufacturer.text.trim().isEmpty ? '' : ' · ${_manufacturer.text.trim()}';
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: 'bearing',
          lookupLabel: '$raw$suffix',
          query: EnteredQuery(summary: 'Confirmed marking "$raw"$suffix'),
        );
    context.push(AppRoutes.identifyResults);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: 'Confirm part number',
          onBack: () => context.pop(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              0,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            child: seed.when(
              loading: () => const IdentifyLoading(),
              error: (Object e, StackTrace _) => CatalogueErrorState(
                message: '$e',
                onRetry: () => ref.invalidate(catalogueSeedProvider),
              ),
              data: (CatalogImportOutcome o) => !o.isSuccess
                  ? CatalogueErrorState(
                      message: o.error ?? 'unavailable',
                      onRetry: () => ref.invalidate(catalogueSeedProvider),
                    )
                  : _buildForm(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Image region — mcapture. Honest states only: nothing captured yet,
        // and the reader's own answer when a capture is attempted.
        Container(
          height: 168,
          decoration: BoxDecoration(
            color: AppColors.surface100,
            borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
            border: Border.all(
              color: _outcome is OcrUnavailable
                  ? AppColors.statusWarningFg.withValues(alpha: 0.5)
                  : AppColors.border,
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: switch (_outcome) {
                OcrUnavailable(:final reason) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.no_photography_outlined,
                          color: AppColors.statusWarningFg, size: 30),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        reason,
                        textAlign: TextAlign.center,
                        style: AppTypography.projectMeta.copyWith(
                          color: AppColors.ink600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                OcrPermissionDenied() => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.lock_outline_rounded,
                          color: AppColors.statusWarningFg, size: 30),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Permission denied. Enable it in system settings, or '
                        'enter the marking manually below.',
                        textAlign: TextAlign.center,
                        style: AppTypography.projectMeta,
                      ),
                    ],
                  ),
                OcrCancelled() => Text(
                    'Capture cancelled — enter the marking manually below.',
                    textAlign: TextAlign.center,
                    style: AppTypography.projectMeta,
                  ),
                OcrText(:final text) => Text(
                    'Recognized: $text\nConfirm or correct it below before '
                    'searching.',
                    textAlign: TextAlign.center,
                    style: AppTypography.projectMeta,
                  ),
                _ => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.photo_camera_outlined,
                          color: AppColors.ink500, size: 30),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Capture or select an image of the part marking.',
                        textAlign: TextAlign.center,
                        style: AppTypography.projectMeta,
                      ),
                    ],
                  ),
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _capture,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Capture'),
                style: _outlineStyle(),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _capture,
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Import image'),
                style: _outlineStyle(),
              ),
            ),
          ],
        ),
        const IdentifySectionTitle('Recognized text'),
        TextFormField(
          controller: _recognized,
          textCapitalization: TextCapitalization.characters,
          style: AppTypography.projectTitle,
          decoration: InputDecoration(
            hintText: 'e.g. 6204-2RS — type or correct it',
            hintStyle:
                AppTypography.projectMeta.copyWith(color: AppColors.ink400),
            errorText: _errors['text'],
            errorMaxLines: 3,
            filled: true,
            fillColor: AppColors.white,
            border: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.blue600),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.smm,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Manufacturer (optional)', style: AppTypography.projectTitle),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: _manufacturer,
          style: AppTypography.projectTitle,
          decoration: InputDecoration(
            hintText: 'e.g. SKF — recorded with your reference',
            hintStyle:
                AppTypography.projectMeta.copyWith(color: AppColors.ink400),
            filled: true,
            fillColor: AppColors.white,
            border: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.smm,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryActionButton(
          label: 'Search catalogue',
          onPressed: _search,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'OCR confidence is not verification: whatever the image says is '
          'confirmed by you here, and only then searched. Photo-measurement '
          'and calibrated capture belong to a later phase.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink500),
        ),
      ],
    );
  }

  ButtonStyle _outlineStyle() => OutlinedButton.styleFrom(
        foregroundColor: AppColors.blue700,
        side: const BorderSide(color: AppColors.blue600),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        ),
      );
}
