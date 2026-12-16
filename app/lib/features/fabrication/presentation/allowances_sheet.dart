/// m44 — allowances: only the controls that apply to this family.
///
/// * Seam: offered for F01–F04 (`seamApplies`), hidden otherwise.
/// * Bend/K-factor: not applicable anywhere in Phase 04 — shown as the
///   approved explanatory note, never as a dead input.
/// * Kerf: recorded as metadata only — the switch states plainly that it
///   is never folded into the geometry in this phase.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/allowances/allowance_rules.dart';
import '../domain/pattern/pattern_dto.dart';

class AllowancesSheet extends StatelessWidget {
  const AllowancesSheet({
    required this.familyId,
    required this.allowances,
    required this.onChanged,
    super.key,
  });

  final String familyId;
  final AllowanceSet allowances;
  final ValueChanged<AllowanceSet> onChanged;

  @override
  Widget build(BuildContext context) {
    final FabricationFamilyRules rules = familyRulesById(familyId);
    final bool seam = rules.seamApplies;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Allowances', style: AppTypography.cardHeading),
          const SizedBox(height: AppSpacing.sm),
          if (seam) ...<Widget>[
            SwitchListTile(
              key: const Key('seam-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Seam lap (weld overlap)',
                style: AppTypography.fieldLabel,
              ),
              subtitle: Text(
                kSeamLapNote,
                style: AppTypography.projectMeta?.copyWith(
                  color: AppColors.ink500,
                ),
              ),
              value: allowances.seamEnabled,
              onChanged: (bool v) => onChanged(AllowanceSet(
                seamEnabled: v,
                seamOverlapM: allowances.seamOverlapM,
                kerfM: allowances.kerfM,
                contourAdjustments: v && allowances.seamOverlapM > 0
                    ? const <String>['seam']
                    : const <String>[],
              )),
            ),
            if (allowances.seamEnabled)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xs),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 96,
                      child: TextFormField(
                        key: const Key('seam-overlap'),
                        initialValue:
                            (allowances.seamOverlapM * 1000)
                                .toStringAsFixed(1),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Overlap (mm)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onFieldSubmitted: (String text) {
                          final double mm = double.tryParse(text.trim()) ?? 0;
                          onChanged(AllowanceSet(
                            seamEnabled: true,
                            seamOverlapM: mm > 0 ? mm / 1000 : 0,
                            kerfM: allowances.kerfM,
                            contourAdjustments:
                                mm > 0 ? const <String>['seam'] : const <String>[],
                          ));
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Added once to the development (not per unit length).',
                        style: AppTypography.projectMeta?.copyWith(
                          color: AppColors.ink500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
          ],
          SwitchListTile(
            key: const Key('kerf-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text('Kerf (recorded only)', style: AppTypography.fieldLabel),
            subtitle: Text(
              '${kKerfMetadataNote} — value: '
              '${(allowances.kerfM * 1000).toStringAsFixed(2)} mm.',
              style: AppTypography.projectMeta?.copyWith(color: AppColors.ink500),
            ),
            value: allowances.kerfM > 0,
            onChanged: (bool v) => onChanged(AllowanceSet(
              seamEnabled: allowances.seamEnabled,
              seamOverlapM: allowances.seamOverlapM,
              kerfM: v ? 0.001 : 0,
            )),
          ),
          const Divider(height: AppSpacing.lg),
          Text(
            'Not applicable to this family in Phase 04',
            style: AppTypography.fieldSectionLabel,
          ),
          const SizedBox(height: 4),
          Text(
            kBendNotApplicableNote,
            style: AppTypography.projectMeta?.copyWith(color: AppColors.ink500),
          ),
          if (rules.seamNote != null && rules.seamNote!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              rules.seamNote!,
              style: AppTypography.projectMeta?.copyWith(color: AppColors.ink600),
            ),
          ],
        ],
      ),
    );
  }
}
