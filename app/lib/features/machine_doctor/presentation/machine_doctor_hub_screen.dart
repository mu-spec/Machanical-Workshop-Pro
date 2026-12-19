/// mMD — Machine Doctor hub (approved reference crop `08-machine-doctor`).
///
/// Composition is the approved one: back + title + one-line subtitle, the
/// hero render of the cut-away blue motor on blueprint ground, then three
/// white action rows with blue outline icons — Symptom Check, Component
/// Inspection, Maintenance Guide. No diagnostic verdict, no confidence
/// percentage, no health score anywhere on this screen (design authority
/// safety line).
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

class MachineDoctorHubScreen extends StatelessWidget {
  const MachineDoctorHubScreen({super.key});

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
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
          key: const Key('machine-doctor-back'),
          onPressed: () => _back(context),
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Machine Doctor',
                    style: AppTypography.pageTitle
                        .copyWith(color: AppColors.navy900),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Diagnose faults and get practical solutions',
                    style: AppTypography.pageSubtitle
                        .copyWith(color: AppColors.ink500),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // The approved hero artwork (crop 8), shipped as an asset.
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/machine-doctor-hero.webp',
                      key: const Key('machine-doctor-hero'),
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _HubRow(
                    icon: Icons.monitor_heart_outlined,
                    title: 'Symptom Check',
                    subtitle: 'Select a problem and find causes',
                    onTap: () => context.pushNamed('faultTree'),
                  ),
                  const SizedBox(height: AppSpacing.cardGap),
                  _HubRow(
                    icon: Icons.search_rounded,
                    title: 'Component Inspection',
                    subtitle: 'Bearing, seal, belt, coupling etc.',
                    onTap: () => context.pushNamed('inspection'),
                  ),
                  const SizedBox(height: AppSpacing.cardGap),
                  _HubRow(
                    icon: Icons.calendar_month_outlined,
                    title: 'Maintenance Guide',
                    subtitle: 'Service intervals and checklists',
                    onTap: () => context.pushNamed('machineList'),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  // Honest decision-support line from the reference sheet.
                  Text(
                    'Decision support only — no diagnostic verdict, no '
                    'confidence percentage, no health score.',
                    style: AppTypography.lightCardSubtitle
                        .copyWith(color: AppColors.ink500),
                    textAlign: TextAlign.center,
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

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        key: Key('hub-${title.toLowerCase().replaceAll(' ', '-') }'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.lg,
          ),
          child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
            final Widget iconTile = Container(
              width: 44, height: 44,
              decoration: BoxDecoration(color: AppColors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.blue600, width: 1.5)),
              child: Icon(icon, color: AppColors.blue600, size: 24),
            );
            final Widget text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(title, style: AppTypography.lightCardTitle),
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle, style: AppTypography.lightCardSubtitle.copyWith(color: AppColors.ink500)),
            ]);
            if (constraints.maxWidth < 230 || MediaQuery.textScalerOf(context).scale(1) > 1.3) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                Row(children: <Widget>[iconTile, const Spacer(),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.ink400)]),
                const SizedBox(height: AppSpacing.sm), text,
              ]);
            }
            return Row(children: <Widget>[
              iconTile, const SizedBox(width: AppSpacing.lg), Expanded(child: text),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink400),
            ]);
          }),
        ),
      ),
    );
  }
}
