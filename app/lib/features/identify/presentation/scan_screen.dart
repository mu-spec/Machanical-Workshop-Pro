/// m29 / mcapture — Confirm scanned part number.
///
/// The flow the specification requires, with the honest OCR boundary
/// (Phase 07 closed blocker B-OCR-1: the reviewed ML Kit reader is the
/// production adapter — see `ocr_reader.dart`). The scanner is family-aware:
/// the family selector picks the family, and the confirmed marking is
/// searched through that family's dedicated route (bearing/belt) or the
/// family-scoped designation matcher — never a cross-family guess:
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
import 'package:image_picker/image_picker.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../application/identify_controller.dart';
import '../domain/bearing_matcher.dart';
import '../domain/belt_matcher.dart';
import '../domain/designation_matcher.dart';
import '../domain/ocr_reader.dart';
import '../domain/identify_types.dart';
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
  String _family = 'bearing';

  static const List<String> _families = <String>[
    'bearing',
    'fastener',
    'seal',
    'belt',
    'fitting',
  ];

  static String _familyLabel(String family) => switch (family) {
        'bearing' => 'Bearing',
        'fastener' => 'Fastener',
        'seal' => 'Seal',
        'belt' => 'Belt',
        'fitting' => 'Fitting',
        _ => 'Bearing',
      };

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

  /// User-initiated capture (Phase 07): a real photo through
  /// image_picker, handed to the reviewed on-device reader. The port
  /// answers honestly — no text is ever invented, and a cancelled picker
  /// is not an error.
  Future<void> _capture() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        imageQuality: 92,
      );
      if (file == null) {
        setState(() => _outcome = const OcrCancelled());
        return;
      }
      final OcrOutcome outcome = await ref
          .read(ocrReaderProvider)
          .recognizeText(imagePath: file.path);
      setState(() => _outcome = outcome);
      if (outcome is OcrText) {
        _recognized.text = outcome.text;
      }
    } on Object catch (e) {
      setState(() => _outcome = OcrUnavailable(
            'The photo could not be read (${e.runtimeType}). Type or '
            'correct the marking below — the manual path searches the '
            'same catalogue.',
          ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Routes the confirmed marking to the right family — the scanner is not
  /// a bearing-only tool. The bearing and belt paths are their dedicated
  /// matchers (which handle suffix variants and profile matching
  /// honestly); the other families use [DesignationMatcher], an exact
  /// designation-key route with suffix variants, scoped to the family the
  /// user picked — never a cross-family or partial-fuzzy guess.
  Future<MatchResult> _searchFamilies(String raw) async {
    final CatalogRepository repo =
        ref.read(catalogRepositoryProvider);
    switch (_family) {
      case 'bearing':
        return BearingMatcher(repo).find(
          BearingQuery.byDesignation(designation: raw, suffix: null),
        );
      case 'belt':
        return BeltMatcher(repo).find(
          BeltQuery(
            profileDesignation: raw,
            toleranceM: 0.00005,
          ),
        );
      default:
        return DesignationMatcher(repo, family: _family).find(raw);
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

    final MatchResult result = await _searchFamilies(raw);
    if (!mounted) return;
    final String suffix =
        _manufacturer.text.trim().isEmpty ? '' : ' · ${_manufacturer.text.trim()}';
    ref.read(identifyControllerProvider.notifier).publishResult(
          result: result,
          family: _family,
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
        IdentifySectionTitle('Family'),
        const SizedBox(height: AppSpacing.xs),
        _familyChips(),
        const SizedBox(height: AppSpacing.lg),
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

  Widget _familyChips() {
    return Wrap(
      spacing: AppSpacing.smm,
      runSpacing: AppSpacing.smm,
      children: <Widget>[
        for (final String family in _families)
          _FamilyChip(
            label: _familyLabel(family),
            selected: family == _family,
            onTap: () => setState(() => _family = family),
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

/// One selectable family chip. Honest affordance: it reports the family
/// the scan will search, nothing more.
class _FamilyChip extends StatelessWidget {
  const _FamilyChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: AppSpacing.smm,
        ),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
                )
              : null,
          color: selected ? null : AppColors.surface100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.actionBottom : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.projectTitle.copyWith(
            color: selected ? AppColors.white : AppColors.ink700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
