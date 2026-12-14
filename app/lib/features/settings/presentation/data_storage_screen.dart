/// Data & Storage — backup, restore, and recovery.
///
/// Reference: `Master_Visual_Design.html` V4 `backup`, `export-preview`,
/// `restore`, `restore-error`, `restore-success`. Those five prototype views are
/// one journey, so here they are **one screen with coherent states** rather than
/// five routes: the header, the card language, the notice and the action button
/// stay put and only the body changes. That is also what keeps Back sensible — a
/// restore halted at validation cannot strand the user on a dead-end route.
///
/// Wording is deliberately concrete about data. A backup contains every project
/// record (including deleted ones, which are still records) and the preferences
/// row; it contains no attachments, calculations or catalogue data because none
/// exist yet.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../backup/domain/backup_format.dart';
import '../application/data_storage_controller.dart';
import 'models/data_storage_controller.dart' as flow;
import 'widgets/settings_header_gear.dart';

class DataStorageScreen extends ConsumerWidget {
  const DataStorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow.DataStorageState state =
        ref.watch(dataStorageControllerProvider);
    final DataStorageController controller =
        ref.read(dataStorageControllerProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(
              title: _titleFor(state.stage),
              onBack: () {
                if (state.stage == flow.DataStorageStage.overview) {
                  context.pop();
                } else {
                  controller.backToOverview();
                }
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.xs,
                  AppSpacing.gutter,
                  AppSpacing.xxl,
                ),
                child: _Body(state: state, controller: controller),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _titleFor(flow.DataStorageStage stage) {
    switch (stage) {
      case flow.DataStorageStage.overview:
      case flow.DataStorageStage.exporting:
        return 'Data & Storage';
      case flow.DataStorageStage.exported:
        return 'Backup saved';
      case flow.DataStorageStage.validating:
      case flow.DataStorageStage.restorePreview:
      case flow.DataStorageStage.restoring:
      case flow.DataStorageStage.restoreDone:
      case flow.DataStorageStage.recovered:
      case flow.DataStorageStage.failed:
        return 'Restore backup';
    }
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    switch (state.stage) {
      case flow.DataStorageStage.overview:
        return _Overview(state: state, controller: controller);
      case flow.DataStorageStage.exporting:
      case flow.DataStorageStage.validating:
      case flow.DataStorageStage.restoring:
        return _Working(state: state);
      case flow.DataStorageStage.exported:
        return _Exported(state: state, controller: controller);
      case flow.DataStorageStage.restorePreview:
        return _RestorePreview(state: state, controller: controller);
      case flow.DataStorageStage.restoreDone:
        return _RestoreDone(
          state: state,
          controller: controller,
          recovered: false,
        );
      case flow.DataStorageStage.recovered:
        return _RestoreDone(
          state: state,
          controller: controller,
          recovered: true,
        );
      case flow.DataStorageStage.failed:
        return _Failed(state: state, controller: controller);
    }
  }
}

// ── Overview ────────────────────────────────────────────────────────────────

class _Overview extends StatelessWidget {
  const _Overview({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _Headline(
          title: 'Keep your data safe',
          subtitle: 'Save or restore a local copy of your workshop records.',
        ),
        const SizedBox(height: AppSpacing.lg),
        _ActionGroup(
          children: <Widget>[
            _ActionRow(
              icon: Icons.download_rounded,
              title: 'Export backup',
              subtitle: 'Choose a local destination',
              onTap: state.busy ? null : controller.exportBackup,
            ),
            const _RowDivider(),
            _ActionRow(
              icon: Icons.upload_rounded,
              title: 'Restore backup',
              subtitle: 'Review a file before restoring',
              onTap: state.busy ? null : controller.chooseBackupToRestore,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _ContentsCard(),
        const SizedBox(height: AppSpacing.lg),
        const _IntegrityNotice(),
        if (state.recoveryAvailable) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          _RecoveryCard(state: state, controller: controller),
        ],
      ],
    );
  }
}

class _ContentsCard extends StatelessWidget {
  const _ContentsCard();

  @override
  Widget build(BuildContext context) {
    return const _Card(
      title: 'What a backup contains',
      children: <Widget>[
        _ValueRow(label: 'Projects', value: 'Every project record'),
        _ValueRow(label: 'Preferences', value: 'Units and onboarding'),
        _ValueRow(label: 'Deleted projects', value: 'Kept, and restored'),
        _ValueRow(
          label: 'Attachments, calculations, parts',
          value: 'None exist yet',
          muted: true,
        ),
        SizedBox(height: AppSpacing.sm),
        Text(
          'A backup is a plain text file. It is not encrypted and it is not '
          'signed: treat it like a document of your workshop records.',
          style: AppTypography.projectMeta,
        ),
      ],
    );
  }
}

class _IntegrityNotice extends StatelessWidget {
  const _IntegrityNotice();

  @override
  Widget build(BuildContext context) {
    return const _Notice(
      text: 'Every backup carries an integrity checksum. Restoring checks it '
          'before anything is changed, so a damaged or edited file is refused '
          'rather than half-applied. The checksum proves the file is intact — '
          'it does not prove who made it, and it does not hide its contents.',
    );
  }
}

class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    final BackupSummary? s = state.recoverySummary;
    final String detail = s == null
        ? 'A recovery copy is on this device.'
        : 'Saved ${_formatDate(s.createdAt)} · ${s.projectCount} '
            '${s.projectCount == 1 ? 'project' : 'projects'} · '
            '${s.hasSettings ? 'preferences' : 'no preferences yet'}';
    return _Card(
      title: 'Recovery copy',
      children: <Widget>[
        Text(
          detail,
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink600),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Taken automatically just before the last restore, kept on this '
          'device only, and replaced by the next restore. It is not a scheduled '
          'backup and it is not off-device.',
          style: AppTypography.projectMeta,
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: state.busy
              ? null
              : () => _confirmRecovery(context, controller, s),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
            foregroundColor: AppColors.navy900,
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.action),
            ),
          ),
          child: const Text('Recover from this copy'),
        ),
      ],
    );
  }

  Future<void> _confirmRecovery(
    BuildContext context,
    DataStorageController controller,
    BackupSummary? summary,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => _DestructiveDialog(
            title: 'Recover this copy?',
            lead: 'Your current projects and preferences will be replaced by '
                'the recovery copy'
                '${summary == null ? '' : ' from ${_formatDate(summary.createdAt)}'}.',
            detail: 'Anything created since that copy was taken will be '
                'removed from the app. The recovery copy is kept, so this can '
                'be attempted again if it is interrupted.',
            confirmLabel: 'Recover',
          ),
        ) ??
        false;
    if (!confirmed) return;
    await controller.confirmRecover();
  }
}

// ── Working ─────────────────────────────────────────────────────────────────

class _Working extends StatelessWidget {
  const _Working({required this.state});

  final flow.DataStorageState state;

  @override
  Widget build(BuildContext context) {
    final String label;
    final String detail;
    switch (state.stage) {
      case flow.DataStorageStage.exporting:
        label = 'Preparing your backup';
        detail = 'Reading every project record and your preferences.';
      case flow.DataStorageStage.validating:
        label = 'Checking the file';
        detail = 'Your data is not being changed.';
      case flow.DataStorageStage.restoring:
        label = 'Restoring';
        detail = 'Saving a recovery copy, then replacing your records in one '
            'step.';
      default:
        label = 'Working';
        detail = '';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.xxl),
        const Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppColors.blue700,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.sectionTitle,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: AppTypography.emptyBody,
        ),
      ],
    );
  }
}

// ── Exported ────────────────────────────────────────────────────────────────

class _Exported extends StatelessWidget {
  const _Exported({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    final BackupSummary? s = state.exportedSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _Headline(
          title: 'Backup saved',
          subtitle: 'Your workshop records were written to the file you chose.',
        ),
        const SizedBox(height: AppSpacing.lg),
        _Card(
          title: state.exportedName ?? 'workshop-backup.mwp',
          children: <Widget>[
            if (s != null) ...<Widget>[
              _ValueRow(label: 'Projects', value: '${s.projectCount}'),
              if (s.deletedProjectCount > 0)
                _ValueRow(
                  label: 'Including deleted',
                  value: '${s.deletedProjectCount}',
                ),
              _ValueRow(
                label: 'Preferences',
                value: s.hasSettings ? 'Included' : 'Not set yet',
              ),
              _ValueRow(label: 'Size', value: flow.formatByteSize(s.bytes)),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Notice(
          text: 'Keep this file somewhere safe. It holds your workshop records '
              'as plain text and is not encrypted.',
        ),
        const SizedBox(height: AppSpacing.xl),
        _PrimaryButton(
          label: 'Done',
          onTap: controller.backToOverview,
        ),
      ],
    );
  }
}

// ── Restore preview ─────────────────────────────────────────────────────────

class _RestorePreview extends StatelessWidget {
  const _RestorePreview({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    final ValidatedBackup? v = state.validated;
    if (v == null) return const SizedBox.shrink();
    final BackupSummary s = v.summary;
    final int existing = state.existingLiveProjects;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _Headline(
          title: 'Review backup',
          subtitle: 'Check what this file holds before replacing anything.',
        ),
        const SizedBox(height: AppSpacing.lg),
        _Card(
          title: state.fileName ?? 'Selected backup',
          children: <Widget>[
            _ValueRow(label: 'Created', value: _formatDate(s.createdAt)),
            _ValueRow(
              label: 'Projects',
              value: '${s.projectCount}'
                  '${s.deletedProjectCount > 0 ? ' (${s.deletedProjectCount} deleted)' : ''}',
            ),
            _ValueRow(
              label: 'Preferences',
              value: s.hasSettings ? 'Included' : 'None in this file',
            ),
            _ValueRow(label: 'Size', value: flow.formatByteSize(s.bytes)),
            const _ValueRow(label: 'Checksum', value: 'Verified'),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _Card(
          title: 'What will change',
          children: <Widget>[
            _ValueRow(
              label: 'Your current projects',
              value: '$existing live ${existing == 1 ? 'project' : 'projects'}',
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              existing == 0
                  ? 'You have no projects yet, so nothing is being removed.'
                  : 'Replacing removes the $existing '
                      '${existing == 1 ? 'project' : 'projects'} you have now and '
                      'puts the file’s ${s.projectCount} '
                      '${s.projectCount == 1 ? 'record' : 'records'} in their place. '
                      'Any project not in this file will no longer appear.',
              style:
                  AppTypography.projectMeta.copyWith(color: AppColors.ink600),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              s.hasSettings
                  ? 'Your Units preference will also be replaced with the one '
                      'in this file.'
                  : 'This file has no preferences, so your preferences row is '
                      'removed and the app falls back to its defaults.',
              style: AppTypography.projectMeta,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Notice(
          text: 'A recovery copy of your current data is saved on this device '
              'before anything is replaced, and kept afterwards.',
        ),
        const SizedBox(height: AppSpacing.xl),
        _PrimaryButton(
          label: existing == 0 ? 'Restore into this app' : 'Replace my data',
          destructive: existing > 0,
          onTap: () => _confirmRestore(context, controller, s, existing),
        ),
        const SizedBox(height: AppSpacing.sm),
        _SecondaryButton(
          label: 'Choose another file',
          onTap: controller.backToOverview,
        ),
      ],
    );
  }

  Future<void> _confirmRestore(
    BuildContext context,
    DataStorageController controller,
    BackupSummary summary,
    int existing,
  ) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => _DestructiveDialog(
            title:
                existing == 0 ? 'Restore this backup?' : 'Replace your data?',
            lead: existing == 0
                ? 'The backup from ${_formatDate(summary.createdAt)} will be '
                    'added to this app.'
                : 'Your $existing current '
                    '${existing == 1 ? 'project' : 'projects'} will be removed and '
                    'replaced by the ${summary.projectCount} '
                    '${summary.projectCount == 1 ? 'record' : 'records'} in the '
                    'backup from ${_formatDate(summary.createdAt)}.',
            detail:
                'A recovery copy of your current data is saved first, so this '
                'can be undone from Data & Storage. Preferences are replaced too.',
            confirmLabel: existing == 0 ? 'Restore' : 'Replace',
          ),
        ) ??
        false;
    if (!confirmed) return;
    await controller.confirmRestore();
  }
}

// ── Restore done ────────────────────────────────────────────────────────────

class _RestoreDone extends StatelessWidget {
  const _RestoreDone({
    required this.state,
    required this.controller,
    required this.recovered,
  });

  final flow.DataStorageState state;
  final DataStorageController controller;
  final bool recovered;

  @override
  Widget build(BuildContext context) {
    final RestoreOutcome? o = state.outcome;
    final int projects = o?.restoredProjects ?? 0;
    final int live = o?.restoredLiveProjects ?? 0;
    final int deleted = o?.restoredDeletedProjects ?? 0;
    final bool settings = o?.restoredSettings ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Headline(
          title: recovered ? 'Recovered' : 'Restored',
          subtitle: projects == 0
              ? 'Your data now matches the ${recovered ? 'recovery copy' : 'backup'}.'
              : 'Your data now matches the ${recovered ? 'recovery copy' : 'backup'}: '
                  '$live live ${live == 1 ? 'project' : 'projects'}'
                  '${deleted > 0 ? ' and $deleted deleted' : ''}.',
        ),
        const SizedBox(height: AppSpacing.lg),
        _Card(
          title: 'What is now in the app',
          children: <Widget>[
            _ValueRow(label: 'Projects', value: '$live live'),
            if (deleted > 0)
              _ValueRow(label: 'Deleted (kept)', value: '$deleted'),
            _ValueRow(
              label: 'Preferences',
              value: settings ? 'Restored' : 'Reset to defaults',
            ),
            if (!recovered && state.recoveryAvailable)
              const _ValueRow(
                label: 'Recovery copy',
                value: 'Kept on this device',
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Notice(
          text: 'Projects, Home, search and your Units setting have been '
              'reloaded from the restored data.',
        ),
        const SizedBox(height: AppSpacing.xl),
        _PrimaryButton(label: 'Done', onTap: controller.backToOverview),
      ],
    );
  }
}

// ── Failed ──────────────────────────────────────────────────────────────────

class _Failed extends StatelessWidget {
  const _Failed({required this.state, required this.controller});

  final flow.DataStorageState state;
  final DataStorageController controller;

  @override
  Widget build(BuildContext context) {
    BackupRejection? rejection;
    if (state.failureReason == BackupFailureReason.invalidBackup &&
        state.rejection != null) {
      for (final BackupRejection r in BackupRejection.values) {
        if (r.name == state.rejection) rejection = r;
      }
    }

    final String title = rejection != null
        ? flow.rejectionTitle(rejection)
        : 'Nothing was changed';
    final String body = rejection != null
        ? flow.rejectionBody(rejection)
        : state.failureReason != null
            ? flow.failureBody(state.failureReason!)
            : 'The operation did not complete.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.dangerBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.report_gmailerrorred_rounded,
              size: 30,
              color: AppColors.danger,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.sectionTitle,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(body, textAlign: TextAlign.center, style: AppTypography.emptyBody),
        const SizedBox(height: AppSpacing.xl),
        _PrimaryButton(
          label: 'Back to Data & Storage',
          onTap: controller.backToOverview,
        ),
      ],
    );
  }
}

// ── Shared pieces ───────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.settingsHeaderHeight,
      child: Stack(
        children: <Widget>[
          const Positioned(right: -34, top: -30, child: SettingsHeaderGear()),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              AppSpacing.smm,
            ),
            child: Row(
              children: <Widget>[
                Semantics(
                  button: true,
                  label: 'Back',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onBack,
                    borderRadius: BorderRadius.circular(AppRadius.thumbWell),
                    child: const SizedBox(
                      width: AppSpacing.minTouchTarget,
                      height: AppSpacing.minTouchTarget,
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 24,
                        color: AppColors.navy900,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      title,
                      style: AppTypography.pageTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // Reserve the same width the Settings header reserves, so the
                // title can never run under the gear.
                const SizedBox(width: AppSizes.settingsGhostReserve),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.xs),
        Text(subtitle, style: AppTypography.pageSubtitle),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // `cardTitle` is white (Home artwork); this is a white card.
          Text(title, style: AppTypography.projectTitle),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: AppTypography.fieldLabel.copyWith(
                color: muted ? AppColors.ink400 : AppColors.ink600,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.fieldValue.copyWith(
                color: muted ? AppColors.ink500 : AppColors.navy900,
                fontWeight: muted ? FontWeight.w600 : FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.statusInfoBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.statusInfoFg,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppTypography.projectMeta.copyWith(
                color: AppColors.navy900,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionGroup extends StatelessWidget {
  const _ActionGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Container(
                width: AppSpacing.settingsIconTile,
                height: AppSpacing.settingsIconTile,
                decoration: BoxDecoration(
                  color: AppColors.surface100,
                  borderRadius:
                      BorderRadius.circular(AppSpacing.settingsIconTileRadius),
                ),
                child: Icon(icon, size: 20, color: AppColors.navy900),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // `cardTitle` is white (Home artwork); this is a white card.
                    Text(title, style: AppTypography.projectTitle),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.projectMeta.copyWith(
                        color: AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.ink400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Divider(height: 1, thickness: 1, color: AppColors.border),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: destructive ? AppColors.danger : AppColors.blue700,
        minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.action),
        ),
        textStyle: AppTypography.actionLabel,
      ),
      child: Text(label),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
        foregroundColor: AppColors.ink700,
      ),
      child: Text(label),
    );
  }
}

/// The destructive confirmation, following the existing delete-project dialog's
/// shape: what will happen, in the user's own terms, with the destructive action
/// visually distinct and Cancel always available.
class _DestructiveDialog extends StatelessWidget {
  const _DestructiveDialog({
    required this.title,
    required this.lead,
    required this.detail,
    required this.confirmLabel,
  });

  final String title;
  final String lead;
  final String detail;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.emptyState),
      ),
      title: Text(title, style: AppTypography.emptyTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(lead, style: AppTypography.emptyBody),
          const SizedBox(height: AppSpacing.smm),
          Text(detail, style: AppTypography.projectMeta),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
            foregroundColor: AppColors.ink600,
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.action),
            ),
          ),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

String _formatDate(DateTime t) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final DateTime local = t.toLocal();
  final String minute = local.minute.toString().padLeft(2, '0');
  final String hour = local.hour.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute';
}
