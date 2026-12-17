/// m67 viewer session: owns the camera, tools, explode/section/measure
/// state and the animation clock for one open model.
///
/// A `ChangeNotifier` held by the screen (not a global provider) so
/// per-frame orbit drags stay local; the painter listens through
/// `Listenable`. All geometry decisions delegate to the domain
/// pipeline — this class only sequences state and enforces the rules
/// (selection identity, measure limits, explode animation, honest
/// status transitions).
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/animation_player.dart';
import '../domain/math3d.dart';
import '../domain/render_pipeline.dart';
import '../domain/scene_graph.dart';
import 'model_repository.dart';

enum ViewerTool { rotate, explode, measure, layers }

enum ViewerStatus { loading, ready, unavailableModel, unsupportedDevice, renderingFailure }

class ViewerSession extends ChangeNotifier {
  ViewerSession();

  ViewerStatus _status = ViewerStatus.loading;
  LoadedModel? _model;
  String? _errorDetail;

  final RenderCamera camera = RenderCamera();

  ViewerTool _tool = ViewerTool.rotate;
  double _explodeFactor = 0;
  double _explodeTarget = 0;
  bool _sectionOn = false;
  double _sectionOffset = 0; // -0.5..0.5 of bbox diagonal
  String? _selectedId;
  final Set<String> _hidden = <String>{};
  AnimationPlayer? _animation;
  double _animationTime = 0;
  final List<SceneHit> _measurePicks = <SceneHit>[];
  bool _sectionSupported = true;

  ViewerStatus get status => _status;
  LoadedModel? get model => _model;
  String? get errorDetail => _errorDetail;
  ViewerTool get tool => _tool;
  double get explodeFactor => _explodeFactor;
  double get explodeTarget => _explodeTarget;
  bool get sectionOn => _sectionOn;
  double get sectionOffset => _sectionOffset;
  String? get selectedComponentId => _selectedId;
  Set<String> get hiddenComponents => Set<String>.unmodifiable(_hidden);
  AnimationPlayer? get animation => _animation;
  double get animationTime => _animationTime;
  List<SceneHit> get measurePicks => List<SceneHit>.unmodifiable(_measurePicks);
  bool get sectionSupported => _sectionSupported;

  // ── lifecycle ──────────────────────────────────────────────────────

  void setLoading() {
    _status = ViewerStatus.loading;
    _model = null;
    _errorDetail = null;
    notifyListeners();
  }

  void setModel(LoadedModel loaded) {
    _model = loaded;
    _status = ViewerStatus.ready;
    _errorDetail = null;
    _selectedId = null;
    _hidden.clear();
    _measurePicks.clear();
    _explodeFactor = 0;
    _explodeTarget = 0;
    _sectionOn = false;
    _sectionOffset = 0;
    _animation = loaded.gltf.animations.isEmpty
        ? null
        : AnimationPlayer(loaded.scene);
    _animationTime = 0;
    final Aabb bounds = loaded.scene.boundsAtAssembled;
    camera.fit(bounds);
    notifyListeners();
  }

  void setFailure(ModelLoadException e) {
    _status = switch (e.failure) {
      ModelLoadFailure.unavailableModel => ViewerStatus.unavailableModel,
      ModelLoadFailure.unsupportedDevice => ViewerStatus.unsupportedDevice,
      ModelLoadFailure.renderingFailure => ViewerStatus.renderingFailure,
    };
    _errorDetail = e.detail;
    _model = null;
    notifyListeners();
  }

  /// Catch-all for unexpected render-time errors (the honest
  /// `rendering-failure` state with the reason preserved).
  void setRenderError(String detail) {
    _status = ViewerStatus.renderingFailure;
    _errorDetail = detail;
    notifyListeners();
  }

  // ── tools ──────────────────────────────────────────────────────────

  void setTool(ViewerTool tool) {
    _tool = tool;
    if (tool != ViewerTool.measure) {
      _measurePicks.clear();
    }
    if (tool == ViewerTool.explode) {
      _explodeTarget = 1;
    } else if (tool == ViewerTool.rotate) {
      _explodeTarget = 0;
    }
    notifyListeners();
  }

  /// Cycle explode when the button is pressed again (active ⇄ idle) —
  /// the approved states are idle / orbiting / exploded / measuring
  /// with the active button solid blue.
  void toggleExplode() {
    if (_explodeTarget > 0.5) {
      _explodeTarget = 0;
      if (_tool == ViewerTool.explode) {
        _tool = ViewerTool.rotate;
      }
    } else {
      _explodeTarget = 1;
      _tool = ViewerTool.explode;
    }
    notifyListeners();
  }

  // ── explode animation (deterministic lerp toward the target) ───────

  /// Advance the explode factor toward its target. Called from the
  /// screen's ticker; [dtSeconds] is real time. Returns true while it
  /// is still moving.
  bool tickExplode(double dtSeconds) {
    if ((_explodeFactor - _explodeTarget).abs() < 1e-4) {
      if (_explodeFactor != _explodeTarget) {
        _explodeFactor = _explodeTarget;
        notifyListeners();
      }
      return false;
    }
    const double speed = 2.2; // full travel in ~0.45 s
    _explodeFactor += _explodeTarget > _explodeFactor
        ? speed * dtSeconds
        : -speed * dtSeconds;
    _explodeFactor = _explodeFactor.clamp(0.0, 1.0);
    notifyListeners();
    return true;
  }

  /// Direct slider control: sets factor AND target together (the
  /// user's hand is the animation while dragging).
  void setExplodeValue(double value) {
    _explodeFactor = value.clamp(0.0, 1.0);
    _explodeTarget = _explodeFactor;
    if (_explodeFactor > 0.01 && _tool == ViewerTool.rotate) {
      _tool = ViewerTool.explode;
    } else if (_explodeFactor <= 0.01 && _tool == ViewerTool.explode) {
      _tool = ViewerTool.rotate;
    }
    notifyListeners();
  }

  void resetExplodeImmediately() {
    _explodeFactor = _explodeTarget;
    notifyListeners();
  }

  // ── camera ─────────────────────────────────────────────────────────

  void orbit(double dx, double dy) {
    camera.orbit(dx * 0.008, -dy * 0.008);
    notifyListeners();
  }

  void pan(double dx, double dy, double viewportHeight) {
    camera.pan(dx, dy, viewportHeight);
    notifyListeners();
  }

  void zoom(double factor) {
    camera.zoom(factor);
    notifyListeners();
  }

  void resetCamera() {
    final Aabb b = _model?.scene.boundsAtAssembled ?? Aabb.empty();
    camera.reset(b.isEmpty ? Vec3.zero : b.center,
        b.isEmpty ? 0.1 : math.max(b.diagonal * 0.5, 1e-4));
    notifyListeners();
  }

  void fitModel() {
    final Aabb? b = _model?.scene.boundsAtAssembled;
    if (b != null && !b.isEmpty) {
      camera.fit(b);
      notifyListeners();
    }
  }

  // ── selection / layers ─────────────────────────────────────────────

  void selectComponent(String? id) {
    _selectedId = id;
    notifyListeners();
  }

  void setComponentVisible(String id, bool visible) {
    if (visible) {
      _hidden.remove(id);
    } else {
      _hidden.add(id);
      if (_selectedId == id) {
        _selectedId = null;
      }
    }
    notifyListeners();
  }

  void showAllComponents() {
    _hidden.clear();
    notifyListeners();
  }

  // ── section (genuine clip plane facing the camera) ─────────────────

  void toggleSection() {
    _sectionOn = !_sectionOn;
    if (_sectionOn) {
      final Aabb? b = _model?.scene.boundsAtAssembled;
      _sectionOffset = 0;
      _sectionSupported = b != null && !b.isEmpty;
    }
    notifyListeners();
  }

  void setSectionOffset(double offset) {
    _sectionOffset = offset.clamp(-0.5, 0.5);
    notifyListeners();
  }

  SectionPlane? get sectionPlane {
    final LoadedModel? m = _model;
    if (!_sectionOn || m == null || !_sectionSupported) {
      return null;
    }
    final Aabb b = m.scene.boundsAtAssembled;
    if (b.isEmpty) {
      return null;
    }
    // Plane faces the viewer: normal = eye − target direction.
    final Vec3 n = (camera.eye - camera.target).normalized();
    final Vec3 point = b.center + n * (_sectionOffset * b.diagonal);
    return SectionPlane(pointM: point, normal: n);
  }

  // ── measurement ────────────────────────────────────────────────────

  /// Tap in measure mode: raycast into MODEL space (metres). Two picks
  /// give a point-to-point distance — screen pixels are never used.
  /// Returns true when a surface was hit.
  bool pickAt(double px, double py, double width, double height) {
    final LoadedModel? m = _model;
    if (m == null || width <= 0 || height <= 0) {
      return false;
    }
    final SceneHit? hit = const RenderPipeline().pick(
      scene: m.scene,
      camera: camera,
      width: width,
      height: height,
      px: px,
      py: py,
      explodeFactor: _explodeFactor,
      section: sectionPlane,
    );
    if (hit == null) {
      return false;
    }
    if (_measurePicks.length >= 2) {
      _measurePicks.clear();
    }
    _measurePicks.add(hit);
    // A pick also selects the component it landed on — identity stays
    // consistent between Measure and Layers.
    _selectedId = hit.componentId;
    notifyListeners();
    return true;
  }

  void clearMeasure() {
    _measurePicks.clear();
    notifyListeners();
  }

  /// Point-to-point distance in metres, or null without two picks.
  double? measureDistanceM() {
    if (_measurePicks.length != 2) {
      return null;
    }
    return RenderPipeline.pointDistanceM(
        _measurePicks[0].pointM, _measurePicks[1].pointM);
  }

  // ── animation ──────────────────────────────────────────────────────

  void toggleAnimation() {
    final AnimationPlayer? a = _animation;
    if (a == null) {
      return;
    }
    if (a.isPlaying) {
      a.pause();
    } else {
      a.play();
    }
    notifyListeners();
  }

  void stopAnimation() {
    _animation?.stop();
    _animationTime = 0;
    notifyListeners();
  }

  void selectAnimationClip(int index) {
    _animation?.selectClip(index);
    _animationTime = 0;
    notifyListeners();
  }

  /// Advance playback by [dtSeconds]; returns true while playing.
  bool tickAnimation(double dtSeconds) {
    final AnimationPlayer? a = _animation;
    if (a == null || !a.isPlaying) {
      return false;
    }
    final bool stillPlaying = a.advance(dtSeconds);
    _animationTime = a.time;
    notifyListeners();
    return stillPlaying;
  }

  // ── frame ──────────────────────────────────────────────────────────

  RenderSettings renderSettings() => RenderSettings(
        section: sectionPlane,
        selectedComponentId: _selectedId,
        explodeFactor: _explodeFactor,
      );

  /// The frame builder used by the painter — kept here so tests can
  /// drive the exact same path the UI uses.
  List<ScreenTriangle> buildFrame(double width, double height) {
    final LoadedModel? m = _model;
    if (m == null || _status != ViewerStatus.ready) {
      return const <ScreenTriangle>[];
    }
    return RenderPipeline().buildFrame(
      scene: m.scene,
      camera: camera,
      width: width,
      height: height,
      settings: renderSettings(),
    );
  }
}
