/// Minimal linear algebra for the Phase 08 viewer — pure Dart, no
/// dependency, no game engine. Column-major 4×4 matrices follow the glTF
/// convention so loaded scenes and our own writers share one layout.
///
/// Everything here is deterministic and unit-testable headlessly: the
/// renderer, picking, explode and section maths all sit on these types.
library;

import 'dart:math' as math;
import 'dart:typed_data';

class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const Vec3 zero = Vec3(0, 0, 0);
  static const Vec3 one = Vec3(1, 1, 1);
  static const Vec3 up = Vec3(0, 1, 0);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);
  Vec3 operator -() => Vec3(-x, -y, -z);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 cross(Vec3 o) => Vec3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  double get length => math.sqrt(dot(this));
  double get lengthSquared => dot(this);

  Vec3 normalized() {
    final double len = length;
    if (len < 1e-12) {
      return Vec3.zero;
    }
    return this * (1.0 / len);
  }

  Vec3 lerp(Vec3 o, double t) => Vec3(
        x + (o.x - x) * t,
        y + (o.y - y) * t,
        z + (o.z - z) * t,
      );

  bool get isFinite =>
      x.isFinite && y.isFinite && z.isFinite;

  @override
  String toString() => 'Vec3(${x.toStringAsFixed(4)}, '
      '${y.toStringAsFixed(4)}, ${z.toStringAsFixed(4)})';
}

/// Unit quaternion (glTF order: x, y, z, w).
class Quat {
  const Quat(this.x, this.y, this.z, this.w);

  final double x;
  final double y;
  final double z;
  final double w;

  static const Quat identity = Quat(0, 0, 0, 1);

  static Quat fromAxisAngle(Vec3 axis, double radians) {
    final Vec3 n = axis.normalized();
    final double half = radians * 0.5;
    final double s = math.sin(half);
    return Quat(n.x * s, n.y * s, n.z * s, math.cos(half));
  }

  Quat normalized() {
    final double len = math.sqrt(x * x + y * y + z * z + w * w);
    if (len < 1e-12) {
      return identity;
    }
    return Quat(x / len, y / len, z / len, w / len);
  }

  /// Normalised linear interpolation — sufficient for viewer playback and
  /// deterministic in tests (no spherical arc surprises).
  Quat nlerp(Quat o, double t) {
    double dx = o.x, dy = o.y, dz = o.z, dw = o.w;
    // Dot < 0 takes the short way round.
    if (x * dx + y * dy + z * dz + w * dw < 0) {
      dx = -dx;
      dy = -dy;
      dz = -dz;
      dw = -dw;
    }
    return Quat(
      x + (dx - x) * t,
      y + (dy - y) * t,
      z + (dz - z) * t,
      w + (dw - w) * t,
    ).normalized();
  }

  bool get isFinite =>
      x.isFinite && y.isFinite && z.isFinite && w.isFinite;
}

/// Column-major 4×4 matrix (glTF layout: m[0] is column 0 row 0).
class Mat4 {
  Mat4._(this.m);

  final Float64List m;

  factory Mat4.identity() => Mat4._(Float64List.fromList(const <double>[
        1, 0, 0, 0, //
        0, 1, 0, 0, //
        0, 0, 1, 0, //
        0, 0, 0, 1,
      ]));

  factory Mat4.fromList(List<double> values) {
    if (values.length != 16) {
      throw ArgumentError('Mat4 needs 16 values, got ${values.length}');
    }
    return Mat4._(Float64List.fromList(values));
  }

  double operator [](int i) => m[i];

  /// this × other (apply [other] first, then this) — glTF node composition
  /// `world = parent * local`.
  Mat4 multiply(Mat4 other) {
    final Float64List a = m;
    final Float64List b = other.m;
    final Float64List out = Float64List(16);
    for (int col = 0; col < 4; col++) {
      for (int row = 0; row < 4; row++) {
        double sum = 0;
        for (int k = 0; k < 4; k++) {
          sum += a[k * 4 + row] * b[col * 4 + k];
        }
        out[col * 4 + row] = sum;
      }
    }
    return Mat4._(out);
  }

  static Mat4 translation(Vec3 t) => Mat4._(Float64List.fromList(<double>[
        1, 0, 0, 0, //
        0, 1, 0, 0, //
        0, 0, 1, 0, //
        t.x, t.y, t.z, 1,
      ]));

  static Mat4 scale(Vec3 s) => Mat4._(Float64List.fromList(<double>[
        s.x, 0, 0, 0, //
        0, s.y, 0, 0, //
        0, 0, s.z, 0, //
        0, 0, 0, 1,
      ]));

  static Mat4 rotation(Quat q) {
    final double xx = q.x * q.x;
    final double yy = q.y * q.y;
    final double zz = q.z * q.z;
    final double xy = q.x * q.y;
    final double xz = q.x * q.z;
    final double yz = q.y * q.z;
    final double wx = q.w * q.x;
    final double wy = q.w * q.y;
    final double wz = q.w * q.z;
    return Mat4._(Float64List.fromList(<double>[
      1 - 2 * (yy + zz), 2 * (xy + wz), 2 * (xz - wy), 0, //
      2 * (xy - wz), 1 - 2 * (xx + zz), 2 * (yz + wx), 0, //
      2 * (xz + wy), 2 * (yz - wx), 1 - 2 * (xx + yy), 0, //
      0, 0, 0, 1,
    ]));
  }

  /// T × R × S — the glTF TRS composition.
  static Mat4 fromTRS(Vec3 t, Quat r, Vec3 s) =>
      translation(t).multiply(rotation(r)).multiply(scale(s));

  Vec3 transformPoint(Vec3 p) {
    final Float64List a = m;
    final double x = a[0] * p.x + a[4] * p.y + a[8] * p.z + a[12];
    final double y = a[1] * p.x + a[5] * p.y + a[9] * p.z + a[13];
    final double z = a[2] * p.x + a[6] * p.y + a[10] * p.z + a[14];
    final double w = a[3] * p.x + a[7] * p.y + a[11] * p.z + a[15];
    if ((w - 1.0).abs() < 1e-9 || w == 0) {
      return Vec3(x, y, z);
    }
    return Vec3(x / w, y / w, z / w);
  }

  /// Direction transform that ignores translation (normals under rigid +
  /// uniform-scale transforms — our generator never emits skew).
  Vec3 transformDirection(Vec3 p) {
    final Float64List a = m;
    return Vec3(
      a[0] * p.x + a[4] * p.y + a[8] * p.z,
      a[1] * p.x + a[5] * p.y + a[9] * p.z,
      a[2] * p.x + a[6] * p.y + a[10] * p.z,
    );
  }

  /// General inverse (cofactor method). Returns null when singular.
  Mat4? inverse() {
    final Float64List a = m;
    final Float64List inv = Float64List(16);
    inv[0] = a[5] * a[10] * a[15] - a[5] * a[11] * a[14] - a[9] * a[6] * a[15] +
        a[9] * a[7] * a[14] + a[13] * a[6] * a[11] - a[13] * a[7] * a[10];
    inv[4] = -a[4] * a[10] * a[15] + a[4] * a[11] * a[14] + a[8] * a[6] * a[15] -
        a[8] * a[7] * a[14] - a[12] * a[6] * a[11] + a[12] * a[7] * a[10];
    inv[8] = a[4] * a[9] * a[15] - a[4] * a[11] * a[13] - a[8] * a[5] * a[15] +
        a[8] * a[7] * a[13] + a[12] * a[5] * a[11] - a[12] * a[7] * a[9];
    inv[12] = -a[4] * a[9] * a[14] + a[4] * a[10] * a[13] + a[8] * a[5] * a[14] -
        a[8] * a[6] * a[13] - a[12] * a[5] * a[10] + a[12] * a[6] * a[9];
    inv[1] = -a[1] * a[10] * a[15] + a[1] * a[11] * a[14] + a[9] * a[2] * a[15] -
        a[9] * a[3] * a[14] - a[13] * a[2] * a[11] + a[13] * a[3] * a[10];
    inv[5] = a[0] * a[10] * a[15] - a[0] * a[11] * a[14] - a[8] * a[2] * a[15] +
        a[8] * a[3] * a[14] + a[12] * a[2] * a[11] - a[12] * a[3] * a[10];
    inv[9] = -a[0] * a[9] * a[15] + a[0] * a[11] * a[13] + a[8] * a[1] * a[15] -
        a[8] * a[3] * a[13] - a[12] * a[1] * a[11] + a[12] * a[3] * a[9];
    inv[13] = a[0] * a[9] * a[14] - a[0] * a[10] * a[13] - a[8] * a[1] * a[14] +
        a[8] * a[2] * a[13] + a[12] * a[1] * a[10] - a[12] * a[2] * a[9];
    inv[2] = a[1] * a[6] * a[15] - a[1] * a[7] * a[14] - a[5] * a[2] * a[15] +
        a[5] * a[3] * a[14] + a[13] * a[2] * a[7] - a[13] * a[3] * a[6];
    inv[6] = -a[0] * a[6] * a[15] + a[0] * a[7] * a[14] + a[4] * a[2] * a[15] -
        a[4] * a[3] * a[14] - a[12] * a[2] * a[7] + a[12] * a[3] * a[6];
    inv[10] = a[0] * a[5] * a[15] - a[0] * a[7] * a[13] - a[4] * a[1] * a[15] +
        a[4] * a[3] * a[13] + a[12] * a[1] * a[7] - a[12] * a[3] * a[5];
    inv[14] = -a[0] * a[5] * a[14] + a[0] * a[6] * a[13] + a[4] * a[1] * a[14] -
        a[4] * a[2] * a[13] - a[12] * a[1] * a[6] + a[12] * a[2] * a[5];
    inv[3] = -a[1] * a[6] * a[11] + a[1] * a[7] * a[10] + a[5] * a[2] * a[11] -
        a[5] * a[3] * a[10] - a[9] * a[2] * a[7] + a[9] * a[3] * a[6];
    inv[7] = a[0] * a[6] * a[11] - a[0] * a[7] * a[10] - a[4] * a[2] * a[11] +
        a[4] * a[3] * a[10] + a[8] * a[2] * a[7] - a[8] * a[3] * a[6];
    inv[11] = -a[0] * a[5] * a[11] + a[0] * a[7] * a[9] + a[4] * a[1] * a[11] -
        a[4] * a[3] * a[9] - a[8] * a[1] * a[7] + a[8] * a[3] * a[5];
    inv[15] = a[0] * a[5] * a[10] - a[0] * a[6] * a[9] - a[4] * a[1] * a[10] +
        a[4] * a[2] * a[9] + a[8] * a[1] * a[6] - a[8] * a[2] * a[5];

    double det = a[0] * inv[0] + a[1] * inv[4] + a[2] * inv[8] + a[3] * inv[12];
    if (det.abs() < 1e-12) {
      return null;
    }
    det = 1.0 / det;
    for (int i = 0; i < 16; i++) {
      inv[i] *= det;
    }
    return Mat4._(inv);
  }

  /// Right-handed look-at view matrix (eye → target, +y up).
  static Mat4 lookAt(Vec3 eye, Vec3 target, Vec3 up) {
    final Vec3 f = (target - eye).normalized();
    final Vec3 s = f.cross(up).normalized();
    final Vec3 u = s.cross(f);
    return Mat4._(Float64List.fromList(<double>[
      s.x, u.x, -f.x, 0, //
      s.y, u.y, -f.y, 0, //
      s.z, u.z, -f.z, 0, //
      -s.dot(eye), -u.dot(eye), f.dot(eye), 1,
    ]));
  }

  /// Right-handed perspective projection (glTF clip space, z ∈ [-1, 1]).
  static Mat4 perspective(double fovYRadians, double aspect, double near,
      double far) {
    final double f = 1.0 / math.tan(fovYRadians / 2);
    final Float64List out = Float64List(16);
    out[0] = f / aspect;
    out[5] = f;
    out[10] = (far + near) / (near - far);
    out[11] = -1;
    out[14] = (2 * far * near) / (near - far);
    return Mat4._(out);
  }

  /// Transform a point by the full matrix including perspective divide.
  List<double> transformVec4(List<double> v) {
    final Float64List a = m;
    return <double>[
      a[0] * v[0] + a[4] * v[1] + a[8] * v[2] + a[12] * v[3],
      a[1] * v[0] + a[5] * v[1] + a[9] * v[2] + a[13] * v[3],
      a[2] * v[0] + a[6] * v[1] + a[10] * v[2] + a[14] * v[3],
      a[3] * v[0] + a[7] * v[1] + a[11] * v[2] + a[15] * v[3],
    ];
  }
}

/// Axis-aligned bounding box.
class Aabb {
  Aabb.empty()
      : min = const Vec3(double.infinity, double.infinity, double.infinity),
        max = const Vec3(
            double.negativeInfinity, double.negativeInfinity, double.negativeInfinity);

  Aabb(this.min, this.max);

  Vec3 min;
  Vec3 max;

  bool get isEmpty => min.x > max.x;

  void expand(Vec3 p) {
    min = Vec3(
      math.min(min.x, p.x),
      math.min(min.y, p.y),
      math.min(min.z, p.z),
    );
    max = Vec3(
      math.max(max.x, p.x),
      math.max(max.y, p.y),
      math.max(max.z, p.z),
    );
  }

  void expandAabb(Aabb other) {
    if (other.isEmpty) {
      return;
    }
    expand(other.min);
    expand(other.max);
  }

  Vec3 get center => Vec3(
        (min.x + max.x) / 2,
        (min.y + max.y) / 2,
        (min.z + max.z) / 2,
      );

  Vec3 get size => max - min;

  double get diagonal => size.length;

  Aabb transformed(Mat4 m) {
    if (isEmpty) {
      return Aabb.empty();
    }
    final Aabb out = Aabb.empty();
    for (int i = 0; i < 8; i++) {
      out.expand(m.transformPoint(Vec3(
        (i & 1) == 0 ? min.x : max.x,
        (i & 2) == 0 ? min.y : max.y,
        (i & 4) == 0 ? min.z : max.z,
      )));
    }
    return out;
  }

  bool get isFinite => min.isFinite && max.isFinite;
}
