/// glTF animation sampling for the viewer: bounded, deterministic,
/// honest about what it plays.
///
/// Supported: `translation` / `rotation` / `scale` channels with
/// `LINEAR` or `STEP` interpolation, looped or clamped. Unsupported
/// (morph weights, CATMULLROM) never reach here — the loader refused
/// them — and the player reports `unsupported` for an empty track set
/// instead of pretending motion exists.
///
/// The motion is educational visual playback of component transforms as
/// authored in the file (bearing spin, gear counter-rotation, cylinder
/// extension…). It is not a simulation: no physics, loads, stresses,
/// fluids or certification claims.
library;

import 'dart:typed_data';

import 'dart:math' as math;

import 'glb_loader.dart';
import 'math3d.dart';
import 'scene_graph.dart';

enum AnimationState { idle, playing, unsupported }

class AnimationPlayer {
  AnimationPlayer(this.scene);

  final SceneGraph scene;

  int _clipIndex = 0;
  double _time = 0;
  bool _playing = false;
  bool _loop = true;

  AnimationState get state {
    if (clips.isEmpty) {
      return AnimationState.unsupported;
    }
    return _playing ? AnimationState.playing : AnimationState.idle;
  }

  List<GltfAnimation> get clips => scene.gltf.animations;
  int get clipIndex => _clipIndex;
  double get time => _time;
  bool get isPlaying => _playing;
  bool get loop => _loop;

  double get duration =>
      clips.isEmpty ? 0 : clips[_clipIndex].duration;

  void selectClip(int index) {
    if (index < 0 || index >= clips.length) {
      return;
    }
    _clipIndex = index;
    _time = 0;
    scene.clearAnimationOverrides();
  }

  void setLoop(bool loop) => _loop = loop;

  void play() {
    if (clips.isEmpty) {
      return;
    }
    if (_time >= duration && duration > 0) {
      _time = 0;
    }
    _playing = true;
  }

  void pause() => _playing = false;

  void stop() {
    _playing = false;
    _time = 0;
    scene.clearAnimationOverrides();
  }

  /// Advance by [dtSeconds] and write the sampled transforms into the
  /// scene. Returns false when playback finished (non-looping).
  bool advance(double dtSeconds) {
    if (!_playing || clips.isEmpty) {
      return _playing;
    }
    _time += dtSeconds;
    final double dur = duration;
    if (_time > dur) {
      if (_loop && dur > 0) {
        _time = _time % dur;
      } else {
        _time = dur;
        _playing = false;
        _apply(_time); // hold the last frame
        return false;
      }
    }
    _apply(_time);
    return _playing;
  }

  void _apply(double t) {
    final GltfAnimation clip = clips[_clipIndex];
    for (final GltfAnimationChannel ch in clip.channels) {
      final _Sampled sample = _sample(ch, t);
      // Compose a local TRS override on top of the node's authored
      // transform: animated channels replace that component entirely
      // (glTF semantics).
      final GltfNode node = scene.gltf.nodes[ch.targetNode];
      Vec3 tr = node.translation;
      Quat ro = node.rotation;
      Vec3 sc = node.scale;
      switch (ch.path) {
        case 'translation':
          tr = Vec3(sample.v[0], sample.v[1], sample.v[2]);
          break;
        case 'rotation':
          ro = Quat(sample.v[0], sample.v[1], sample.v[2], sample.v[3])
              .normalized();
          break;
        case 'scale':
          sc = Vec3(sample.v[0], sample.v[1], sample.v[2]);
          break;
        default:
          break;
      }
      scene.setAnimationOverride(
          ch.targetNode, Mat4.fromTRS(tr, ro, sc));
    }
  }

  static _Sampled _sample(GltfAnimationChannel ch, double t) {
    final Float32List times = ch.times;
    final int comps = ch.path == 'rotation' ? 4 : 3;
    if (times.isEmpty) {
      return _Sampled(List<double>.filled(comps, 0));
    }
    if (t <= times.first) {
      return _Sampled(_slice(ch.values, 0, comps));
    }
    if (t >= times.last) {
      return _Sampled(
          _slice(ch.values, times.length - 1, comps));
    }
    // Binary search for the enclosing key.
    int lo = 0;
    int hi = times.length - 1;
    while (hi - lo > 1) {
      final int mid = (lo + hi) >> 1;
      if (times[mid] <= t) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    if (ch.interpolation == 'STEP') {
      return _Sampled(_slice(ch.values, lo, comps));
    }
    final double t0 = times[lo];
    final double t1 = times[hi];
    final double span = t1 - t0;
    final double f = span <= 1e-12 ? 0.0 : (t - t0) / span;
    final List<double> a = _slice(ch.values, lo, comps);
    final List<double> b = _slice(ch.values, hi, comps);
    if (comps == 4) {
      // Quaternion: nlerp for a short, stable path.
      final Quat qa = Quat(a[0], a[1], a[2], a[3]).normalized();
      final Quat qb = Quat(b[0], b[1], b[2], b[3]).normalized();
      final Quat q = qa.nlerp(qb, f);
      return _Sampled(<double>[q.x, q.y, q.z, q.w]);
    }
    return _Sampled(List<double>.generate(
        comps, (i) => a[i] + (b[i] - a[i]) * f));
  }

  static List<double> _slice(Float32List values, int index, int comps) {
    final int base = index * comps;
    if (base + comps > values.length) {
      return List<double>.filled(comps, 0);
    }
    return List<double>.generate(comps, (i) => values[base + i]);
  }

  /// Seek without playing (scrubbing).
  void seek(double t) {
    final double dur = duration;
    _time = dur <= 0 ? 0 : math.max(0, math.min(t, dur));
    if (clips.isNotEmpty) {
      _apply(_time);
    }
  }
}

class _Sampled {
  _Sampled(this.v);

  final List<double> v;
}
