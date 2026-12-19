/// QR identification for machine labels (Navigation: "Nameplate / QR
/// confirmation is separate").
///
/// Whitelist-only parsing (qr_identity.dart): a `workshop-machine:` payload
/// resolves the stored machine; a `workshop-stock:` payload says so without
/// navigating anywhere; everything else — URLs, foreign QR, corrupted
/// content — is rejected with the exact reason and never opened. Manual
/// entry feeds the same parser, so both paths behave identically.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../data/machine_doctor_repository.dart';
import '../domain/qr_identity.dart';

class MachineScanScreen extends ConsumerStatefulWidget {
  const MachineScanScreen({super.key});

  @override
  ConsumerState<MachineScanScreen> createState() => _MachineScanScreenState();
}

class _MachineScanScreenState extends ConsumerState<MachineScanScreen> {
  MobileScannerController? _controller;
  final TextEditingController _manual = TextEditingController();
  String? _message;
  bool _handled = false;
  bool _manualMode = false;

  @override
  void dispose() {
    _controller?.dispose();
    _manual.dispose();
    super.dispose();
  }

  String _lastAssetId = '';

  Future<void> _resolve(String raw) async {
    if (_handled) {
      return;
    }
    final String trimmed = raw.trim();
    final QrParseResult parsed = parseQrPayload(trimmed);
    final MachineDoctorRepository repo =
        ref.read(machineDoctorRepositoryProvider);
    if (parsed is QrMachineIdentity ||
        (parsed is QrInvalid && trimmed.isNotEmpty)) {
      // Either a real machine payload or a typed bare asset id — the
      // manual field is allowed to hold just the id off the label.
      final String assetId = parsed is QrMachineIdentity
          ? parsed.assetId
          : trimmed;
      final bool bareLooksFine = parsed is QrMachineIdentity ||
          (assetId.length <= 120 &&
              !assetId.contains(RegExp(r'[\s/|]')) &&
              !assetId.contains('://'));
      if (!bareLooksFine) {
        setState(() => _message = (parsed as QrInvalid).reason);
        return;
      }
      _handled = true;
      final MachineRow? machine = await repo.findByAssetId(assetId);
      if (!mounted) {
        return;
      }
      if (machine == null) {
        setState(() {
          _handled = false;
          _lastAssetId = assetId;
          _message = 'No machine with asset ID "$assetId" — add it?';
        });
        return;
      }
      context.pushReplacementNamed(
        'machineDetail',
        pathParameters: <String, String>{'id': machine.id},
      );
      return;
    }
    if (parsed is QrStockIdentity) {
      setState(() {
        _handled = false;
        _message =
            'Inventory label (${parsed.itemId}) — open it from Inventory.';
      });
      return;
    }
    if (parsed is QrUnknownIdentity) {
      setState(() {
        _handled = false;
        _message = 'No ${parsed.kind} found for "${parsed.id}".';
      });
      return;
    }
    if (parsed is QrInvalid) {
      setState(() {
        _handled = false;
        _message = parsed.reason;
      });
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
        leading: IconButton(
          key: const Key('machine-scan-back'),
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
        title: const Text('Scan label', style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                if (!_manualMode) ...<Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 280,
                      child: MobileScanner(
                        key: const Key('machine-scanner'),
                        controller: _controller ??=
                            MobileScannerController(),
                        onDetect: (BarcodeCapture capture) {
                          final String? value =
                              capture.barcodes.firstOrNull?.rawValue;
                          if (value != null && value.isNotEmpty) {
                            _resolve(value);
                          }
                        },
                        errorBuilder:
                            (BuildContext context, MobileScannerException e) {
                          final bool denied =
                              e.errorCode.name == 'permissionDenied';
                          return Container(
                            key: Key(
                              denied
                                  ? 'scanner-permission-denied'
                                  : 'scanner-error',
                            ),
                            color: AppColors.navy900,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  denied
                                      ? Icons.no_photography_outlined
                                      : Icons.error_outline_rounded,
                                  color: AppColors.white,
                                  size: 36,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  denied
                                      ? 'Camera permission is needed to scan. '
                                          'Allow the camera for this app in '
                                          'system settings, or type the asset '
                                          'ID below.'
                                      : 'The camera could not start '
                                          '(${e.errorCode.name}). Type the '
                                          'asset ID below instead.',
                                  style: AppTypography.cardSubtitle
                                      .copyWith(color: AppColors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Point at the machine label. Only this app\'s machine '
                    'and inventory labels are read — other codes are '
                    'ignored and never opened.',
                    style: AppTypography.cardSubtitle
                        .copyWith(color: AppColors.ink500),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (_message != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    key: const Key('scan-message'),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(_message!, style: AppTypography.lightCardSubtitle),
                        if (_message!.startsWith('No machine with asset')) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          FilledButton.tonal(
                            key: const Key('scan-add-machine'),
                            onPressed: () => context.pushNamed(
                              'machineNew',
                              queryParameters: <String, String>{
                                'assetId': _lastAssetId,
                              },
                            ),
                            child: const Text('Add machine'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Manual entry',
                  style: AppTypography.fieldLabel,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const Key('scan-manual'),
                  controller: _manual,
                  decoration: const InputDecoration(
                    labelText: 'Asset ID or full label payload',
                    labelStyle: AppTypography.fieldLabel,
                    filled: true,
                    fillColor: AppColors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                FilledButton(
                  key: const Key('scan-manual-go'),
                  onPressed: () => _resolve(_manual.text),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                  ),
                  child: Text(
                    'Look up',
                    style: AppTypography.actionLabel
                        .copyWith(color: AppColors.white),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  key: const Key('scan-toggle-manual'),
                  onPressed: () =>
                      setState(() => _manualMode = !_manualMode),
                  child: Text(
                    _manualMode ? 'Show camera' : 'Camera unavailable — type instead',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
