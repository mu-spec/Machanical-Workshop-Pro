/// m67 — 3D Viewer (crop `11-3d-viewer.png` is the visual authority).
///
/// Back + title "3D Viewer" + subtitle "View and inspect mechanical
/// components"; a large dark-navy rounded panel holds the LIVE
/// software-rendered GLB (never a picture); the cube icon at the top
/// right opens Model details (primary action); the tool row is
/// Rotate (outline) / Explode (solid-blue-active) / Measure / Layers —
/// every button functional, none decorative.
library;

import 'package:flutter/material.dart';
import '../../../data/database/app_database.dart' show ModelDocumentRow;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/repositories/phase08_repository.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../application/model_repository.dart';
import '../application/viewer_session.dart';
import '../domain/model_manifest.dart';
import 'model_details_screen.dart';
import 'viewer_painter.dart';

/// One repository for the whole app: asset bundle + imported rows.
/// Overridable in tests.
final Provider<ModelRepository> modelRepositoryProvider =
    Provider<ModelRepository>((Ref ref) => ModelRepository(
          bundle: rootBundle,
          imported: ModelDocumentRepository(ref.watch(appDatabaseProvider)),
        ));

class ModelViewerScreen extends ConsumerStatefulWidget {
  const ModelViewerScreen({
    super.key,
    this.entry,
    this.importedRow,
    this.entryId,
    this.importedId,
  });

  final ModelEntry? entry;

  /// Imported model row (mutually exclusive with [entry]).
  final ModelDocumentRow? importedRow;

  /// Route-level ids: resolved through the repository on open.
  final String? entryId;
  final String? importedId;

  @override
  ConsumerState<ModelViewerScreen> createState() => _ModelViewerScreenState();
}

class _ModelViewerScreenState extends ConsumerState<ModelViewerScreen>
    with SingleTickerProviderStateMixin {
  late final ViewerSession _session;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final GlobalKey _panelKey = GlobalKey();
  Size _panelSize = Size.zero;
  double _lastPinchScale = 1;

  @override
  void initState() {
    super.initState();
    _session = ViewerSession();
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    _session.setLoading();
    final ModelRepository repo = ref.read(modelRepositoryProvider);
    try {
      final LoadedModel loaded;
      if (widget.importedRow != null) {
        loaded = await repo.loadImported(widget.importedRow!);
      } else if (widget.importedId != null) {
        final ModelDocumentRow? row =
            await ModelDocumentRepository(ref.read(appDatabaseProvider))
                .byId(widget.importedId!);
        if (row == null) {
          throw const ModelLoadException(
              ModelLoadFailure.unavailableModel,
              'imported model record not found');
        }
        loaded = await repo.loadImported(row);
      } else if (widget.entry == null && widget.entryId != null) {
        final ModelManifest manifest = await repo.loadManifest();
        ModelEntry? found;
        for (final ModelEntry e in manifest.models) {
          if (e.id == widget.entryId) {
            found = e;
            break;
          }
        }
        if (found == null) {
          throw const ModelLoadException(
              ModelLoadFailure.unavailableModel,
              'model id not present in the manifest');
        }
        loaded = await repo.loadEntry(found);
      } else {
        loaded = await repo.loadEntry(widget.entry!);
      }
      if (mounted) {
        _session.setModel(loaded);
      }
    } on ModelLoadException catch (e) {
      if (mounted) {
        _session.setFailure(e);
      }
    } on Object catch (e) {
      if (mounted) {
        _session.setRenderError(e.toString());
      }
    }
  }

  void _onTick(Duration elapsed) {
    final double dt = _lastTick == Duration.zero
        ? 0
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0) {
      return;
    }
    bool busy = _session.tickExplode(dt);
    if (_session.tickAnimation(dt)) {
      busy = true;
    }
    if (!busy && _panelKey.currentContext != null) {
      _panelSize = (_panelKey.currentContext!.findRenderObject()! as RenderBox)
          .size;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _session.dispose();
    super.dispose();
  }

  void _openDetails() {
    final ModelEntry? e =
        widget.entry ?? _session.model?.entry;
    if (e == null) {
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModelDetailsScreen(entry: e),
    ));
  }

  void _showLayers() {
    final LoadedModel? m = _session.model;
    if (m == null) {
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setSheet) {
          final String? sel = _session.selectedComponentId;
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
              children: <Widget>[
                Text('Layers', style: AppTypography.sectionTitle),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tap to select · eye toggles visibility',
                  style: AppTypography.cardSubtitle?.copyWith(
                      color: AppColors.ink500),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final c in m.scene.components)
                  ListTile(
                    dense: true,
                    selected: c.id == sel,
                    title: Text(c.label),
                    leading: IconButton(
                      icon: Icon(
                        _session.hiddenComponents.contains(c.id)
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                      ),
                      onPressed: () {
                        _session.setComponentVisible(
                            c.id, _session.hiddenComponents.contains(c.id));
                        setSheet(() {});
                      },
                    ),
                    onTap: () {
                      _session.selectComponent(c.id);
                      setSheet(() {});
                    },
                  ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () {
                    _session.showAllComponents();
                    setSheet(() {});
                  },
                  child: const Text('Show all components'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // ── header (crop 11) ─────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.sm, AppSpacing.lg, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('viewer3d.back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: AppColors.navy900),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('3D Viewer',
                            style: AppTypography.pageTitle),
                        Text('View and inspect mechanical components',
                            style: AppTypography.cardSubtitle
                                ?.copyWith(color: AppColors.ink500)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── dark panel with the live render ─────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                child: Container(
                  key: const ValueKey<String>('viewer3d.panel'),
                  decoration: BoxDecoration(
                    color: AppColors.navy900,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final Size size = Size(c.maxWidth, c.maxHeight);
                      _panelSize = size;
                      return Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          _buildStage(size),
                          // cube → Model details (primary action)
                          Positioned(
                            top: AppSpacing.md,
                            right: AppSpacing.md,
                            child: Material(
                              color: AppColors.white.withValues(alpha: 0.10),
                              shape: const CircleBorder(),
                              child: IconButton(
                                key: const ValueKey<String>(
                                    'viewer3d.details'),
                                tooltip: 'Model details',
                                onPressed: _openDetails,
                                icon: const Icon(Icons.view_in_ar_rounded,
                                    color: AppColors.white),
                              ),
                            ),
                          ),
                          if (_session.status == ViewerStatus.ready)
                            _buildOverlayChrome(size),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            // ── tool row (crop 11) ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.md),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _toolButton(ViewerTool.rotate, 'Rotate'),
                    const SizedBox(width: AppSpacing.sm),
                    _toolButton(ViewerTool.explode, 'Explode'),
                    const SizedBox(width: AppSpacing.sm),
                    _toolButton(ViewerTool.measure, 'Measure'),
                    const SizedBox(width: AppSpacing.sm),
                    _toolButton(ViewerTool.layers, 'Layers'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStage(Size size) {
    switch (_session.status) {
      case ViewerStatus.loading:
        return const Center(
          key: ValueKey<String>('viewer3d.status.loading'),
          child: CircularProgressIndicator(color: AppColors.white),
        );
      case ViewerStatus.unavailableModel:
        return _statusMessage(
          'viewer3d.status.unavailable',
          Icons.folder_off_outlined,
          'Model unavailable',
          'The model file could not be read or is missing from this '
          'device.',
        );
      case ViewerStatus.unsupportedDevice:
        return _statusMessage(
          'viewer3d.status.unsupported',
          Icons.phonelink_lock_outlined,
          'Unsupported device',
          'This device does not meet the offline rendering budget '
          '(triangles, texture size or node count) for this model. '
          'Nothing is downsampled behind your back.',
        );
      case ViewerStatus.renderingFailure:
        return _statusMessage(
          'viewer3d.status.failure',
          Icons.error_outline_rounded,
          'Rendering failed',
          _session.errorDetail ?? 'The model could not be rendered.',
        );
      case ViewerStatus.ready:
        return GestureDetector(
          key: const ValueKey<String>('viewer3d.canvas'),
          behavior: HitTestBehavior.opaque,
          onScaleStart: (ScaleStartDetails d) {
            _lastPinchScale = 1;
          },
          onScaleUpdate: (ScaleUpdateDetails d) {
            if (d.pointerCount == 1) {
              if (_session.tool != ViewerTool.measure) {
                _session.orbit(d.focalPointDelta.dx, d.focalPointDelta.dy);
              }
            } else if (d.pointerCount >= 2) {
              // Two fingers: pan with the focal move, pinch-zoom
              // incrementally (cumulative scale → per-frame factor).
              _session.pan(d.focalPointDelta.dx, d.focalPointDelta.dy,
                  size.height);
              if (d.scale > 0 && (d.scale - _lastPinchScale).abs() > 0.005) {
                _session.zoom(d.scale / _lastPinchScale);
                _lastPinchScale = d.scale;
              }
            }
          },
          onScaleEnd: (ScaleEndDetails d) {
            _lastPinchScale = 1;
          },
          onTapUp: (TapUpDetails d) {
            if (_session.tool != ViewerTool.measure) {
              return;
            }
            final RenderBox? box =
                _panelKey.currentContext?.findRenderObject() as RenderBox?;
            if (box == null) {
              return;
            }
            final Offset local = box.globalToLocal(d.globalPosition);
            _session.pickAt(local.dx, local.dy, size.width, size.height);
          },
          child: CustomPaint(
            painter: ViewerPainter(session: _session),
            child: const SizedBox.expand(),
          ),
        );
    }
  }

  Widget _statusMessage(String key, IconData icon, String title, String body) {
    return Padding(
      key: ValueKey<String>(key),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: AppColors.white.withValues(alpha: 0.72), size: 36),
          const SizedBox(height: AppSpacing.sm),
          Text(title,
              textAlign: TextAlign.center,
              style: AppTypography.cardTitle
                  ?.copyWith(color: AppColors.white)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppTypography.cardSubtitle
                ?.copyWith(color: AppColors.white.withValues(alpha: 0.72)),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () {
              _session.setLoading();
              _load();
            },
            child: const Text('Retry',
                style: TextStyle(color: Color(0xFF7FC4FF))),
          ),
        ],
      )),
    );
  }

  /// Compact in-panel chrome: selected component chip, measure readout,
  /// section slider, animation transport — only what the active tool
  /// needs (crop 11 stays clean).
  Widget _buildOverlayChrome(Size size) {
    final List<Widget> chips = <Widget>[];

    final String? selName = _selectedName();
    if (selName != null) {
      chips.add(_chip(Icons.branding_watermark_outlined, selName));
    }
    final double? dist = _session.measureDistanceM();
    if (dist != null) {
      chips.add(_chip(
        Icons.straighten_rounded,
        _formatDistance(dist),
        color: const Color(0xFFFFC94A),
      ));
    }
    if (_session.measurePicks.length == 1 && dist == null) {
      chips.add(_chip(Icons.touch_app_outlined, 'Tap a second point…',
          color: const Color(0xFFFFC94A)));
    }

    return Positioned(
      left: AppSpacing.md,
      bottom: AppSpacing.md,
      right: AppSpacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: chips,
          ),
          if (_session.explodeFactor > 0.01 ||
              _session.explodeTarget > 0.5) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            _glassRow(
              child: Row(
                children: <Widget>[
                  const Text('Explode',
                      style: TextStyle(color: AppColors.white, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      key: const ValueKey<String>('viewer3d.explodeSlider'),
                      value: _session.explodeFactor,
                      onChanged: (double v) => _session.setExplodeValue(v),
                      activeColor: AppColors.blue500,
                      inactiveColor: AppColors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  Text('${(_session.explodeFactor * 100).round()}%',
                      style: const TextStyle(
                          color: AppColors.white, fontSize: 12)),
                ],
              ),
            ),
          ],
          if (_session.sectionOn) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            _glassRow(
              child: Row(
                children: <Widget>[
                  const Text('Section',
                      style: TextStyle(color: AppColors.white, fontSize: 12)),
                  Expanded(
                    child: Slider(
                      key: const ValueKey<String>('viewer3d.sectionSlider'),
                      value: _session.sectionOffset,
                      min: -0.5,
                      max: 0.5,
                      onChanged: _session.setSectionOffset,
                      activeColor: AppColors.blue500,
                      inactiveColor: AppColors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('viewer3d.sectionClose'),
                    onPressed: _session.toggleSection,
                    icon: const Icon(Icons.close,
                        color: AppColors.white, size: 16),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _glassRow({required Widget child}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.navy900.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );

  Widget _chip(IconData icon, String label, {Color? color}) {
    // Explicitly tinted measurement chips are pale; the default glass chip
    // is dark. Use a foreground suited to the actual surface.
    final Color foreground = color == null ? AppColors.white : AppColors.navy900;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? AppColors.navy900.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 6),
          Flexible(child: Text(label,
              style: TextStyle(color: foreground, fontSize: 12))),
        ],
      ),
    );
  }

  String? _selectedName() {
    final String? id = _session.selectedComponentId;
    final LoadedModel? m = _session.model;
    if (id == null || m == null) {
      return null;
    }
    for (final c in m.scene.components) {
      if (c.id == id) {
        return c.label;
      }
    }
    return null;
  }

  static String _formatDistance(double metres) {
    final double mm = metres * 1000;
    if (mm < 1000) {
      return '${mm.toStringAsFixed(mm < 10 ? 2 : 1)} mm';
    }
    return '${(metres).toStringAsFixed(3)} m';
  }

  Widget _toolButton(ViewerTool tool, String label) {
    final bool active = _session.tool == tool ||
        (tool == ViewerTool.explode && _session.explodeTarget > 0.5);
    final Key key = ValueKey<String>('tool.${tool.name}');
    if (active) {
      return FilledButton(
        key: key,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blue600,
          foregroundColor: AppColors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () => _onTool(tool),
        child: Text(label, style: const TextStyle(fontSize: 13)),
      );
    }
    return OutlinedButton(
      key: key,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy900,
        side: const BorderSide(color: AppColors.borderStrong),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () => _onTool(tool),
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }

  void _onTool(ViewerTool tool) {
    switch (tool) {
      case ViewerTool.rotate:
        _session.setTool(ViewerTool.rotate);
      case ViewerTool.explode:
        _session.toggleExplode();
      case ViewerTool.measure:
        _session.setTool(
            _session.tool == ViewerTool.measure
                ? ViewerTool.rotate
                : ViewerTool.measure);
      case ViewerTool.layers:
        _showLayers();
    }
  }
}

/// Extra in-panel controls (reset / fit / section / animation) — a
/// compact row under the stage so the four approved tool buttons keep
/// the crop's proportions.
class ViewerSecondaryBar extends StatelessWidget {
  const ViewerSecondaryBar({super.key, required this.session});

  final ViewerSession session;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        children: <Widget>[
          TextButton(
            key: const ValueKey<String>('viewer3d.reset'),
            onPressed: session.resetCamera,
            child: const Text('Reset'),
          ),
          TextButton(
            key: const ValueKey<String>('viewer3d.fit'),
            onPressed: session.fitModel,
            child: const Text('Fit'),
          ),
          TextButton(
            key: const ValueKey<String>('viewer3d.section'),
            onPressed: session.toggleSection,
            child: Text(session.sectionOn ? 'Section on' : 'Section'),
          ),
          if (session.animation != null)
            TextButton(
              key: const ValueKey<String>('viewer3d.play'),
              onPressed: session.toggleAnimation,
              child: Text(
                  session.animation!.isPlaying ? 'Pause' : 'Play'),
            ),
        ],
      ),
    );
  }
}
