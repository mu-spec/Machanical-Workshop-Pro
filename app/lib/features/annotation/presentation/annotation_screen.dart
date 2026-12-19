/// m69 — Drawing & Measurement (spec §3.46).
///
/// Real PDF/image import through a safe picker (bounded files), page
/// selection with offline rendering, pan/zoom, reference-length or
/// four-corner calibration, point/dimension/text/line annotations,
/// undo/redo, save & reopen, project association, and an annotated
/// export that never touches the original file.
///
/// Measurement answers only through the calibration record and always
/// in model/document coordinates — screen pixels never produce a
/// number. Without calibration the dimension tool says so instead of
/// inventing units.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase08_repository.dart';
import '../../workshop/export/document_exporter.dart';
import '../application/annotation_editor.dart';
import '../domain/annotation_types.dart';
import '../domain/calibration.dart';

class AnnotationScreen extends ConsumerStatefulWidget {
  const AnnotationScreen({super.key});

  @override
  ConsumerState<AnnotationScreen> createState() => _AnnotationScreenState();
}

class _AnnotationScreenState extends ConsumerState<AnnotationScreen> {
  final AnnotationEditor _editor = AnnotationEditor();
  final TransformationController _viewport = TransformationController();
  PdfDocument? _pdf;
  DrawingDocumentRow? _row;
  bool _busy = false;

  static const int kMaxImportBytes = 25 * 1024 * 1024;

  @override
  void dispose() {
    _editor.dispose();
    _viewport.dispose();
    _closePdf();
    super.dispose();
  }

  Future<void> _closePdf() async {
    try {
      await _pdf?.close();
    } on Object {
      // closing a failed document is not an error worth surfacing
    }
    _pdf = null;
  }

  // ── import ─────────────────────────────────────────────────────────

  Future<void> _importFile() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['pdf', 'png', 'jpg', 'jpeg'],
      );
      if (file == null) return;
      final String? pickedPath = file.path;
      if (pickedPath == null) {
        _notify('Import refused', 'A local readable file path is required.');
        return;
      }
      final int? fileSize = await file.length();
      if (fileSize == null || fileSize > kMaxImportBytes) {
        _notify('Import refused',
            'File size must be known and no greater than '
            '${kMaxImportBytes ~/ (1024 * 1024)} MB for offline rendering.');
        return;
      }
      await _closePdf();
      _editor.reset();
      _row = null;

      final String path = pickedPath;
      final String lower = file.name.toLowerCase();
      if (lower.endsWith('.pdf')) {
        final PdfDocument doc = await PdfDocument.openFile(path);
        _pdf = doc;
        _editor.setPageInfo(
          kind: PageSourceKind.pdf,
          pageCount: doc.pagesCount,
          widthPt: 595,
          heightPt: 842,
          originalPath: path,
          originalName: file.name,
        );
        await _renderPdfPage();
      } else {
        final Uint8List bytes = await _readBounded(path);
        final ui.Codec codec = await ui.instantiateImageCodec(bytes);
        final ui.FrameInfo frame = await codec.getNextFrame();
        _editor.setPageInfo(
          kind: PageSourceKind.image,
          pageCount: 1,
          widthPt: frame.image.width.toDouble(),
          heightPt: frame.image.height.toDouble(),
          originalPath: path,
          originalName: file.name,
        );
        _editor.setPageRaster(bytes);
        frame.image.dispose();
        codec.dispose();
      }
      _notify('Imported',
          '${file.name} — the original file is preserved untouched.');
    } on Object catch (e) {
      _notify('Import failed', e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<Uint8List> _readBounded(String path) async {
    final Uint8List all = await _fileBytes(path);
    if (all.length > kMaxImportBytes) {
      throw StateError('file exceeds the import bound');
    }
    return all;
  }

  Future<Uint8List> _fileBytes(String path) =>
      File(path).readAsBytes();

  Future<void> _renderPdfPage() async {
    final PdfDocument? doc = _pdf;
    if (doc == null) {
      return;
    }
    final PdfPage page = await doc.getPage(_editor.currentPage);
    // Bounded raster: 2× the pt size, capped at 2048 px on the long edge.
    double w = page.width * 2;
    double h = page.height * 2;
    final double longest = w > h ? w : h;
    if (longest > 2048) {
      final double k = 2048 / longest;
      w *= k;
      h *= k;
    }
    final PdfPageImage? img = await page.render(
      width: w,
      height: h,
      format: PdfPageImageFormat.png,
      backgroundColor: '#FFFFFF',
    );
    if (img == null) {
      throw StateError('page render produced no image');
    }
    _editor.setPageInfo(
      kind: PageSourceKind.pdf,
      pageCount: doc.pagesCount,
      widthPt: page.width,
      heightPt: page.height,
      originalPath: _editor.originalPath,
      originalName: _editor.originalName,
    );
    _editor.setPageRaster(img.bytes);
  }

  // ── persistence ────────────────────────────────────────────────────

  Future<void> _save() async {
    if (_editor.originalPath.isEmpty) {
      _notify('Nothing to save', 'Import a drawing first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final DrawingRepository repo =
          DrawingRepository(ref.read(appDatabaseProvider));
      final String annotations = _editor.encodeAnnotations();
      final String? calibration = _editor.encodeCalibration();
      if (_row == null) {
        final String id = await repo.insertDocument(
          title: _editor.originalName,
          sourceKind: _editor.kind == PageSourceKind.pdf ? 'pdf' : 'image',
          originalPath: _editor.originalPath,
          originalBytes: await File(_editor.originalPath).exists()
              ? await File(_editor.originalPath).length()
              : 0,
          widthPt: _editor.pageWidthPt,
          heightPt: _editor.pageHeightPt,
          pageCount: _editor.pageCount,
          pageIndex: _editor.currentPage,
          calibrationJson: calibration,
        );
        // annotations need the document id
        for (final AnnotationRecord a
            in _editor.decodeAnnotations(annotations)) {
          await repo.insertAnnotation(
            documentId: id,
            kind: a.kind.name,
            dataJson: a.encode(),
          );
        }
        _row = await repo.byId(id);
      } else {
        await repo.setCalibration(_row!.id, calibration);
        // Replace the stored annotation set with the current one —
        // ids are stable, so re-inserting is lossless.
        for (final DrawingAnnotationRow old
            in await _allStoredAnnotations()) {
          await repo.deleteAnnotation(old.id);
        }
        for (final AnnotationRecord a
            in _editor.decodeAnnotations(annotations)) {
          await repo.insertAnnotation(
            documentId: _row!.id,
            kind: a.kind.name,
            dataJson: a.encode(),
            projectId: _row!.projectId,
          );
        }
      }
      _editor.dirty = false;
      _notify('Saved', 'Annotations and calibration stored. The original '
          'file was not modified.');
    } on Object catch (e) {
      _notify('Save failed', e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<List<DrawingAnnotationRow>> _allStoredAnnotations() async {
    final DrawingRepository repo =
        DrawingRepository(ref.read(appDatabaseProvider));
    final List<DrawingAnnotationRow> out = <DrawingAnnotationRow>[];
    // watch-free snapshot for the replace step
    final List<DrawingDocumentRow> docs =
        await DrawingRepository(ref.read(appDatabaseProvider))
            .watchAll()
            .first;
    for (final DrawingDocumentRow d in docs) {
      if (_row != null && d.id == _row!.id) {
        final List<DrawingAnnotationRow> rows =
            await repo.watchAnnotations(d.id).first;
        out.addAll(rows);
      }
    }
    return out;
  }

  Future<void> _reopen() async {
    final DrawingRepository repo =
        DrawingRepository(ref.read(appDatabaseProvider));
    final List<DrawingDocumentRow> docs = await repo.watchAll().first;
    if (docs.isEmpty) {
      _notify('No saved drawings', 'Save a drawing first.');
      return;
    }
    final DrawingDocumentRow? picked = await showModalBottomSheet<
            DrawingDocumentRow>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: <Widget>[
          Text('Reopen drawing', style: AppTypography.sectionTitle),
          for (final DrawingDocumentRow d in docs)
            ListTile(
              title: Text(d.title),
              subtitle: Text(d.sourceKind == 'pdf'
                  ? 'PDF · ${d.pageCount} page(s)'
                  : 'Image'),
              onTap: () => Navigator.of(ctx).pop(d),
            ),
        ],
      ),
    );
    if (picked == null) {
      return;
    }
    await _closePdf();
    _editor.reset();
    _row = picked;
    _editor.setPageInfo(
      kind: picked.sourceKind == 'pdf'
          ? PageSourceKind.pdf
          : PageSourceKind.image,
      pageCount: picked.pageCount,
      widthPt: picked.widthPt,
      heightPt: picked.heightPt,
      originalPath: picked.originalPath,
      originalName: picked.title,
    );
    _editor.loadCalibration(picked.calibrationJson);

    // Annotations (stored as one JSON payload per record).
    final List<DrawingAnnotationRow> rows =
        await repo.watchAnnotations(picked.id).first;
    _editor.loadAnnotations(<AnnotationRecord>[
      for (final DrawingAnnotationRow a in rows)
        AnnotationRecord.decode(a.dataJson),
    ]);

    if (picked.sourceKind == 'pdf') {
      final PdfDocument doc = await PdfDocument.openFile(picked.originalPath);
      _pdf = doc;
      if (picked.pageIndex > 0 && picked.pageIndex < doc.pagesCount) {
        // stored pageIndex is0-based; editor is1-based
      }
      await _renderPdfPage();
    } else {
      final Uint8List bytes = await _readBounded(picked.originalPath);
      _editor.setPageRaster(bytes);
    }
    if (mounted) {
      setState(() {});
    }
  }

  // ── calibration flow ───────────────────────────────────────────────

  Future<void> _startCalibration() async {
    _editor.setTool(EditorTool.calibrate);
    _editor.cancelPending();
    final bool quad = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: AppColors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (BuildContext ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text('Scale calibration',
                      style: AppTypography.sectionTitle),
                ),
                ListTile(
                  key: const ValueKey<String>('calibrate.uniform'),
                  leading: const Icon(Icons.straighten_rounded),
                  title: const Text('Known reference length'),
                  subtitle: const Text(
                      'Tap both ends of an object whose length you know.'),
                  onTap: () => Navigator.of(ctx).pop(false),
                ),
                ListTile(
                  key: const ValueKey<String>('calibrate.quad'),
                  leading: const Icon(Icons.crop_square_rounded),
                  title: const Text('Known rectangle (4 corners)'),
                  subtitle: const Text(
                      'Full perspective correction — mark a rectangle '
                      'of known size.'),
                  onTap: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ),
        ) ??
        false;
    if (!quad) {
      final TextEditingController len = TextEditingController();
      final double? lengthM = await showDialog<double>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Known reference length'),
          content: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Enter the real length of the object you will measure '
                'between (millimetres). The reference must be on the '
                'same plane as everything you measure afterwards.',
                style: AppTypography.cardSubtitle
                    ?.copyWith(color: AppColors.ink600),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey<String>('calibrate.length'),
                controller: len,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Length (mm)',
                    suffixText: 'mm'),
              ),
            ],
          ),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              key: const ValueKey<String>('calibrate.lengthOk'),
              onPressed: () {
                final double? v = double.tryParse(len.text.trim());
                if (v != null && v > 0) {
                  Navigator.of(ctx).pop(v / 1000);
                }
              },
              child: const Text('Use this length'),
            ),
          ],
        ),
      );
      len.dispose();
      if (lengthM == null) {
        _editor.setTool(EditorTool.select);
        return;
      }
      _pendingCalibrationLengthM = lengthM;
      _notify('Calibration',
          'Tap the two ends of the reference segment on the drawing.');
    } else {
      final TextEditingController w = TextEditingController();
      final TextEditingController h = TextEditingController();
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Known rectangle'),
          content: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Enter the physical size of the rectangle you will mark '
                'with four taps (clockwise from top-left).',
                style: AppTypography.cardSubtitle
                    ?.copyWith(color: AppColors.ink600),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: w,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Width (mm)'),
              ),
              TextField(
                controller: h,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Height (mm)'),
              ),
            ],
          ),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel')),
            FilledButton(
              key: const ValueKey<String>('calibrate.quadOk'),
              onPressed: () {
                final double? ww = double.tryParse(w.text.trim());
                final double? hh = double.tryParse(h.text.trim());
                if (ww != null && hh != null && ww > 0 && hh > 0) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Start marking'),
            ),
          ],
        ),
      );
      if (ok != true) {
        _editor.setTool(EditorTool.select);
        return;
      }
      _pendingQuadSizeM = (double.parse(w.text.trim()) / 1000,
          double.parse(h.text.trim()) / 1000);
      _pendingCalibrationLengthM = null;
      _notify('Calibration',
          'Tap the four corners clockwise from top-left.');
    }
    setState(() {});
  }

  double? _pendingCalibrationLengthM;
  (double, double)? _pendingQuadSizeM;

  Future<void> _onPageTap(double nx, double ny) async {
    final String prompt = _editor.tap(nx, ny);
    if (_editor.tool == EditorTool.calibrate) {
      if (prompt == 'segment' && _pendingCalibrationLengthM != null) {
        final String? err = _editor.applyUniformCalibration(
          lengthM: _pendingCalibrationLengthM!,
          description: 'reference length',
        );
        if (err != null) {
          _notify('Calibration refused', err);
          _editor.setTool(EditorTool.select);
        } else {
          _notify('Calibrated',
              'Uniform scale saved (±${_editor.calibration!.uncertaintyPercent.toStringAsFixed(1)}% '
              'corner-tap uncertainty). Distances are now real — '
              'calibrated estimates, not metrology.');
          _editor.setTool(EditorTool.select);
        }
        setState(() {});
      } else if (prompt == 'quad' && _pendingQuadSizeM != null) {
        final String? err = _editor.applyQuadCalibration(
          worldWidthM: _pendingQuadSizeM!.$1,
          worldHeightM: _pendingQuadSizeM!.$2,
          description: 'known rectangle',
        );
        if (err != null) {
          _notify('Calibration refused', err);
          _editor.setTool(EditorTool.select);
        } else {
          _notify('Calibrated',
              'Perspective calibration saved (±${_editor.calibration!.uncertaintyPercent.toStringAsFixed(1)}% '
              'worst-case under ±2 pt tap jitter).');
          _editor.setTool(EditorTool.select);
        }
        setState(() {});
      } else if (prompt.isNotEmpty &&
          !prompt.startsWith('Corner') &&
          prompt != 'Reference point1 of2') {
        _notify('Calibration', prompt);
      }
      return;
    }
    if (prompt == 'text') {
      final TextEditingController t = TextEditingController();
      final String? text = await showDialog<String>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
          title: const Text('Text annotation'),
          content: TextField(
            key: const ValueKey<String>('annotation.text'),
            controller: t,
            autofocus: true,
            maxLines: 3,
            decoration:
                const InputDecoration(hintText: 'Note, callout, revision…'),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(t.text),
              child: const Text('Add'),
            ),
          ],
        ),
      );
      t.dispose();
      if (text != null && text.isNotEmpty) {
        _editor.addText(text, _editor.pending.isNotEmpty
            ? _editor.pending.first
            : AnnotPoint(x: nx, y: ny));
        _editor.cancelPending();
      } else {
        _editor.cancelPending();
      }
    } else if (prompt.isNotEmpty) {
      _notify('Annotation', prompt);
    }
    setState(() {});
  }

  // ── export ─────────────────────────────────────────────────────────

  Future<void> _exportAnnotated() async {
    if (_editor.pageImageBytes == null) {
      _notify('Nothing to export', 'Import a drawing first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final ui.Codec codec =
          await ui.instantiateImageCodec(_editor.pageImageBytes!);
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ui.Image page = frame.image;

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      canvas.drawImage(page, Offset.zero, Paint());
      // Annotations are normalised → raster pixels.
      final double w = page.width.toDouble();
      final double h = page.height.toDouble();
      _paintAnnotations(canvas, w, h, scaleToRaster: true);
      final ui.Picture picture = recorder.endRecording();
      final ui.Image composed =
          await picture.toImage(page.width, page.height);
      final ByteData? png =
          await composed.toByteData(format: ui.ImageByteFormat.png);
      page.dispose();
      composed.dispose();
      codec.dispose();
      picture.dispose();
      if (png == null) {
        throw StateError('composed export produced no bytes');
      }
      final String name = _editor.originalName.isEmpty
          ? 'annotated'
          : _editor.originalName.replaceAll(RegExp(r'\.[^.]+$'), '');
      final DocumentExportOutcome outcome =
          await const DocumentExporter().saveBytes(
        bytes: png.buffer.asUint8List(),
        suggestedName: '$name-annotated.png',
        dialogTitle: 'Export annotated drawing',
      );
      if (outcome == DocumentExportOutcome.saved && _row != null) {
        await DrawingRepository(ref.read(appDatabaseProvider)).recordExport(
            _row!.id, 'saved through the system dialog (path chosen by you)');
      }
      _notify(
          switch (outcome) {
            DocumentExportOutcome.saved => 'Exported',
            DocumentExportOutcome.cancelled => 'Export cancelled',
            DocumentExportOutcome.failed => 'Export failed',
          },
          'Annotated PNG — the source file itself was never modified.');
    } on Object catch (e) {
      _notify('Export failed', e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _paintAnnotations(Canvas canvas, double w, double h,
      {bool scaleToRaster = false}) {
    final Color line = AppColors.blue600;
    final Color dim = const Color(0xFFFFC94A);
    for (final AnnotationRecord a in _editor.annotations) {
      final List<Offset> pts = <Offset>[
        for (final AnnotPoint p in a.points) Offset(p.x * w, p.y * h),
      ];
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = a.kind == AnnotationKind.dimension ? dim : line;
      if (pts.length >= 2) {
        canvas.drawPath(Path()..moveTo(pts.first.dx, pts.first.dy)
          ..lineTo(pts[1].dx, pts[1].dy), paint);
      }
      if (a.kind == AnnotationKind.marker && pts.isNotEmpty) {
        canvas.drawCircle(pts.first, 6, Paint()..color = dim);
      }
      if (a.kind == AnnotationKind.text && pts.isNotEmpty) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: a.text,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: scaleToRaster ? 14 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pts.first + const Offset(6, -16));
      }
      if (a.kind == AnnotationKind.dimension && pts.length == 2) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: a.measuredM != null
                ? _formatM(a.measuredM!)
                : (a.calibrated ? '' : 'manual'),
            style: const TextStyle(
              color: Color(0xFF8A5320),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              backgroundColor: Color(0xFFFFE9A8),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final Offset mid = Offset(
            (pts[0].dx + pts[1].dx) / 2, (pts[0].dy + pts[1].dy) / 2);
        tp.paint(canvas, mid + const Offset(6, -18));
      }
    }
  }

  static String _formatM(double m) {
    final double mm = m * 1000;
    if (mm < 1000) {
      return '${mm.toStringAsFixed(mm < 10 ? 2 : 1)} mm';
    }
    return '${m.toStringAsFixed(3)} m';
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

  // ── build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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
                    key: const ValueKey<String>('annotation.back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: AppColors.navy900),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Drawing & Measurement',
                            style: AppTypography.pageTitle),
                        Text(
                          'Calibrated annotation — estimates, not metrology',
                          style: AppTypography.pageSubtitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutterCompact),
              child: Row(children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('annotation.import'),
                    tooltip: 'Import PDF or image',
                    onPressed: _busy ? null : _importFile,
                    icon: const Icon(Icons.upload_file_rounded),
                  ),
                  IconButton(
                    key: const ValueKey<String>('annotation.reopen'),
                    tooltip: 'Reopen saved drawing',
                    onPressed: _busy ? null : _reopen,
                    icon: const Icon(Icons.folder_open_rounded),
                  ),
                  IconButton(
                    key: const ValueKey<String>('annotation.save'),
                    tooltip: 'Save',
                    onPressed: _busy ? null : _save,
                    icon: Icon(Icons.save_rounded,
                        color: _editor.dirty
                            ? AppColors.blue600
                            : AppColors.ink400),
                  ),
                  IconButton(
                    key: const ValueKey<String>('annotation.export'),
                    tooltip: 'Export annotated image',
                    onPressed: _busy ? null : _exportAnnotated,
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
              ]),
            ),
            if (_editor.originalName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${_editor.originalName}'
                        '${_editor.pageCount > 1 ? ' · page ${_editor.currentPage}/${_editor.pageCount}' : ''}'
                        '${_editor.calibration != null ? ' · calibrated' : ' · uncalibrated'}',
                        style: AppTypography.cardSubtitle
                            ?.copyWith(color: AppColors.ink500),
                      ),
                    ),
                    if (_editor.canGoPrevPage)
                      IconButton(
                        key: const ValueKey<String>('annotation.prevPage'),
                        onPressed: () async {
                          _editor.prevPage();
                          if (_editor.kind == PageSourceKind.pdf) {
                            await _renderPdfPage();
                          }
                          setState(() {});
                        },
                        icon: const Icon(Icons.chevron_left, size: 20),
                      ),
                    if (_editor.canGoNextPage)
                      IconButton(
                        key: const ValueKey<String>('annotation.nextPage'),
                        onPressed: () async {
                          _editor.nextPage();
                          if (_editor.kind == PageSourceKind.pdf) {
                            await _renderPdfPage();
                          }
                          setState(() {});
                        },
                        icon: const Icon(Icons.chevron_right, size: 20),
                      ),
                  ],
                ),
              ),
            Expanded(child: _buildStage()),
            _buildToolbar(),
          ],
        ),
      ),
    );
  }

  Widget _buildStage() {
    final Uint8List? raster = _editor.pageImageBytes;
    if (raster == null) {
      return Center(
        key: const ValueKey<String>('annotation.empty'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.picture_as_pdf_outlined,
                size: 44, color: AppColors.ink400),
            const SizedBox(height: AppSpacing.md),
            Text('Import a PDF or photo', style: AppTypography.emptyTitle),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Files stay on this device. The original is preserved '
              'exactly as imported.',
              textAlign: TextAlign.center,
              style: AppTypography.emptyBody,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const ValueKey<String>('annotation.importCta'),
              onPressed: _busy ? null : _importFile,
              child: const Text('Choose file'),
            ),
          ],
        ),
      );
    }
    return InteractiveViewer(
      key: const ValueKey<String>('annotation.viewport'),
      transformationController: _viewport,
      maxScale: 6,
      minScale: 1,
      constrained: false,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final double w = _editor.pageWidthPt;
          final double h = _editor.pageHeightPt;
          final double scale = c.maxWidth / w;
          final Size disp = Size(w * scale, h * scale);
          return GestureDetector(
            key: const ValueKey<String>('annotation.canvas'),
            onTapUp: (TapUpDetails d) {
              final RenderBox box =
                  context.findRenderObject()! as RenderBox;
              final Offset local = box.globalToLocal(d.globalPosition);
              _onPageTap(local.dx / disp.width, local.dy / disp.height);
            },
            child: SizedBox(
              width: disp.width,
              height: disp.height,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Image.memory(raster, fit: BoxFit.fill),
                  CustomPaint(
                    painter: _AnnotationOverlayPainter(
                      editor: _editor,
                      displayWidth: disp.width,
                      displayHeight: disp.height,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _toolChip(EditorTool.select, 'Select', Icons.near_me_outlined),
                _toolChip(EditorTool.dimension, 'Dimension',
                    Icons.straighten_rounded),
                _toolChip(EditorTool.text, 'Text', Icons.text_fields_rounded),
                _toolChip(EditorTool.line, 'Line', Icons.timeline_rounded),
                _toolChip(EditorTool.marker, 'Point',
                    Icons.location_on_rounded),
                ActionChip(
                  key: const ValueKey<String>('annotation.calibrate'),
                  avatar: const Icon(Icons.rule_rounded, size: 16),
                  label: Text(
                      _editor.calibration == null ? 'Calibrate' : 'Recalibrate'),
                  onPressed: _busy ? null : _startCalibration,
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  key: const ValueKey<String>('annotation.undo'),
                  tooltip: 'Undo',
                  onPressed: _editor.history.canUndo
                      ? () {
                          _editor.undo();
                          setState(() {});
                        }
                      : null,
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  key: const ValueKey<String>('annotation.redo'),
                  tooltip: 'Redo',
                  onPressed: _editor.history.canRedo
                      ? () {
                          _editor.redo();
                          setState(() {});
                        }
                      : null,
                  icon: const Icon(Icons.redo_rounded),
                ),
                if (_editor.selectedAnnotation != null)
                  IconButton(
                    key: const ValueKey<String>('annotation.delete'),
                    tooltip: 'Delete selected',
                    onPressed: () {
                      _editor.deleteSelected();
                      setState(() {});
                    },
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: AppColors.danger),
                  ),
              ],
            ),
          ),
          if (_editor.calibration != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: <Widget>[
                  Icon(Icons.verified_outlined,
                      size: 14,
                      color: _editor.calibration!.method ==
                              CalibrationMethod.homographyQuad
                          ? AppColors.statusSuccessFg
                          : AppColors.statusInfoFg),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _editor.calibration!.method ==
                              CalibrationMethod.homographyQuad
                          ? 'Perspective calibration · ±${_editor.calibration!.uncertaintyPercent.toStringAsFixed(1)}%'
                          : 'Uniform scale · ±${_editor.calibration!.uncertaintyPercent.toStringAsFixed(1)}% (flat-plane assumption)',
                      style: AppTypography.statusChip
                          ?.copyWith(color: AppColors.ink600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _toolChip(EditorTool t, String label, IconData icon) {
    final bool active = _editor.tool == t;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: ChoiceChip(
        key: ValueKey<String>('annotation.tool.${t.name}'),
        avatar: Icon(icon, size: 16,
            color: active ? AppColors.white : AppColors.navy900),
        label: Text(label),
        selected: active,
        selectedColor: AppColors.blue600,
        labelStyle: TextStyle(
            color: active ? AppColors.white : AppColors.navy900),
        backgroundColor: AppColors.white,
        side: const BorderSide(color: AppColors.borderStrong),
        onSelected: (_) {
          if (t == EditorTool.dimension &&
              _editor.calibration == null) {
            _notify('No calibration',
                'Add a known reference length first — otherwise this '
                'dimension is an uncalibrated manual note, not a '
                'measurement.');
          }
          _editor.setTool(t);
          setState(() {});
        },
      ),
    );
  }
}

class _AnnotationOverlayPainter extends CustomPainter {
  _AnnotationOverlayPainter({
    required this.editor,
    required this.displayWidth,
    required this.displayHeight,
  });

  final AnnotationEditor editor;
  final double displayWidth;
  final double displayHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // pending taps
    if (editor.pending.isNotEmpty) {
      final Paint p = Paint()..color = const Color(0xFFFFC94A);
      for (final AnnotPoint pt in editor.pending) {
        canvas.drawCircle(Offset(pt.x * w, pt.y * h), 5, p);
      }
    }

    for (final AnnotationRecord a in editor.annotations) {
      final List<Offset> pts = <Offset>[
        for (final AnnotPoint p in a.points) Offset(p.x * w, p.y * h),
      ];
      final bool selected =
          editor.annotations.indexOf(a) == editor.selectedAnnotation;
      final Color c = a.kind == AnnotationKind.dimension
          ? const Color(0xFFFFC94A)
          : (selected ? AppColors.blue600 : AppColors.navy800);
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 3 : 2
        ..color = c;
      if (pts.length >= 2) {
        final Path path = Path()
          ..moveTo(pts[0].dx, pts[0].dy)
          ..lineTo(pts[1].dx, pts[1].dy);
        canvas.drawPath(path, paint);
        if (a.kind == AnnotationKind.dimension) {
          // end ticks
          for (final Offset o in pts) {
            canvas.drawCircle(o, 4, Paint()..color = c);
          }
        }
      }
      if (a.kind == AnnotationKind.marker && pts.isNotEmpty) {
        canvas.drawCircle(pts.first, 7, Paint()..color = c);
        canvas.drawCircle(pts.first, 7, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.white);
      }
      if (a.kind == AnnotationKind.text && pts.isNotEmpty) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: a.text,
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final Rect bg = Rect.fromLTWH(
            pts.first.dx, pts.first.dy - 18, tp.width + 8, tp.height + 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(bg, const Radius.circular(4)),
          Paint()..color = const Color(0xCCFFF6D6),
        );
        tp.paint(canvas, pts.first + const Offset(4, -16));
      }
      if (a.kind == AnnotationKind.dimension && pts.length == 2) {
        final String label = a.measuredM != null
            ? _fmt(a.measuredM!)
            : 'manual (no calibration)';
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              backgroundColor: const Color(0xFFFFE9A8),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final Offset mid = Offset(
            (pts[0].dx + pts[1].dx) / 2, (pts[0].dy + pts[1].dy) / 2);
        tp.paint(canvas, mid + const Offset(6, -20));
      }
    }

    if (editor.pending.isNotEmpty && editor.tool == EditorTool.calibrate) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: editor.pending.length == 1
              ? 'Tap the second point'
              : '${editor.pending.length} corner(s) marked',
          style: const TextStyle(
              color: AppColors.white,
              backgroundColor: AppColors.navy900,
              fontSize: 12,
              fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, const Offset(8, 8));
    }
  }

  static String _fmt(double m) {
    final double mm = m * 1000;
    if (mm < 1000) {
      return '${mm.toStringAsFixed(mm < 10 ? 2 : 1)} mm';
    }
    return '${m.toStringAsFixed(3)} m';
  }

  @override
  bool shouldRepaint(_AnnotationOverlayPainter old) =>
      old.editor != editor ||
      old.displayWidth != displayWidth ||
      old.displayHeight != displayHeight;
}
