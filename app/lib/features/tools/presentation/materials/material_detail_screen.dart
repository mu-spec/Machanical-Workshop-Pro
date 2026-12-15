/// One material record: grade, condition, basis-aware properties, honest
/// temperature notes, usage caveats, cited sources — and links to the
/// stock or projects it applies to.
///
/// PRD: "link material to stock and fabrication." Every number rendered
/// here comes from [MaterialProperty.display], which states its own basis
/// (`≥ 250 MPa (min)`, `276 MPa (typ)`, spans as spans). This screen does
/// no arithmetic on property values and invents none — minimums are never
/// presented as typical, typicals never as minimums.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:drift/drift.dart' show Value;

import '../../../../core/providers/app_providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/database/app_database.dart';
import '../../../../features/home/domain/project.dart';
import '../../domain/materials/material_library.dart';
import '../widgets/calc_widgets.dart';

class MaterialDetailScreen extends ConsumerStatefulWidget {
  const MaterialDetailScreen({required this.materialId, super.key});

  final String materialId;

  @override
  ConsumerState<MaterialDetailScreen> createState() =>
      _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends ConsumerState<MaterialDetailScreen> {
  MaterialRecord? _record;

  @override
  void initState() {
    super.initState();
    _record = materialById(widget.materialId);
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toolMaterials);
    }
  }

  void _showInfo() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('How to read this record', style: AppTypography.projectTitle),
        content: Text(
          'Each figure states its basis: (min) is a standards floor — '
          'a piece may be higher, never promised at the number; (typ) is '
          'a representative value that varies piece to piece; spans show '
          'both reported ends. Sources are cited per record with the '
          'retrieval date. This is source-reviewed reference data, not '
          'a signed-off design allowables table.',
          style: AppTypography.projectMeta,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MaterialRecord? record = _record;
    if (record == null) {
      return _UnavailableScreen(
        materialId: widget.materialId,
        onBack: _back,
      );
    }

    final AsyncValue<List<MaterialLinkRow>> links =
        ref.watch(materialLinksProvider(record.id));

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('material-detail-back'),
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back to Materials',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: Text(record.designation, style: AppTypography.sectionTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('material-detail-compare'),
            onPressed: () => context.push(
              '${AppRoutes.toolMaterialCompare}?focus=${record.id}',
            ),
            icon: const Icon(Icons.compare_arrows_rounded),
            color: AppColors.navy900,
            tooltip: 'Compare this grade',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
          IconButton(
            key: const Key('material-detail-info'),
            onPressed: _showInfo,
            icon: const Icon(Icons.info_outline_rounded),
            color: AppColors.ink600,
            tooltip: 'How to read this record',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.contentMaxWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: <Widget>[
                // ── Identity ─────────────────────────────────────────────
                Text(record.designation, style: AppTypography.pageTitle),
                const SizedBox(height: 4),
                Text(record.commonName, style: AppTypography.pageSubtitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    CalcTag(label: record.family),
                    CalcTag(label: record.condition),
                    const CalcTag(
                      label: 'Source-reviewed · not signed off',
                      tone: CalcTagTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(record.summary, style: AppTypography.projectMeta),
                const SizedBox(height: AppSpacing.md),

                // ── Properties ───────────────────────────────────────────
                CalcSectionCard(
                  heading: 'Properties',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final MaterialProperty property in record.properties)
                        _PropertyRow(property: property),
                    ],
                  ),
                ),

                // ── Temperature ──────────────────────────────────────────
                if (record.temperatureNotes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  CalcSectionCard(
                    heading: 'Temperature',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final String text in record.temperatureNotes)
                          CalcBulletLine(text: text),
                      ],
                    ),
                  ),
                ],

                // ── Caveats ──────────────────────────────────────────────
                if (record.caveats.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  CalcNoticeCard(
                    title: 'Usage caveats',
                    lines: record.caveats,
                    kind: CalcNoticeKind.warning,
                  ),
                ],

                // ── Sources ──────────────────────────────────────────────
                const SizedBox(height: AppSpacing.md),
                CalcSectionCard(
                  heading: 'Sources',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < record.sources.length; i++)
                        _SourceRow(
                          index: i + 1,
                          source: record.sources[i],
                        ),
                      const SizedBox(height: 4),
                      Text(
                        'All sources retrieved ${MaterialSource.retrieved}.',
                        style: AppTypography.projectMeta,
                      ),
                    ],
                  ),
                ),

                // ── Links ────────────────────────────────────────────────
                const SizedBox(height: AppSpacing.md),
                CalcSectionCard(
                  heading: 'Linked stock and projects',
                  trailing: TextButton(
                    key: const Key('material-link-add'),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (BuildContext context) =>
                          _LinkDialog(materialId: record.id),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.blue600,
                      minimumSize: const Size(
                        AppSpacing.minTouchTarget,
                        AppSpacing.minTouchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Link…'),
                  ),
                  child: links.when(
                    data: (List<MaterialLinkRow> rows) => rows.isEmpty
                        ? Text(
                            'Nothing linked yet. Link this grade to a saved '
                            'reference (stock) or a project so fabrication '
                            'work can point back at it.',
                            style: AppTypography.emptyBody,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (final MaterialLinkRow row in rows)
                                _LinkRow(row: row),
                            ],
                          ),
                    loading: () => const SizedBox(height: 48),
                    error: (Object error, StackTrace stack) => Text(
                      'Links unavailable: $error',
                      style: AppTypography.fieldError,
                    ),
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

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({required this.property});

  final MaterialProperty property;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(property.label, style: AppTypography.detailLabel),
                if (property.condition != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    property.condition!,
                    style: AppTypography.projectMeta
                        .copyWith(color: AppColors.ink400),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                // The record's own basis-aware rendering — never re-derived.
                Text(
                  property.display,
                  textAlign: TextAlign.right,
                  style: AppTypography.detailValue,
                ),
                const SizedBox(height: 2),
                Text(
                  'source [${property.source}]',
                  style: AppTypography.projectMeta
                      .copyWith(color: AppColors.ink400, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.index, required this.source});

  final int index;
  final MaterialSource source;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('[$index] ${source.title}', style: AppTypography.capabilityItem),
          const SizedBox(height: 2),
          Text(source.locator, style: AppTypography.projectMeta),
          if (source.url != null) ...<Widget>[
            const SizedBox(height: 2),
            SelectableText(
              source.url!,
              style: AppTypography.projectMeta.copyWith(
                color: AppColors.blue700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LinkRow extends ConsumerWidget {
  const _LinkRow({required this.row});

  final MaterialLinkRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isPart = row.kind == 'part';
    final AsyncValue<Object?> target = isPart
        ? ref.watch(savedPartByIdProvider(row.refId))
        : ref.watch(projectByIdProvider(row.refId));

    final String name = switch (target) {
      AsyncData<Object?>(value: final v) => switch (v) {
          SavedPartRow(:final designation) => designation,
          Project(:final name) => name,
          _ => 'Record no longer exists',
        },
      AsyncLoading<Object?>() => '…',
      _ => 'Record no longer exists',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.surface50,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
          child: Row(
            children: <Widget>[
              CalcTag(label: isPart ? 'Stock' : 'Project'),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name, style: AppTypography.optionTitle),
                    if (row.note != null && row.note!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(row.note!, style: AppTypography.projectMeta),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: Key('material-link-delete-${row.kind}-${row.refId}'),
                onPressed: () => ref
                    .read(appDatabaseProvider)
                    .deleteMaterialLink(
                      materialId: row.materialId,
                      kind: row.kind,
                      refId: row.refId,
                    ),
                icon: const Icon(Icons.link_off_rounded),
                color: AppColors.ink500,
                tooltip: 'Remove this link',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkDialog extends ConsumerStatefulWidget {
  const _LinkDialog({required this.materialId});

  final String materialId;

  @override
  ConsumerState<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends ConsumerState<_LinkDialog> {
  bool _stock = true;
  String? _selectedId;
  String? _selectedName;
  final TextEditingController _note = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _insert() async {
    if (_selectedId == null) {
      setState(() => _error = 'Pick an item to link.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(appDatabaseProvider).insertMaterialLink(
            MaterialLinksCompanion.insert(
              materialId: widget.materialId,
              kind: _stock ? 'part' : 'project',
              refId: _selectedId!,
              note: Value<String?>(
                _note.text.trim().isEmpty ? null : _note.text.trim(),
              ),
              createdAt: DateTime.now(),
            ),
          );
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Linked to ${_selectedName ?? 'item'}.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'That item is already linked.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<SavedPartRow>> parts =
        ref.watch(savedPartsListProvider);
    final AsyncValue<List<Project>> projects =
        ref.watch(allProjectsForSearchProvider);

    return AlertDialog(
      title: Text('Link this grade', style: AppTypography.projectTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _KindPill(
                      label: 'Stock (saved reference)',
                      selected: _stock,
                      onTap: () => setState(() {
                        _stock = true;
                        _selectedId = null;
                        _selectedName = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _KindPill(
                      label: 'Project',
                      selected: !_stock,
                      onTap: () => setState(() {
                        _stock = false;
                        _selectedId = null;
                        _selectedName = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 260,
                child: _stock
                    ? _partsList(parts)
                    : _projectsList(projects),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('material-link-note'),
                controller: _note,
                style: AppTypography.fieldValue,
                decoration: InputDecoration(
                  hintText: 'Optional note — “buy next batch”, “check MTC”',
                  hintStyle: AppTypography.fieldLabel
                      .copyWith(color: AppColors.ink400),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.smm,
                  ),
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
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                CalcNoticeCard(
                  kind: CalcNoticeKind.issue,
                  title: 'Not linked',
                  lines: <String>[_error!],
                ),
              ],
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 4),
        FilledButton(
          key: const Key('material-link-save'),
          onPressed: _saving ? null : _insert,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.blue600,
            foregroundColor: AppColors.white,
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
          ),
          child: const Text('Link'),
        ),
      ],
    );
  }

  Widget _partsList(AsyncValue<List<SavedPartRow>> parts) {
    return parts.when(
      data: (List<SavedPartRow> rows) => rows.isEmpty
          ? Text(
              'No saved references yet — save a part to Library first.',
              style: AppTypography.emptyBody,
            )
          : ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final SavedPartRow row in rows)
                  ListTile(
                    key: Key('material-link-part-${row.id}'),
                    dense: true,
                    title: Text(row.designation,
                        style: AppTypography.optionTitle),
                    subtitle: Text(row.description,
                        style: AppTypography.projectMeta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    selected: _selectedId == row.id,
                    selectedTileColor: AppColors.optionSelectedBg,
                    onTap: () => setState(() {
                      _selectedId = row.id;
                      _selectedName = row.designation;
                      _error = null;
                    }),
                  ),
              ],
            ),
      loading: () => const Center(
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (Object error, StackTrace stack) =>
          Text('Stock unavailable: $error', style: AppTypography.fieldError),
    );
  }

  Widget _projectsList(AsyncValue<List<Project>> projects) {
    return projects.when(
      data: (List<Project> rows) => rows.isEmpty
          ? Text('No projects yet — create one first.',
              style: AppTypography.emptyBody)
          : ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final Project project in rows)
                  ListTile(
                    key: Key('material-link-project-${project.id}'),
                    dense: true,
                    title: Text(project.name,
                        style: AppTypography.optionTitle),
                    selected: _selectedId == project.id,
                    selectedTileColor: AppColors.optionSelectedBg,
                    onTap: () => setState(() {
                      _selectedId = project.id;
                      _selectedName = project.name;
                      _error = null;
                    }),
                  ),
              ],
            ),
      loading: () => const Center(
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (Object error, StackTrace stack) =>
          Text('Projects unavailable: $error', style: AppTypography.fieldError),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({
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
          alignment: Alignment.center,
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

class _UnavailableScreen extends StatelessWidget {
  const _UnavailableScreen({required this.materialId, required this.onBack});

  final String materialId;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.navy900,
          tooltip: 'Back',
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        title: const Text('Materials', style: AppTypography.sectionTitle),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.category_outlined,
                  size: 40, color: AppColors.ink400),
              const SizedBox(height: 12),
              Text('Record not available', style: AppTypography.emptyTitle),
              const SizedBox(height: 6),
              Text(
                '“$materialId” is not in the shipped library. Pick a '
                'grade from the list instead.',
                style: AppTypography.emptyBody,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.blue600,
                  side: const BorderSide(color: AppColors.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.action),
                  ),
                ),
                child: const Text('Back to Materials'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
