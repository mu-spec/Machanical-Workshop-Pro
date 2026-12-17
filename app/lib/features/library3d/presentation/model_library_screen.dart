/// mmodel-library — the 3D Models grid (Library destination).
///
/// Bundled, licence-clean models from the Phase 08 manifest plus the
/// user's own imports (saved rows, real files). Every card shows what
/// the manifest actually says — source, certainty, review status — and
/// imports must carry a licence statement before they enter the
/// library. Empty state keeps the approved line: *"Only licensed
/// verified-scale models ship."*
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/id.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase08_repository.dart';
import '../application/model_repository.dart';
import '../domain/model_manifest.dart';
import 'viewer_screen.dart';

final StreamProvider<List<ModelDocumentRow>> importedModelsProvider =
    StreamProvider<List<ModelDocumentRow>>((Ref ref) =>
        ModelDocumentRepository(ref.watch(appDatabaseProvider)).watchAll());

class ModelLibraryScreen extends ConsumerStatefulWidget {
  const ModelLibraryScreen({super.key});

  @override
  ConsumerState<ModelLibraryScreen> createState() =>
      _ModelLibraryScreenState();
}

class _ModelLibraryScreenState extends ConsumerState<ModelLibraryScreen> {
  bool _importing = false;

  static const int kMaxImportBytes = 32 * 1024 * 1024;

  Future<void> _importModel() async {
    if (_importing) {
      return;
    }
    setState(() => _importing = true);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['glb'],
        withData: false,
      );
      final PlatformFile? file = (result != null && result.files.isNotEmpty)
          ? result.files.first
          : null;
      if (file == null) {
        return;
      }
      // Bound the file BEFORE reading it into memory.
      if (file.size > kMaxImportBytes) {
        _notify('Import refused',
            'The file is ${file.size} bytes — imports are bounded to '
            '${kMaxImportBytes ~/ (1024 * 1024)} MB for offline rendering.');
        return;
      }
      final String? path = file.path;
      if (path == null) {
        _notify('Import failed', 'The picker returned no readable path.');
        return;
      }
      final Uint8List bytes = await File(path).readAsBytes();
      if (bytes.length > kMaxImportBytes) {
        _notify('Import refused', 'The file exceeds the import size bound.');
        return;
      }

      // Offline validation: real GLB header + budgeted decode. A file
      // that fails here is refused — the library never stores junk.
      final ModelRepository repo = ref.read(modelRepositoryProvider);
      final ModelEntry candidate = ModelEntry(
        id: 'import-pending',
        family: 'imported',
        name: file.name,
        path: '',
        dimensions: const <ModelDimension>[],
        scaleConvention: 'to be measured from the file',
        source: 'user-imported',
        licence: '',
        attribution: '',
        geometryRevision: 'pending',
        components: const <ModelComponentInfo>[],
        animations: const <ModelAnimationInfo>[],
        explodeSupported: false,
        sectionCapability: 'clip-plane',
        triangleCount: 0,
        byteSize: bytes.length,
        reviewStatus: 'pending-technical-review',
        tags: const <String>['imported'],
        description: '',
      );
      try {
        repo.decodeBytes(entry: candidate, bytes: bytes);
      } on ModelLoadException catch (e) {
        _notify('Import refused', e.detail);
        return;
      }

      // Licence gate: redistribution stays unresolved until the user
      // states a licence — the manifest rule applied to imports too.
      final Map<String, String>? meta = await _askLicence(file.name);
      if (meta == null || !mounted) {
        return;
      }

      final Directory docs = await getApplicationDocumentsDirectory();
      final Directory store =
          Directory('${docs.path}/imported_models');
      if (!await store.exists()) {
        await store.create(recursive: true);
      }
      final String id = newUuidV4();
      final String dest = '${store.path}/$id.glb';
      await File(dest).writeAsBytes(bytes, flush: true);

      await ModelDocumentRepository(ref.read(appDatabaseProvider))
          .insertImported(
        name: meta['name']!.isEmpty ? file.name : meta['name']!,
        family: 'imported',
        filePath: dest,
        originalFileName: file.name,
        licence: meta['licence']!,
        attribution: meta['attribution']!,
        geometryRevision: 'imported-1',
        triangleCount: candidate.triangleCount,
        byteSize: bytes.length,
        componentCount: candidate.components.length,
      );
      if (mounted) {
        _notify('Model imported',
            '${meta['name']!.isEmpty ? file.name : meta['name']} was '
            'validated offline and added to your library.');
      }
    } on Object catch (e) {
      _notify('Import failed', e.toString());
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<Map<String, String>?> _askLicence(String fileName) async {
    final TextEditingController name = TextEditingController();
    final TextEditingController licence = TextEditingController();
    final TextEditingController attribution = TextEditingController();
    try {
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Import licence'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'State how this model may be used. Unlicensed files are '
                'not admitted — only licensed models ship in the '
                'library.',
                style: AppTypography.cardSubtitle
                    ?.copyWith(color: AppColors.ink600),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey<String>('import.name'),
                controller: name,
                decoration:
                    const InputDecoration(labelText: 'Display name'),
              ),
              TextField(
                key: const ValueKey<String>('import.licence'),
                controller: licence,
                decoration: const InputDecoration(
                    labelText: 'Licence (e.g. CC BY4.0, own work)'),
              ),
              TextField(
                key: const ValueKey<String>('import.attribution'),
                controller: attribution,
                decoration: const InputDecoration(
                    labelText: 'Attribution / source URL (optional)'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey<String>('import.confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add to library'),
            ),
          ],
        ),
      );
      if (ok != true) {
        return null;
      }
      if (licence.text.trim().isEmpty) {
        _notify('Licence required',
            'A licence statement is required before a model enters the '
            'library.');
        return null;
      }
      return <String, String>{
        'name': name.text.trim(),
        'licence': licence.text.trim(),
        'attribution': attribution.text.trim(),
      };
    } finally {
      name.dispose();
      licence.dispose();
      attribution.dispose();
    }
  }

  void _notify(String title, String body) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text('$title — $body'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<ModelEntry>> manifest = ref.watch(
        manifestProvider);
    final AsyncValue<List<ModelDocumentRow>> imported =
        ref.watch(importedModelsProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutterCompact, AppSpacing.sm, AppSpacing.lg, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('library3d.back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: AppColors.navy900),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('3D Models', style: AppTypography.pageTitle),
                        Text('Only licensed verified-scale models ship',
                            style: AppTypography.pageSubtitle),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey<String>('library3d.import'),
                    onPressed: _importing ? null : _importModel,
                    icon: _importing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_file_rounded, size: 18),
                    label: const Text('Import'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: manifest.when<List<Widget>>(
                loading: () => const Center(
                    child: CircularProgressIndicator()),
                error: (Object e, StackTrace st) => _error(e),
                data: (List<ModelEntry> entries) {
                  final List<ModelDocumentRow> rows =
                      imported.valueOrNull ?? const <ModelDocumentRow>[];
                  if (entries.isEmpty && rows.isEmpty) {
                    return _empty();
                  }
                  return GridView.builder(
                    key: const ValueKey<String>('library3d.grid'),
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter,
                        AppSpacing.xs, AppSpacing.gutter, AppSpacing.xl),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 240,
                      mainAxisSpacing: AppSpacing.cardGap,
                      crossAxisSpacing: AppSpacing.cardGap,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: entries.length + rows.length,
                    itemBuilder: (BuildContext context, int index) {
                      if (index < entries.length) {
                        return _BundledCard(entry: entries[index]);
                      }
                      return _ImportedCard(row: rows[index - entries.length]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _error(Object e) => Center(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, color: AppColors.statusWarningFg),
            const SizedBox(height: AppSpacing.sm),
            Text('Model manifest unavailable: $e',
                textAlign: TextAlign.center,
                style: AppTypography.cardSubtitle),
          ],
        ),
      );

  Widget _empty() => Center(
        key: const ValueKey<String>('library3d.empty'),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.view_in_ar_rounded,
                size: 44, color: AppColors.ink400),
            const SizedBox(height: AppSpacing.md),
            Text('No models yet', style: AppTypography.emptyTitle),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Only licensed verified-scale models ship. Import a .glb '
              'file with its licence to add your own.',
              textAlign: TextAlign.center,
              style: AppTypography.emptyBody,
            ),
          ],
        ),
      );
}

/// Manifest provider: parsed once from the bundled JSON.
final FutureProvider<List<ModelEntry>> manifestProvider =
    FutureProvider<List<ModelEntry>>((Ref ref) async {
  final ModelRepository repo = ref.watch(modelRepositoryProvider);
  final ModelManifest manifest = await repo.loadManifest();
  return manifest.models;
});

class _BundledCard extends StatelessWidget {
  const _BundledCard({required this.entry});

  final ModelEntry entry;

  @override
  Widget build(BuildContext context) {
    final ModelDimension? dim =
        entry.dimensions.isEmpty ? null : entry.dimensions.first;
    return InkWell(
      key: ValueKey<String>('modelcard.${entry.id}'),
      borderRadius: BorderRadius.circular(AppSpacing.card),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ModelViewerScreen(entry: entry),
      )),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.card),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Thumbnail stand-in: a navy tile with the cube glyph (the
            // live render lives in the viewer — the grid never fakes a
            // screenshot).
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[AppColors.navy800, AppColors.navy900],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppSpacing.md),
                ),
                child: const Icon(Icons.view_in_ar_rounded,
                    color: AppColors.white, size: 34),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.cardTitle),
            Text(
              dim == null
                  ? entry.family
                  : '${entry.family} · ${dim.nominal.toStringAsFixed(0)} '
                      '${dim.unit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.cardSubtitle
                  ?.copyWith(color: AppColors.ink500),
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                _badge(
                  dim?.certainty == 'catalogue-verified'
                      ? 'Verified'
                      : dim?.certainty == 'standard-size'
                          ? 'Standard'
                          : 'Approx',
                  dim?.certainty == 'generic-educational'
                      ? AppColors.statusWarningFg
                      : AppColors.statusSuccessFg,
                ),
                const Spacer(),
                if (entry.source == 'original-procedural')
                  const Icon(Icons.verified_user_outlined,
                      size: 14, color: AppColors.statusSuccessFg),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppSpacing.pill),
        ),
        child: Text(text,
            style: AppTypography.statusChip
                ?.copyWith(color: color, fontSize: 10)),
      );
}

class _ImportedCard extends StatelessWidget {
  const _ImportedCard({required this.row});

  final ModelDocumentRow row;

  @override
  Widget build(BuildContext context) {
    final bool fileMissing = !File(row.filePath).existsSync();
    return InkWell(
      key: ValueKey<String>('importedcard.${row.id}'),
      borderRadius: BorderRadius.circular(AppSpacing.card),
      onTap: fileMissing
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ModelViewerScreen(importedRow: row),
              )),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.card),
          border: Border.all(
              color: fileMissing
                  ? AppColors.statusWarningFg
                  : AppColors.border),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surface100,
                  borderRadius: BorderRadius.circular(AppSpacing.md),
                ),
                child: Icon(
                  fileMissing
                      ? Icons.folder_off_outlined
                      : Icons.upload_file_rounded,
                  color: fileMissing
                      ? AppColors.statusWarningFg
                      : AppColors.ink400,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.cardTitle),
            Text(
              fileMissing
                  ? 'File missing on this device'
                  : 'Imported · ${row.licence}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.cardSubtitle?.copyWith(
                  color: fileMissing
                      ? AppColors.statusWarningFg
                      : AppColors.ink500),
            ),
          ],
        ),
      ),
    );
  }
}
