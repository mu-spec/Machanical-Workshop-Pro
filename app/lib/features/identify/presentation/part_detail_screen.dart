/// m23 — Part detail & provenance, plus saving, notes and associations.
///
/// Reference: Screen_Specifications m23 (detail, "Save to project"). The
/// screen is addressable by stable catalogue id, so a saved reference whose
/// record still exists reopens the same view; a retired record shows the
/// honest "not in the current bundle" state instead of a fabricated page —
/// the saved snapshot stays readable in Library.
///
/// Rules implemented:
///
///  * provenance is always on screen: source document, publisher, locator,
///    verification status, per-record review note;
///  * explicitly-unavailable data says so (no unverified load/speed ratings,
///    ever — the catalogue does not hold them);
///  * saving writes a snapshot under the current bundle version; the note is
///    editable without touching the snapshot; associations list and remove
///    individually (never silently dropped).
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
import '../../../data/database/app_database.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../catalog/domain/catalog_record.dart';
import '../application/saved_parts.dart';
import '../domain/identify_types.dart';
import 'identify_widgets.dart';
import 'matches_screen.dart' show showSaveToProjectSheet;

class PartDetailScreen extends ConsumerStatefulWidget {
  const PartDetailScreen({super.key, required this.partId});

  final String partId;

  @override
  ConsumerState<PartDetailScreen> createState() => _PartDetailScreenState();
}

class _PartDetailScreenState extends ConsumerState<PartDetailScreen> {
  late final TextEditingController _note;
  bool _noteDirty = false;
  bool _savingNote = false;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNote());
  }

  Future<void> _loadNote() async {
    final SavedPartRow? saved =
        await ref.read(appDatabaseProvider).getSavedPartByPartId(widget.partId);
    if (saved != null && mounted) {
      _note.text = saved.note ?? '';
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _saveNote(SavedPartRow saved) async {
    if (_savingNote) return;
    setState(() => _savingNote = true);
    try {
      final String? text =
          _note.text.trim().isEmpty ? null : _note.text.trim();
      await ref.read(appDatabaseProvider).updateSavedPartNote(
            id: saved.id,
            note: text,
            now: DateTime.now(),
          );
      if (mounted) setState(() => _noteDirty = false);
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  Future<void> _saveToProject(CatalogRecord record) async {
    final RankedCandidate candidate = RankedCandidate(
      record: record,
      quality: MatchQuality.exact,
      deltaMm: 0,
      reasons: const <String>[],
    );
    await showSaveToProjectSheet(context, candidate);
    ref.invalidate(savedByPartIdProvider(widget.partId));
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CatalogImportOutcome> seed =
        ref.watch(catalogueSeedProvider);

    return seed.when(
      loading: () => _shell(const IdentifyLoading()),
      error: (Object e, StackTrace _) =>
          _shell(CatalogueErrorState(message: '$e', onRetry: () {})),
      data: (CatalogImportOutcome outcome) {
        if (!outcome.isSuccess) {
          return _shell(CatalogueErrorState(
            message: outcome.error ?? 'unavailable',
            onRetry: () => ref.invalidate(catalogueSeedProvider),
          ));
        }
        return FutureBuilder<CatalogRecord?>(
          future: ref.read(catalogRepositoryProvider).recordById(widget.partId),
          builder: (BuildContext context,
              AsyncSnapshot<CatalogRecord?> snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return _shell(const IdentifyLoading());
            }
            final CatalogRecord? record = snapshot.data;
            if (record == null) {
              return _shell(_RetiredRecordState(partId: widget.partId));
            }
            return _shell(_RecordDetail(
              record: record,
              onEditSearch: () {
                final String family = record.family.storageValue;
                context.push(switch (family) {
                  'bearing' => AppRoutes.identifyBearings,
                  'fastener' => AppRoutes.identifyFasteners,
                  'seal' => AppRoutes.identifySeals,
                  'belt' => AppRoutes.identifyBelts,
                  _ => AppRoutes.identifyFittings,
                });
              },
              onSave: () => _saveToProject(record),
              noteController: _note,
              noteDirty: _noteDirty,
              onNoteChanged: () => setState(() => _noteDirty = true),
              onSaveNote: (SavedPartRow saved) => _saveNote(saved),
              savingNote: _savingNote,
            ));
          },
        );
      },
    );
  }

  Widget _shell(Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IdentifyHeader(
          title: 'Part detail',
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
            child: child,
          ),
        ),
      ],
    );
  }
}

class _RecordDetail extends ConsumerWidget {
  const _RecordDetail({
    required this.record,
    required this.onEditSearch,
    required this.onSave,
    required this.noteController,
    required this.noteDirty,
    required this.onNoteChanged,
    required this.onSaveNote,
    required this.savingNote,
  });

  final CatalogRecord record;
  final VoidCallback onEditSearch;
  final VoidCallback onSave;
  final TextEditingController noteController;
  final bool noteDirty;
  final VoidCallback onNoteChanged;
  final Future<void> Function(SavedPartRow saved) onSaveNote;
  final bool savingNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SavedPartRow?> savedAsync =
        ref.watch(savedByPartIdProvider(record.id));
    final AsyncValue<CatalogSourceRow?> sourceFuture = ref.watch(
      FutureProvider<CatalogSourceRow?>((Ref ref) =>
          ref.watch(catalogRepositoryProvider).source(record.sourceId)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(AppSpacing.optionChipRadius),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Image.asset(
                    'assets/images/tools/part-identifier.webp',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.settings_suggest_outlined,
                      color: AppColors.ink500,
                      size: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(record.designation,
                        style: AppTypography.projectTitle.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        )),
                    const SizedBox(height: 2),
                    Text(record.description, style: AppTypography.projectMeta),
                    if (record.variantSuffix != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Closure / variant: ${record.variantSuffix}',
                        style: AppTypography.projectMeta.copyWith(
                          color: AppColors.blue700,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${record.family.label} · ${record.subtype}',
                      style: AppTypography.projectMeta
                          .copyWith(color: AppColors.ink500, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const IdentifySectionTitle('Dimensions (catalogue)'),
        _DimensionsTable(record: record),
        if (record.reviewNote != null) ...<Widget>[
          const IdentifySectionTitle('Notes'),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.statusWarningBg,
              borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            ),
            child: Text(
              record.reviewNote!,
              style: AppTypography.projectMeta
                  .copyWith(color: AppColors.ink600, fontSize: 13),
            ),
          ),
        ],
        const IdentifySectionTitle('Explicitly unavailable'),
        Text(
          'Load ratings, limiting speeds, clearance class, material '
          'specification and temperature/fluid/pressure limits are '
          'manufacturer-specific and are NOT compiled in this catalogue — '
          'they are never shown as numbers here. Check the maker\'s own '
          'catalogue for the exact variant.',
          style: AppTypography.projectMeta.copyWith(color: AppColors.ink600),
        ),
        const IdentifySectionTitle('Source & verification'),
        sourceFuture.when(
          loading: () => Text('Loading source…',
              style: AppTypography.projectMeta),
          error: (Object e, StackTrace _) => Text('Source unavailable ($e)',
              style: AppTypography.projectMeta),
          data: (CatalogSourceRow? s) => s == null
              ? Text('Source record missing — report this.',
                  style: AppTypography.projectMeta)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(s.documentRef, style: AppTypography.projectTitle),
                    const SizedBox(height: 2),
                    Text(
                      s.publisher +
                          (s.edition != null ? ' · edition ${s.edition}' : ''),
                      style: AppTypography.projectMeta,
                    ),
                    if (record.sourceLocator != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        'Locator: ${record.sourceLocator}',
                        style: AppTypography.projectMeta,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.optionChipPadH,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: record.verificationStatus ==
                                VerificationStatus.technicallySignedOff
                            ? AppColors.statusSuccessBg
                            : AppColors.statusInfoBg,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.optionChipRadius,
                        ),
                      ),
                      child: Text(
                        record.verificationStatus ==
                                VerificationStatus.technicallySignedOff
                            ? 'Technically signed off'
                            : 'Source-reviewed (no technical sign-off yet)',
                        style: AppTypography.projectMeta.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: record.verificationStatus ==
                                  VerificationStatus.technicallySignedOff
                              ? AppColors.statusSuccessFg
                              : AppColors.statusInfoFg,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      s.licenseNote,
                      style: AppTypography.projectMeta.copyWith(
                        fontSize: 12,
                        color: AppColors.ink500,
                      ),
                    ),
                  ],
                ),
        ),
        const IdentifySectionTitle('Save'),
        savedAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (Object e, StackTrace _) => Text('Saved state unavailable ($e)',
              style: AppTypography.projectMeta),
          data: (SavedPartRow? saved) => saved == null
              ? PrimaryActionButton(
                  label: 'Save to project',
                  icon: Icons.bookmark_add_outlined,
                  onPressed: onSave,
                )
              : _SavedPanel(
                  saved: saved,
                  record: record,
                  noteController: noteController,
                  noteDirty: noteDirty,
                  onNoteChanged: onNoteChanged,
                  onSaveNote: onSaveNote,
                  savingNote: savingNote,
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: onEditSearch,
          icon: const Icon(Icons.search_rounded, size: 18),
          label: const Text('Edit search'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.blue700,
            side: const BorderSide(color: AppColors.blue600),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(AppSpacing.optionChipRadius),
            ),
          ),
        ),
      ],
    );
  }
}

class _SavedPanel extends ConsumerWidget {
  const _SavedPanel({
    required this.saved,
    required this.record,
    required this.noteController,
    required this.noteDirty,
    required this.onNoteChanged,
    required this.onSaveNote,
    required this.savingNote,
  });

  final SavedPartRow saved;
  final CatalogRecord record;
  final TextEditingController noteController;
  final bool noteDirty;
  final VoidCallback onNoteChanged;
  final Future<void> Function(SavedPartRow saved) onSaveNote;
  final bool savingNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ProjectRow>> projects =
        ref.watch(projectsForSavedPartProvider(saved.id));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.statusSuccessBg,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.bookmark_rounded,
                  color: AppColors.statusSuccessFg, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Saved to your references '
                  '(catalogue v${saved.catalogueVersion})',
                  style: AppTypography.projectTitle.copyWith(
                    color: AppColors.statusSuccessFg,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Note', style: AppTypography.projectMeta),
          const SizedBox(height: AppSpacing.xxs),
          TextFormField(
            controller: noteController,
            onChanged: (_) => onNoteChanged(),
            maxLines: 2,
            style: AppTypography.projectMeta,
            decoration: InputDecoration(
              hintText: 'Why you saved this, where it goes…',
              hintStyle:
                  AppTypography.projectMeta.copyWith(color: AppColors.ink400),
              isDense: true,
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
            ),
          ),
          if (noteDirty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: savingNote ? null : () => onSaveNote(saved),
                child: savingNote
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save note'),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text('Attached projects', style: AppTypography.projectMeta),
          projects.when(
            loading: () => const SizedBox.shrink(),
            error: (Object e, StackTrace _) => Text('Unavailable ($e)',
                style: AppTypography.projectMeta),
            data: (List<ProjectRow> list) => list.isEmpty
                ? Text(
                    'Not attached to a project yet.',
                    style: AppTypography.projectMeta
                        .copyWith(color: AppColors.ink500),
                  )
                : Column(
                    children: <Widget>[
                      for (final ProjectRow p in list)
                        Row(
                          children: <Widget>[
                            const Icon(Icons.folder_open_rounded,
                                size: 16, color: AppColors.ink600),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(p.name,
                                  style: AppTypography.projectMeta),
                            ),
                            IconButton(
                              tooltip: 'Remove association',
                              icon: const Icon(Icons.link_off_rounded,
                                  size: 18, color: AppColors.ink500),
                              onPressed: () => ref
                                  .read(appDatabaseProvider)
                                  .detachSavedPartFromProject(
                                    projectId: p.id,
                                    savedPartId: saved.id,
                                  ),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _DimensionsTable extends StatelessWidget {
  const _DimensionsTable({required this.record});

  final CatalogRecord record;

  @override
  Widget build(BuildContext context) {
    final CatalogDimensions d = record.dimensions;
    final List<(String, double?, String)> rows = <(String, double?, String)>[
      ('d · inner diameter', d.boreM, 'mm'),
      ('D · outer diameter', d.outerM, 'mm'),
      ('B · width', d.widthM, 'mm'),
      ('Cross-section', d.crossSectionM, 'mm'),
      ('Major diameter', d.majorDiaM, 'mm'),
      ('Pitch', d.pitchM, 'mm'),
      ('Threads per inch', d.tpi, 'TPI'),
      ('Thread angle', d.threadAngleDeg, '°'),
      ('Tapping drill', d.tappingDrillM, 'mm'),
      ('Top width', d.topWidthM, 'mm'),
      ('Section height', d.profileHeightM, 'mm'),
      ('Groove angle', d.grooveAngleDeg, '°'),
      ('Length (${d.lengthConvention ?? 'convention n/a'})', d.lengthM, 'mm'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          for (final entry in rows)
            if (entry.$2 != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.smm,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                          entry.$1, style: AppTypography.projectMeta),
                    ),
                    Text(
                      '${_fmt(entry.$2!, entry.$3)}',
                      style: AppTypography.projectTitle.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
          if (rows.every((entry) => entry.$2 == null))
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text('No dimensions compiled for this record.',
                  style: AppTypography.projectMeta),
            ),
        ],
      ),
    );
  }

  /// Formats a catalogue value for display: lengths are canonical metres in
  /// storage and must render in millimetres; TPI and degrees render as
  /// stored. Trailing zeros trimmed, no rounding surprises.
  static String _fmt(double value, String unit) {
    final double shown = unit == 'mm' ? value * 1000.0 : value;
    String text = shown.toStringAsFixed(unit == 'mm' ? 3 : 2);
    if (text.contains('.')) {
      text =
          text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    if (text == '-0') text = '0';
    return '$text $unit';
  }
}

class _RetiredRecordState extends ConsumerWidget {
  const _RetiredRecordState({required this.partId});

  final String partId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SavedPartRow?> saved =
        ref.watch(savedByPartIdProvider(partId));
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.optionCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.inventory_2_outlined,
              color: AppColors.ink500, size: 36),
          const SizedBox(height: AppSpacing.md),
          Text('Not in the current catalogue',
              style: AppTypography.emptyTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'This record id is not part of the loaded catalogue bundle. If '
            'you saved it earlier, your saved reference keeps the snapshot '
            'exactly as it was — open it from Library → Saved references. '
            'Nothing is reconstructed or guessed here.',
            style: AppTypography.emptyBody,
          ),
          savedAsyncWhen(saved, context, ref),
        ],
      ),
    );
  }

  Widget savedAsyncWhen(
    AsyncValue<SavedPartRow?> saved,
    BuildContext context,
    WidgetRef ref,
  ) {
    return saved.maybeWhen(
      data: (SavedPartRow? row) => row == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: OutlinedButton.icon(
                onPressed: () => context.go(AppRoutes.library),
                icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
                label: const Text('Open Library'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.blue700,
                  side: const BorderSide(color: AppColors.blue600),
                ),
              ),
            ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}
