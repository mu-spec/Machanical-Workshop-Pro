/// Shared building blocks for the Phase 03 calculator screens.
///
/// These are tools-local on purpose: nothing here imports another feature's
/// presentation, and every token comes from the verified theme files. The
/// visual language matches the rest of the app — white cards on the canvas
/// hairline border, 48dp touch targets, the single gradient action.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// A white section card with a heading: inputs, results, details, presets.
class CalcSectionCard extends StatelessWidget {
  const CalcSectionCard({
    super.key,
    required this.heading,
    required this.child,
    this.trailing,
    this.headingStyle,
  });

  final String heading;
  final Widget child;
  final Widget? trailing;
  final TextStyle? headingStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0A1930),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  heading,
                  style: headingStyle ?? AppTypography.cardHeading,
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// One numeric entry: label above, text field with a per-field unit selector,
/// error text below. Entered text is never rewritten by this widget.
class CalcInputRow extends StatelessWidget {
  const CalcInputRow({
    super.key,
    required this.label,
    required this.controller,
    required this.unit,
    required this.units,
    required this.onUnitChanged,
    this.errorText,
    this.hint,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String unit;
  final List<String> units;
  final ValueChanged<String> onUnitChanged;
  final String? errorText;
  final String? hint;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.smm),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool stacked = constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
              units.any((String value) => value.length > 5);
          final Widget input = TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.right,
            style: AppTypography.fieldValue,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: hint ?? '—',
              hintStyle: AppTypography.fieldLabel.copyWith(color: AppColors.ink400),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.smm,
              ),
              filled: true,
              fillColor: AppColors.white,
              errorText: errorText,
              errorStyle: AppTypography.fieldError,
              border: _border(AppColors.border),
              enabledBorder: _border(AppColors.border),
              focusedBorder: _border(AppColors.blue600),
              errorBorder: _border(AppColors.danger),
              focusedErrorBorder: _border(AppColors.danger),
            ),
          );
          final Widget? unitControl = units.length > 1
              ? _UnitSelector(unit: unit, units: units, onChanged: onUnitChanged)
              : units.length == 1
                  ? Text(unit, style: AppTypography.unitChip)
                  : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(label, style: AppTypography.fieldLabel),
              const SizedBox(height: 4),
              if (stacked && unitControl != null) ...<Widget>[
                input,
                const SizedBox(height: AppSpacing.sm),
                Align(alignment: Alignment.centerLeft,
                  child: units.length > 1
                      ? SizedBox(width: double.infinity, child: unitControl)
                      : unitControl),
              ] else
                Row(children: <Widget>[
                  Expanded(child: input),
                  if (unitControl != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    if (units.length > 1)
                      SizedBox(width: 92, child: unitControl)
                    else
                      unitControl,
                  ],
                ]),
            ],
          );
        },
      ),
    );
  }

  OutlineInputBorder _border(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
      borderSide: BorderSide(color: color),
    );
  }
}

class _UnitSelector extends StatelessWidget {
  const _UnitSelector({
    required this.unit,
    required this.units,
    required this.onChanged,
  });

  final String unit;
  final List<String> units;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: units.contains(unit) ? unit : units.first,
      isExpanded: true,
      style: AppTypography.unitChip.copyWith(color: AppColors.navy900),
      dropdownColor: AppColors.white,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.smm,
        ),
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
          borderSide: const BorderSide(color: AppColors.blue600),
        ),
      ),
      items: <DropdownMenuItem<String>>[
        for (final String u in units)
          DropdownMenuItem<String>(
            value: u,
            child: Text(u, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (String? value) {
        if (value != null) onChanged(value);
      },
    );
  }
}

/// A select rendered as a row of pills (mode, arrangement, …).
class CalcSelectRow extends StatelessWidget {
  const CalcSelectRow({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final String label;
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.smm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(label, style: AppTypography.fieldLabel),
          const SizedBox(height: 6),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final String option in options)
                _SelectPill(
                  label: option,
                  selected: option == value,
                  onTap: () => onChanged(option),
                ),
            ],
          ),
          if (errorText != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(errorText!, style: AppTypography.fieldError),
          ],
        ],
      ),
    );
  }
}

class _SelectPill extends StatelessWidget {
  const _SelectPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        child: Container(
          // 48dp target: the pill is the control, not a decorative chip.
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.optionChipPadH,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue600 : AppColors.white,
            borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            border: Border.all(
              color: selected ? AppColors.blue600 : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.segment.copyWith(
              color: selected ? AppColors.white : AppColors.ink700,
            ),
          ),
        ),
      ),
    );
  }
}

/// The single gradient action (Calculate / Save …).
class CalcPrimaryButton extends StatelessWidget {
  const CalcPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.calculate_outlined,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bool active = enabled && onPressed != null;
    final VoidCallback? handler = active ? onPressed : null;
    return Semantics(
      button: true,
      enabled: active,
      label: label,
      child: InkWell(
        onTap: handler,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.onboardingActionHeight),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.smm),
            decoration: BoxDecoration(
              gradient: active ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppColors.actionTop, AppColors.actionBottom],
              ) : null,
              color: active ? null : AppColors.surface100,
              borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
              boxShadow: active ? <BoxShadow>[
                BoxShadow(
                  color: AppColors.actionBottom.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ] : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, color: active ? AppColors.white : AppColors.ink600, size: 20),
                const SizedBox(width: AppSpacing.smm),
                Flexible(child: Text(label,
                    textAlign: TextAlign.center,
                    style: AppTypography.actionLabel.copyWith(
                        color: active ? AppColors.white : AppColors.ink600))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One result line: label left, value + unit right.
class CalcResultRow extends StatelessWidget {
  const CalcResultRow({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.primary = false,
  });

  final String label;
  final String value;
  final String unit;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final String display = unit.isEmpty || unit == '1'
        ? value : unit == '%' ? '$value%' : '$value $unit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: LayoutBuilder(builder: (BuildContext context, BoxConstraints c) {
        final bool stacked = c.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final Widget labelText = Text(label,
          style: primary ? AppTypography.detailLabel
              : AppTypography.detailLabel.copyWith(
                  color: AppColors.ink600, fontWeight: FontWeight.w500));
        final Widget valueText = Text(display,
          textAlign: stacked ? TextAlign.start : TextAlign.right,
          style: primary ? AppTypography.detailValue.copyWith(
              fontSize: 18, color: AppColors.blue800) : AppTypography.detailValue);
        return stacked
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[labelText, const SizedBox(height: 4), valueText])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Expanded(child: labelText), const SizedBox(width: AppSpacing.sm),
                Flexible(child: valueText),
              ]);
      }),
    );
  }

}

/// An honest notice: [kind] picks the palette — warnings are amber, engine
/// issues are red, notes are neutral blue. Never used as decoration.
class CalcNoticeCard extends StatelessWidget {
  const CalcNoticeCard({
    super.key,
    required this.title,
    required this.lines,
    this.kind = CalcNoticeKind.note,
  });

  final String title;
  final List<String> lines;
  final CalcNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (kind) {
      CalcNoticeKind.warning => (
          AppColors.statusWarningBg,
          AppColors.statusWarningFg,
          Icons.warning_amber_rounded,
        ),
      CalcNoticeKind.issue => (
          AppColors.dangerBg,
          AppColors.danger,
          Icons.error_outline_rounded,
        ),
      CalcNoticeKind.note => (
          AppColors.statusInfoBg,
          AppColors.statusInfoFg,
          Icons.info_outline_rounded,
        ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.fieldLabel.copyWith(color: fg),
                ),
              ),
            ],
          ),
          for (final String line in lines) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              line,
              style: AppTypography.availabilityBody.copyWith(color: fg),
            ),
          ],
        ],
      ),
    );
  }
}

enum CalcNoticeKind { note, warning, issue }

/// A small chip for versions and verification status.
class CalcTag extends StatelessWidget {
  const CalcTag({super.key, required this.label, this.tone = CalcTagTone.neutral});

  final String label;
  final CalcTagTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      CalcTagTone.neutral => (AppColors.surface100, AppColors.ink600),
      CalcTagTone.info => (AppColors.statusInfoBg, AppColors.statusInfoFg),
      CalcTagTone.success => (
          AppColors.statusSuccessBg,
          AppColors.statusSuccessFg,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSizes.statusChipHeight / 2),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(label, style: AppTypography.statusChip.copyWith(color: fg)),
    );
  }
}

enum CalcTagTone { neutral, info, success }

/// A definition line inside the details sections (assumptions, sources…).
class CalcBulletLine extends StatelessWidget {
  const CalcBulletLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 8, right: 9),
            width: 10,
            height: 2,
            decoration: const BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.all(Radius.circular(1)),
            ),
          ),
          Expanded(
            child: Text(text, style: AppTypography.capabilityItem),
          ),
        ],
      ),
    );
  }
}
