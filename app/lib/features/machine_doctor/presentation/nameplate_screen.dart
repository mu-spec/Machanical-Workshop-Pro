/// mnameplate — nameplate / QR confirmation: review recognized equipment
/// text before anything touches a record.
///
/// Recognition output arrives as raw text (OcrText) and is shown verbatim;
/// the fields below are typed or corrected by the user — nothing is saved
/// automatically (spec: confirmation required). Confirm either updates the
/// machine this screen was opened for, or hands the values to the add
/// machine form, whose "Review record" step is the final confirmation.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../features/identify/domain/ocr_reader.dart';
import '../data/machine_doctor_repository.dart';

class NameplateScreen extends ConsumerStatefulWidget {
  const NameplateScreen({super.key, this.machineId});

  final String? machineId;

  @override
  ConsumerState<NameplateScreen> createState() => _NameplateScreenState();
}

class _NameplateScreenState extends ConsumerState<NameplateScreen> {
  final TextEditingController _model = TextEditingController();
  final TextEditingController _serial = TextEditingController();
  final TextEditingController _assetId = TextEditingController();
  String? _rawText;
  String? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.machineId != null) {
      Future<void>(() async {
        final MachineRow? row = await ref
            .read(machineDoctorRepositoryProvider)
            .findById(widget.machineId!);
        if (row != null && mounted) {
          setState(() {
            _model.text = row.model;
            _serial.text = row.serialNumber;
            _assetId.text = row.assetId;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _model.dispose();
    _serial.dispose();
    _assetId.dispose();
    super.dispose();
  }

  Future<void> _recognize(ImageSource source) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        imageQuality: 92,
      );
      if (file == null) {
        setState(() {
          _busy = false;
          _status = 'No photo selected — type the markings instead.';
        });
        return;
      }
      final OcrOutcome outcome = await ref
          .read(ocrReaderProvider)
          .recognizeText(imagePath: file.path);
      if (!mounted) {
        return;
      }
      if (outcome is OcrText) {
        setState(() {
          _busy = false;
          _rawText = outcome.text;
          _status = outcome.text.trim().isEmpty
              ? 'No text was legible in the photo — type the markings.'
              : 'Recognized text shown below — check and correct every '
                  'field before confirming.';
        });
      } else if (outcome is OcrPermissionDenied) {
        setState(() {
          _busy = false;
          _status = 'Camera/photo permission was denied. Allow it in '
              'system settings, or type the markings.';
        });
      } else if (outcome is OcrCancelled) {
        setState(() {
          _busy = false;
          _status = 'Cancelled — nothing was recognized.';
        });
      } else if (outcome is OcrUnavailable) {
        setState(() {
          _busy = false;
          _status = outcome.reason;
        });
      }
    } on Object catch (e) {
      setState(() {
        _busy = false;
        _status = 'The photo could not be read (${e.runtimeType}).';
      });
    }
  }

  Future<void> _confirm() async {
    final String model = _model.text.trim();
    final String serial = _serial.text.trim();
    final String assetId = _assetId.text.trim();
    if (widget.machineId != null) {
      final MachineDoctorRepository repo =
          ref.read(machineDoctorRepositoryProvider);
      final MachineRow? row = await repo.findById(widget.machineId!);
      if (row == null || !mounted) {
        return;
      }
      await repo.updateMachine(
        row.id,
        assetId: assetId.isEmpty ? row.assetId : assetId,
        name: row.name,
        family: row.family,
        manufacturer: row.manufacturer,
        model: model,
        serialNumber: serial,
        location: row.location,
        ratedPower: row.ratedPower,
        nameplateJson: row.nameplateJson,
        notes: row.notes,
      );
      if (!mounted) {
        return;
      }
      context.pop();
      return;
    }
    // New record: hand the confirmed values to the form — the form's
    // review step is where the user confirms before anything is stored.
    context.pushReplacementNamed(
      'machineNew',
      queryParameters: <String, String>{
        if (assetId.isNotEmpty) 'assetId': assetId,
        if (model.isNotEmpty) 'model': model,
        if (serial.isNotEmpty) 'serialNumber': serial,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('nameplate-back'),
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
          'Nameplate / QR',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                Text(
                  'Review recognized text',
                  style: AppTypography.pageTitle,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Capture or pick a photo of the nameplate. The raw text '
                  'is shown for review — every field below is confirmed '
                  'by you before it can reach a record.',
                  style: AppTypography.cardSubtitle
                      .copyWith(color: AppColors.ink500),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const Key('nameplate-camera'),
                        onPressed:
                            _busy ? null : () => _recognize(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Photo'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const Key('nameplate-gallery'),
                        onPressed: _busy
                            ? null
                            : () => _recognize(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
                if (_busy) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_status != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(_status!, style: AppTypography.lightCardSubtitle),
                ],
                if (_rawText != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    key: const Key('nameplate-raw'),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      _rawText!.isEmpty ? '(no text found)' : _rawText!,
                      style: AppTypography.lightCardSubtitle,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                TextFormField(
                  key: const Key('nameplate-model'),
                  controller: _model,
                  decoration: const InputDecoration(
                    labelText: 'Model (as written on the plate)',
                    labelStyle: AppTypography.fieldLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  key: const Key('nameplate-serial'),
                  controller: _serial,
                  decoration: const InputDecoration(
                    labelText: 'Serial number',
                    labelStyle: AppTypography.fieldLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  key: const Key('nameplate-asset-id'),
                  controller: _assetId,
                  decoration: const InputDecoration(
                    labelText: 'Equipment ID (QR payload)',
                    labelStyle: AppTypography.fieldLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  key: const Key('nameplate-confirm'),
                  onPressed: _busy ? null : _confirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                  ),
                  child: Text(
                    'Confirm record',
                    style: AppTypography.actionLabel
                        .copyWith(color: _busy ? AppColors.ink600 : AppColors.white),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Nothing is saved until you confirm — and for a new '
                  'machine, until you review the record in the form.',
                  style: AppTypography.cardSubtitle
                      .copyWith(color: AppColors.ink500),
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
