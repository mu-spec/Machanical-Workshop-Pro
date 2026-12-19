/// m60 — Fault tree runner entry: pick equipment family + symptom, start a
/// preserved investigation.
///
/// The symptom list is the approved content's categories (example set, not
/// an exhaustive taxonomy). The safety line is shown before anything else:
/// isolate hazardous energy before inspection, no live unsafe tests. This
/// screen records a choice — it never offers a diagnosis.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/knowledge_types.dart';

class FaultTreeScreen extends ConsumerStatefulWidget {
  const FaultTreeScreen({super.key, this.machineId});

  /// When set, the investigation is pinned to that machine and its family
  /// is preselected.
  final String? machineId;

  @override
  ConsumerState<FaultTreeScreen> createState() => _FaultTreeScreenState();
}

class _FaultTreeScreenState extends ConsumerState<FaultTreeScreen> {
  EquipmentFamily? _family;
  SymptomCategory? _symptom;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    if (widget.machineId != null) {
      Future<void>(() async {
        final row = await ref
            .read(machineDoctorRepositoryProvider)
            .findById(widget.machineId!);
        if (row != null && mounted) {
          setState(() {
            _family ??= EquipmentFamily.values.firstWhere(
              (EquipmentFamily f) => f.name == row.family,
              orElse: () => EquipmentFamily.pump,
            );
          });
        }
      });
    }
  }

  Future<void> _continue() async {
    if (_family == null || _symptom == null || _starting) {
      return;
    }
    setState(() => _starting = true);
    final row = await ref
        .read(machineDoctorRepositoryProvider)
        .createInvestigation(
          machineId: widget.machineId,
          family: _family!.name,
          symptom: _symptom!.name,
          title: '${_symptom!.label} — ${_family!.label}',
        );
    if (!mounted) {
      return;
    }
    context.pushReplacementNamed(
      'causes',
      pathParameters: <String, String>{'id': row.id},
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
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('fault-tree-back'),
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
        title: const Text('Symptom check', style: AppTypography.sectionTitle),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                Text('What is the problem?', style: AppTypography.pageTitle),
                const SizedBox(height: AppSpacing.sm),
                // Approved safety framing, shown before any question.
                Container(
                  key: const Key('fault-tree-safety'),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7E8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF0C36D)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.statusWarningFg,
                        size: 20,
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Isolate hazardous energy before inspection; no '
                          'live unsafe tests.',
                          style: AppTypography.warningBody,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('Equipment family', style: AppTypography.fieldLabel),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: <Widget>[
                    for (final EquipmentFamily f in EquipmentFamily.values)
                      ChoiceChip(
                        label: Text(f.label),
                        selected: _family == f,
                        selectedColor: AppColors.folderChipBottom,
                        checkmarkColor: AppColors.blue600,
                        onSelected: (_) => setState(() => _family = f),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('Symptom', style: AppTypography.fieldLabel),
                const SizedBox(height: AppSpacing.sm),
                for (final SymptomCategory s in SymptomCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Material(
                      color: AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _symptom == s
                              ? AppColors.blue600
                              : AppColors.border,
                          width: _symptom == s ? 1.5 : 1,
                        ),
                      ),
                      child: InkWell(
                        key: Key('symptom-${s.name}'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _symptom = s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                _symptom == s
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: _symptom == s
                                    ? AppColors.blue600
                                    : AppColors.ink400,
                                size: 20,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  s.label,
                                  style: AppTypography.optionTitle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  key: const Key('fault-tree-continue'),
                  onPressed:
                      _family != null && _symptom != null && !_starting
                          ? _continue
                          : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue600,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                  ),
                  child: Text(
                    'Continue',
                    style:
                        AppTypography.actionLabel.copyWith(
                          color: _family != null && _symptom != null && !_starting
                              ? AppColors.white : AppColors.ink600),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Guided questions follow. Possible causes are decision '
                  'support only — never a confirmed diagnosis.',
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
