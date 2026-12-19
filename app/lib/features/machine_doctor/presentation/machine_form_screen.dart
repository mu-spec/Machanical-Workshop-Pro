/// mmachine-edit — add / edit an equipment record (m62's primary action).
///
/// Fields are exactly the approved set: name, manufacturer, model, serial
/// number, location — plus the stable asset id (the QR payload key) and
/// family. Nothing here is inferred: values are typed or pasted from a
/// confirmed nameplate/QR capture, and saving runs the explicit
/// "Review record" step before the write.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../data/machine_doctor_repository.dart';

class MachineFormScreen extends ConsumerStatefulWidget {
  const MachineFormScreen({super.key, this.editId});

  /// Non-null = edit this machine (mmachine-edit), null = add.
  final String? editId;

  @override
  ConsumerState<MachineFormScreen> createState() => _MachineFormScreenState();
}

class _MachineFormScreenState extends ConsumerState<MachineFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _assetId;
  late final TextEditingController _name;
  late final TextEditingController _manufacturer;
  late final TextEditingController _model;
  late final TextEditingController _serial;
  late final TextEditingController _location;
  late final TextEditingController _ratedPower;
  late final TextEditingController _notes;
  String? _family;
  String? _assetIdError;
  bool _saving = false;

  bool get _isEdit => widget.editId != null;

  @override
  void initState() {
    super.initState();
    final Map<String, String> prefill = _prefillOf();
    _assetId = TextEditingController(text: prefill['assetId'] ?? '');
    _name = TextEditingController(text: prefill['name'] ?? '');
    _manufacturer = TextEditingController(text: prefill['manufacturer'] ?? '');
    _model = TextEditingController(text: prefill['model'] ?? '');
    _serial = TextEditingController(text: prefill['serialNumber'] ?? '');
    _location = TextEditingController(text: prefill['location'] ?? '');
    _ratedPower = TextEditingController(text: prefill['ratedPower'] ?? '');
    _notes = TextEditingController(text: '');
    _family = prefill['family'];
    if (_isEdit) {
      _load();
    }
  }

  Map<String, String> _prefillOf() {
    // Populated by the nameplate/QR confirmation screens (never auto-saved
    // there — this form is where the user confirms the record).
    final Object? raw = GoRouterState.of(context).uri.queryParameters;
    if (raw is Map<String, String>) {
      return raw;
    }
    return <String, String>{};
  }

  Future<void> _load() async {
    final MachineRow? row = await ref
        .read(machineDoctorRepositoryProvider)
        .findById(widget.editId!);
    if (row == null || !mounted) {
      return;
    }
    setState(() {
      _assetId.text = row.assetId;
      _name.text = row.name;
      _manufacturer.text = row.manufacturer;
      _model.text = row.model;
      _serial.text = row.serialNumber;
      _location.text = row.location;
      _ratedPower.text = row.ratedPower;
      _notes.text = row.notes;
      _family = row.family;
    });
  }

  @override
  void dispose() {
    _assetId.dispose();
    _name.dispose();
    _manufacturer.dispose();
    _model.dispose();
    _serial.dispose();
    _location.dispose();
    _ratedPower.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _reviewAndSave() async {
    if (!_formKey.currentState!.validate() || _family == null) {
      if (_family == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Choose an equipment family.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    // "Review record" — the approved primary action shows the record back
    // to the user before anything is written.
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(_isEdit ? 'Review changes' : 'Review record'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Asset ID: ${_assetId.text.trim()}'),
            Text('Name: ${_name.text.trim()}'),
            Text('Family: $_family'),
            if (_manufacturer.text.trim().isNotEmpty)
              Text('Manufacturer: ${_manufacturer.text.trim()}'),
            if (_model.text.trim().isNotEmpty)
              Text('Model: ${_model.text.trim()}'),
            if (_serial.text.trim().isNotEmpty)
              Text('Serial: ${_serial.text.trim()}'),
            if (_location.text.trim().isNotEmpty)
              Text('Location: ${_location.text.trim()}'),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'QR and nameplate values are only stored when they appear '
              'here — confirmation is required, nothing is saved '
              'automatically.',
              style: AppTypography.lightCardSubtitle,
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            key: const Key('machine-form-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isEdit ? 'Save changes' : 'Save record'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _saving = true);
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    try {
      if (_isEdit) {
        await repo.updateMachine(
          widget.editId!,
          assetId: _assetId.text.trim(),
          name: _name.text.trim(),
          family: _family!,
          manufacturer: _manufacturer.text.trim(),
          model: _model.text.trim(),
          serialNumber: _serial.text.trim(),
          location: _location.text.trim(),
          ratedPower: _ratedPower.text.trim(),
          notes: _notes.text.trim(),
        );
      } else {
        await repo.createMachine(
          assetId: _assetId.text.trim(),
          name: _name.text.trim(),
          family: _family!,
          manufacturer: _manufacturer.text.trim(),
          model: _model.text.trim(),
          serialNumber: _serial.text.trim(),
          location: _location.text.trim(),
          ratedPower: _ratedPower.text.trim(),
          notes: _notes.text.trim(),
        );
      }
      if (!mounted) {
        return;
      }
      context.pop();
    } on DuplicateAssetIdException {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _assetIdError = 'That asset ID already exists — it must be unique.';
      });
      _formKey.currentState!.validate();
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The record could not be saved. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.pushNamed('machineList');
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
        title: Text(
          _isEdit ? 'Edit equipment' : 'Add machine',
          style: AppTypography.sectionTitle,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                children: <Widget>[
                  Text('Asset ID (encoded on the QR label) — required', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-asset-id'),
                    controller: _assetId,
                    decoration: InputDecoration(
                      labelText: 'Asset ID (encoded on the QR label)',
                      labelStyle: AppTypography.fieldLabel,
                      errorText: _assetIdError,
                    ),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Asset ID is required.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Machine name — required', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-name'),
                    controller: _name,
                    decoration: InputDecoration(
                      labelText: 'Machine name',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Name is required.';
                      }
                      if (value.trim().length > 120) {
                        return 'Maximum 120 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Equipment family — required', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                      itemHeight: null,
                      isDense: false,
                      isExpanded: true,
                    key: const Key('machine-field-family'),
                    initialValue: _family,
                    decoration: InputDecoration(
                      labelText: 'Equipment family',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: 'pump',
                        child: Text('Pumps'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'compressor',
                        child: Text('Compressors'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'fan',
                        child: Text('Fans'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'gearbox',
                        child: Text('Gearboxes'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'conveyor',
                        child: Text('Conveyors'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'hydraulic',
                        child: Text('Hydraulic equipment'),
                      ),
                    ],
                    onChanged: (String? value) =>
                        setState(() => _family = value),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Manufacturer — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-manufacturer'),
                    controller: _manufacturer,
                    decoration: InputDecoration(
                      labelText: 'Manufacturer',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Model — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-model'),
                    controller: _model,
                    decoration: InputDecoration(
                      labelText: 'Model',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Serial number — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-serial'),
                    controller: _serial,
                    decoration: InputDecoration(
                      labelText: 'Serial number',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Location — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-location'),
                    controller: _location,
                    decoration: InputDecoration(
                      labelText: 'Location',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Rated power (as written on nameplate) — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-rated-power'),
                    controller: _ratedPower,
                    decoration: InputDecoration(
                      labelText: 'Rated power (as written on nameplate)',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Notes — optional', style: AppTypography.fieldLabel),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    key: const Key('machine-field-notes'),
                    controller: _notes,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Notes',
                      labelStyle: AppTypography.fieldLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton(
                    key: const Key('machine-form-review'),
                    onPressed: _saving ? null : _reviewAndSave,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.lg,
                      ),
                    ),
                    child: Text(
                      _isEdit ? 'Review & save changes' : 'Review record',
                      style: AppTypography.actionLabel
                          .copyWith(color: _saving ? AppColors.ink600 : AppColors.white),
                    ),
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
