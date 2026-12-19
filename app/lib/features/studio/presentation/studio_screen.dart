/// m71 — Mechanical Design Studio (Phase 09 §3, §14).
///
/// Touch-first assembly workspace: component palette, canvas with
/// grid/snap/pan/zoom/fit/reset, selection with accessible action
/// buttons (no gesture-only operations), constraint editing through
/// the properties sheet (m72), simulation controls separated into a
/// distinct motion bar (playback ≠ input speed), and save/export
/// wiring.
///
/// Premium white-and-blue industrial presentation on the shared
/// theme; Manrope throughout via AppTypography.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/phase09_repository.dart';
import '../application/studio_controller.dart';
import '../application/studio_providers.dart';
import '../domain/assembly_dto.dart';
import '../domain/component_geometry.dart';
import '../domain/constraints.dart';
import '../domain/kinematics_engine.dart';
import '../domain/studio_types.dart';
import 'properties_sheet.dart';
import 'studio_painters.dart';

class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({required this.assemblyId, super.key});

  /// Row id of the saved assembly to open; null starts/continues the
  /// in-memory draft.
  final String? assemblyId;

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  Size _canvasSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _ticker = Ticker(_onTick);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureLoaded());
  }

  @override
  void didUpdateWidget(StudioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assemblyId != widget.assemblyId) _ensureLoaded();
  }

  void _ensureLoaded() {
    final StudioController c = ref.read(studioControllerProvider);
    if (widget.assemblyId != null) {
      if (c.persistedId != widget.assemblyId) {
        _load(widget.assemblyId!);
      }
    } else if (c.persistedId != null) {
      // Explicit "new draft" navigation.
      c.startNewDraft();
    } else if (c.assembly.components.isEmpty && c.assembly.name == 'Untitled assembly') {
      // First entry with no prior session — nothing to do.
    }
  }

  Future<void> _load(String id) async {
    final MechanicalAssemblyRepository repo =
        MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
    try {
      final MechanicalAssemblyRow? row = await repo.byId(id);
      if (row == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('That assembly no longer exists.')));
          context.pop();
        }
        return;
      }
      final MechanicalAssembly doc = repo.load(id, row);
      if (!mounted) return;
      ref.read(studioControllerProvider).loadDocument(doc, id: id);
    } on AssemblyFormatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('This saved assembly cannot be opened (${e.reason}).')));
      context.pop();
    }
  }

  void _onTick(Duration elapsed) {
    final double dt =
        (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    if (dt > 0 && dt < 1) {
      ref.read(studioControllerProvider).tick(dt);
    }
  }

  void _syncTicker(StudioController c) {
    if (c.clock.playing && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!c.clock.playing && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final StudioController c = ref.read(studioControllerProvider);
    final MechanicalAssemblyRepository repo =
        MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
    try {
      final MechanicalAssembly saved = c.assembly;
      final ({String id, int revision}) result =
          await repo.save(c.persistedId, saved);
      c.markSaved(result.id, savedDocument: saved, revision: result.revision);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved · revision ${result.revision}'),
          duration: const Duration(seconds: 1)));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Save failed — nothing was written.')));
    }
  }

  Future<void> _renameDialog() async {
    final StudioController c = ref.read(studioControllerProvider);
    final TextEditingController field =
        TextEditingController(text: c.assembly.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Rename assembly'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, field.text.trim()),
              child: const Text('Rename')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      ref.read(studioControllerProvider).rename(name);
    }
  }

  Future<void> _deleteAssembly() async {
    final StudioController c = ref.read(studioControllerProvider);
    final String? id = c.persistedId;
    if (id == null) {
      _notify('Draft not saved — nothing to delete.');
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete assembly?'),
        content: Text(
            '"${c.assembly.name}" will be removed. '
            'This cannot be undone.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final MechanicalAssemblyRepository repo =
        MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
    await repo.delete(id);
    c.startNewDraft();
    if (mounted) context.pop();
  }

  Future<void> _duplicateAssembly() async {
    final StudioController c = ref.read(studioControllerProvider);
    final String? id = c.persistedId;
    if (id == null) {
      _notify('Save the assembly before duplicating it.');
      return;
    }
    final MechanicalAssemblyRepository repo =
        MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
    final String newId = await repo.duplicate(id);
    _notify('Duplicated as a new assembly.');
    if (mounted) {
      // The replacement screen's initState opens the new id itself.
      context.pushReplacementNamed('designStudioEdit',
          queryParameters: <String, String>{'assembly': newId});
    }
  }

  Future<void> _assignProject() async {
    final StudioController c = ref.read(studioControllerProvider);
    final List<ProjectRow> projects =
        await ref.read(appDatabaseProvider).watchProjectList(now: DateTime.now()).first;
    if (!mounted) return;
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text('Assign to project', style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              title: const Text('No project'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final ProjectRow p in projects)
              ListTile(
                title: Text(p.name),
                onTap: () => Navigator.pop(ctx, p.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    c.setProject(picked.isEmpty ? null : picked);
    if (c.persistedId != null) {
      final MechanicalAssemblyRepository repo =
          MechanicalAssemblyRepository(ref.read(appDatabaseProvider));
      await repo.setProject(c.persistedId!, picked.isEmpty ? null : picked);
    }
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final StudioController c = ref.watch(studioControllerProvider);
    _syncTicker(c);
    final MotionFrame frame = c.currentFrame();
    final List<ValidationIssue> issues = c.kinematics.issues;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(c),
            if (c.simBlockReason != null) _blockBanner(c),
            ..._issueBanner(issues, c),
            Expanded(child: _canvas(c, frame)),
            // Preserve canvas space on narrow, large-text screens while
            // keeping the existing controls reachable by scrolling.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.42,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _toolbar(c),
                    _motionBar(c),
                    _palette(c),
                    _actions(c),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(StudioController c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.smm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => context.pop(),
              borderRadius: BorderRadius.circular(AppRadius.thumbWell),
              child: const SizedBox(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                child: Icon(Icons.arrow_back_rounded,
                    size: 24, color: AppColors.navy900),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.16,
                  ),
                  child: SingleChildScrollView(
                    child: Text(c.assembly.name, style: AppTypography.pageTitle),
                  ),
                ),
                Text(
                  c.dirty ? 'Unsaved changes' : 'Saved',
                  style: AppTypography.pageSubtitle,
                ),
              ],
            ),
          ),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: <Widget>[
          Semantics(
            button: true,
            label: 'Undo',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.canUndo ? () => c.undo() : null,
              icon: const Icon(Icons.undo_rounded),
              tooltip: 'Undo',
            ),
          ),
          Semantics(
            button: true,
            label: 'Redo',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.canRedo ? () => c.redo() : null,
              icon: const Icon(Icons.redo_rounded),
              tooltip: 'Redo',
            ),
          ),
          Semantics(
            button: true,
            label: 'Save assembly',
            excludeSemantics: true,
            child: IconButton(
              onPressed: _save,
              icon: Icon(Icons.save_rounded,
                  color: c.dirty ? AppColors.blue600 : AppColors.ink400),
              tooltip: 'Save',
            ),
          ),
          Semantics(
            button: true,
            label: 'Assembly menu',
            excludeSemantics: true,
            child: PopupMenuButton<String>(
              onSelected: (String v) {
                switch (v) {
                  case 'rename':
                    _renameDialog();
                  case 'duplicate':
                    _duplicateAssembly();
                  case 'project':
                    _assignProject();
                  case 'export':
                    context.pushNamed('assemblyExport');
                  case 'delete':
                    _deleteAssembly();
                }
              },
              itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                    value: 'rename', child: Text('Rename')),
                const PopupMenuItem<String>(
                    value: 'duplicate', child: Text('Duplicate')),
                const PopupMenuItem<String>(
                    value: 'project', child: Text('Assign project')),
                const PopupMenuItem<String>(
                    value: 'export', child: Text('Export…')),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text('Delete',
                      style: TextStyle(color: AppColors.danger)),
                ),
              ],
            ),
          ),
          ]),
        ],
      ),
    );
  }

  Widget _blockBanner(StudioController c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.smm),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(AppRadius.thumbWell),
        border: Border.all(color: AppColors.dangerLine),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.error_outline_rounded,
              size: 18, color: AppColors.danger),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Simulation stopped: ${c.simBlockReason}',
              style: AppTypography.fieldError.copyWith(fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: c.resetSimulation,
            child: const Text('Reset time'),
          ),
        ],
      ),
    );
  }

  List<Widget> _issueBanner(List<ValidationIssue> issues, StudioController c) {
    final List<ValidationIssue> errors =
        issues.where((ValidationIssue i) => i.isBlocking).toList();
    final List<ValidationIssue> warnings =
        issues.where((ValidationIssue i) => !i.isBlocking).toList();
    if (errors.isEmpty && warnings.isEmpty) return const <Widget>[];
    final ValidationIssue? first = errors.isNotEmpty ? errors.first : warnings.first;
    final bool isError = errors.isNotEmpty;
    return <Widget>[
      Container(
        margin: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xs),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.smm, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: isError ? AppColors.dangerBg : AppColors.statusWarningBg,
          borderRadius: BorderRadius.circular(AppRadius.thumbWell),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.warning_amber_rounded,
              size: 16,
              color: isError ? AppColors.danger : AppColors.statusWarningFg,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                '${first!.message}'
                '${errors.length + warnings.length > 1 ? ' (+${errors.length + warnings.length - 1} more)' : ''}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isError
                      ? AppColors.danger
                      : AppColors.statusWarningFg,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _canvas(StudioController c, MotionFrame frame) {
    return LayoutBuilder(
      builder: (BuildContext ctx, BoxConstraints constraints) {
        _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
        return ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (TapDownDetails d) {
              final String? hit = _hitTest(c, d.localPosition);
              c.select(hit);
            },
            onLongPressStart: (LongPressStartDetails d) {
              final String? hit = _hitTest(c, d.localPosition);
              if (hit != null) {
                c.select(hit);
                c.beginGesture();
              }
            },
            onLongPressMoveUpdate: (LongPressMoveUpdateDetails d) {
              final String? id = c.selectedId;
              if (id == null) return;
              final StudioComponent? comp = c.assembly.componentById(id);
              if (comp == null) return;
              // Convert the current global focal point to world.
              final Offset local = d.localPosition;
              final OffsetLike w = c.viewport.screenToWorld(
                  local.dx, local.dy, _canvasSize.width, _canvasSize.height);
              c.moveTransient(id, w.dx, w.dy);
            },
            onLongPressEnd: (LongPressEndDetails d) => c.endGesture(),
            onScaleStart: (ScaleStartDetails d) {
              // One finger on a component drags it; anywhere else pans.
              final String? hit = _hitTest(c, d.localFocalPoint);
              if (hit != null && d.pointerCount == 1) {
                c.select(hit);
                c.beginGesture();
                _dragging = hit;
              } else {
                _dragging = null;
              }
            },
            onScaleUpdate: (ScaleUpdateDetails d) {
              if (_dragging != null && d.pointerCount == 1) {
                final OffsetLike w = c.viewport.screenToWorld(
                    d.localFocalPoint.dx,
                    d.localFocalPoint.dy,
                    _canvasSize.width,
                    _canvasSize.height);
                c.moveTransient(_dragging!, w.dx, w.dy);
              } else {
                // Pan by focal delta; pinch zoom via scale change.
                c.panBy(d.focalPointDelta.dx, d.focalPointDelta.dy);
                if (d.pointerCount > 1 && d.scale != _lastScale && _lastScale > 0) {
                  c.zoom(d.scale / _lastScale);
                }
                _lastScale = d.scale;
              }
            },
            onScaleEnd: (ScaleEndDetails d) {
              if (_dragging != null) c.endGesture();
              _dragging = null;
              _lastScale = 0;
            },
            child: CustomPaint(
              painter: AssemblyPainter(controller: c, frame: frame),
              size: Size.infinite,
            ),
          ),
        );
      },
    );
  }

  String? _dragging;
  double _lastScale = 0;

  /// World-space hit test: nearest component whose bounding circle
  /// contains the point (belts use their pulleys' area).
  String? _hitTest(StudioController c, Offset screenPt) {
    final OffsetLike w = c.viewport.screenToWorld(screenPt.dx, screenPt.dy,
        _canvasSize.width, _canvasSize.height);
    String? best;
    double bestDist = double.infinity;
    for (final StudioComponent comp in c.assembly.components) {
      final double r = comp.kind == StudioComponentKind.belt
          ? 0.012 // taps near the belt line (its ends are pulleys)
          : boundingRadiusM(comp);
      final double dx = w.dx - comp.xM;
      final double dy = w.dy - comp.yM;
      final double dist = math.sqrt(dx * dx + dy * dy);
      if (dist <= math.max(r, 0.008) && dist < bestDist) {
        best = comp.id;
        bestDist = dist;
      }
    }
    return best;
  }

  Widget _toolbar(StudioController c) {
    final String snapLabel = c.snapOn
        ? 'Snap ${(c.snapSpacingM * 1000).toStringAsFixed(0)} mm'
        : 'Snap off';
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter, vertical: AppSpacing.xs),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            _toolChip(
              label: 'Grid',
              icon: Icons.grid_on_rounded,
              active: c.gridOn,
              onTap: c.toggleGrid,
            ),
            const SizedBox(width: AppSpacing.sm),
            _toolChip(
              label: snapLabel,
              icon: Icons.center_focus_strong_rounded,
              active: c.snapOn,
              onTap: c.snapOn
                  ? c.cycleSnapSpacing
                  : c.toggleSnap,
              onLongPress: c.toggleSnap,
            ),
            const SizedBox(width: AppSpacing.sm),
            _toolChip(
              label: 'Fit',
              icon: Icons.fit_screen_rounded,
              active: false,
              onTap: () => c.fitView(_canvasSize.width, _canvasSize.height),
            ),
            const SizedBox(width: AppSpacing.sm),
            _toolChip(
              label: 'Reset view',
              icon: Icons.home_rounded,
              active: false,
              onTap: c.resetViewport,
            ),
            const SizedBox(width: AppSpacing.sm),
            _toolChip(
              label: 'Zoom −',
              icon: Icons.zoom_out_rounded,
              active: false,
              onTap: () => c.zoom(1 / 1.3),
            ),
            const SizedBox(width: AppSpacing.sm),
            _toolChip(
              label: 'Zoom +',
              icon: Icons.zoom_in_rounded,
              active: false,
              onTap: () => c.zoom(1.3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolChip({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.optionChipPadH + 2,
              vertical: AppSpacing.xs + 1),
          decoration: BoxDecoration(
            color: active ? AppColors.blue600 : AppColors.white,
            borderRadius: BorderRadius.circular(AppSpacing.optionChipRadius),
            border: Border.all(
                color: active ? AppColors.blue600 : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon,
                  size: 15,
                  color: active ? AppColors.white : AppColors.ink600),
              const SizedBox(width: AppSpacing.xs),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? AppColors.white : AppColors.ink600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _motionBar(StudioController c) {
    final bool playing = c.clock.playing;
    return Container(
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.xs, AppSpacing.gutter, 0),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.smm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: <Widget>[
          Semantics(
            button: true,
            label: playing ? 'Pause simulation' : 'Play simulation',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.playPause,
              iconSize: 22,
              icon: Icon(playing
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded),
              color: AppColors.blue600,
              tooltip: playing ? 'Pause' : 'Play',
            ),
          ),
          Semantics(
            button: true,
            label: 'Single step',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.singleStep,
              iconSize: 20,
              icon: const Icon(Icons.skip_next_rounded),
              tooltip: 'Step ${kStudioStepSeconds}s',
            ),
          ),
          Semantics(
            button: true,
            label: 'Reset simulation time',
            excludeSemantics: true,
            child: IconButton(
              onPressed: c.resetSimulation,
              iconSize: 20,
              icon: const Icon(Icons.replay_rounded),
              tooltip: 'Reset time',
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          PopupMenuButton<double>(
            tooltip: 'Playback speed',
            onSelected: c.setPlayback,
            itemBuilder: (BuildContext ctx) => const <PopupMenuEntry<double>>[
              PopupMenuItem<double>(value: 0.25, child: Text('0.25×')),
              PopupMenuItem<double>(value: 0.5, child: Text('0.5×')),
              PopupMenuItem<double>(value: 1.0, child: Text('1×')),
              PopupMenuItem<double>(value: 2.0, child: Text('2×')),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs + 2, vertical: AppSpacing.xxs + 1),
              decoration: BoxDecoration(
                color: AppColors.surface100,
                borderRadius:
                    BorderRadius.circular(AppSpacing.optionChipRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '${_fmt(c.clock.playbackSpeed)}× playback',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                'Input ${c.kinematics.inputSpeedRpm.toStringAsFixed(0)} RPM '
                '${c.kinematics.inputDirection.label}',
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy900),
              ),
              Text(
                't = ${c.clock.time.toStringAsFixed(2)} s',
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.ink500),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
    );
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Widget _palette(StudioController c) {
    final List<(StudioPaletteItem, String, IconData)> items =
        <(StudioPaletteItem, String, IconData)>[
      (StudioPaletteItem.gear, 'Gear', Icons.settings_rounded),
      (StudioPaletteItem.shaft, 'Shaft', Icons.drag_handle_rounded),
      (StudioPaletteItem.bearing, 'Bearing', Icons.radio_button_unchecked),
      (StudioPaletteItem.pulley, 'Pulley', Icons.circle_rounded),
      (StudioPaletteItem.belt, 'Belt', Icons.linear_scale),
      (StudioPaletteItem.linkage, 'Linkage', Icons.alt_route),
      (StudioPaletteItem.motor, 'Motor', Icons.bolt_rounded),
    ];
    return Container(
      height: 56,
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        children: <Widget>[
          for (final (StudioPaletteItem item, String label, IconData icon)
              in items)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Semantics(
                button: true,
                label: 'Add $label',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(AppSpacing.optionChipRadius),
                  onTap: () {
                    final OffsetLike p = c.dropAtScreenCenter(
                        _canvasSize.width, _canvasSize.height);
                    if (c.addComponent(item, p.dx, p.dy).isEmpty) {
                      _notify('Assembly limit: $kMaxAssemblyComponents components.');
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.optionChipRadius),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(icon, size: 16, color: AppColors.blue600),
                        const SizedBox(width: AppSpacing.xs),
                        Text(label,
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navy900)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions(StudioController c) {
    final bool hasSel = c.selected != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.xs, AppSpacing.gutter, AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          Semantics(
              button: true,
              label: 'Component properties',
              excludeSemantics: true,
              child: FilledButton.icon(
                onPressed: hasSel
                    ? () => showPropertiesSheet(context, ref)
                    : null,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Properties'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                  minimumSize: const Size(0, AppSizes.actionHeight),
                ),
              ),
          ),
          Semantics(
              button: true,
              label: 'Motion readout',
              excludeSemantics: true,
              child: OutlinedButton.icon(
                onPressed: () => context.pushNamed('motionReadout'),
                icon: const Icon(Icons.show_chart_rounded, size: 18),
                label: const Text('Motion'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppSizes.actionHeight),
                ),
              ),
          ),
          Semantics(
              button: true,
              label: 'Assembly export',
              excludeSemantics: true,
              child: OutlinedButton.icon(
                onPressed: () => context.pushNamed('assemblyExport'),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text('Export'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppSizes.actionHeight),
                ),
              ),
          ),
        ],
      ),
    );
  }
}
