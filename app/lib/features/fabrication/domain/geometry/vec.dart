/// Minimal immutable vector math for the fabrication geometry engine.
///
/// Hand-rolled on purpose: the app carries no math dependency, and the
/// operations below are the complete set the eight fabrication families
/// need. Everything is canonical SI (metres, radians) — angles enter the
/// engines in radians and only the UI converts to degrees.
library;

import 'dart:math' as math;

/// 2D vector — pattern-space geometry (metres).
class Vec2 {
  const Vec2(this.x, this.y);

  final double x;
  final double y;

  static const Vec2 zero = Vec2(0, 0);

  Vec2 operator +(Vec2 o) => Vec2(x + o.x, y + o.y);
  Vec2 operator -(Vec2 o) => Vec2(x - o.x, y - o.y);
  Vec2 operator *(double s) => Vec2(x * s, y * s);
  Vec2 operator -() => Vec2(-x, -y);

  double get length => math.sqrt(x * x + y * y);
  double get lengthSquared => x * x + y * y;

  double dot(Vec2 o) => x * o.x + y * o.y;

  /// Z-component of the 3D cross product (signed area doubled for unit
  /// edges): positive when `o` is counter-clockwise from this vector.
  double cross(Vec2 o) => x * o.y - y * o.x;

  double distanceTo(Vec2 o) => (this - o).length;

  Vec2 normalized() {
    final double len = length;
    if (len == 0) return Vec2.zero;
    return Vec2(x / len, y / len);
  }

  /// Rotation by [angle] radians, counter-clockwise.
  Vec2 rotated(double angle) {
    final double c = math.cos(angle);
    final double s = math.sin(angle);
    return Vec2(x * c - y * s, x * s + y * c);
  }

  Vec2 perpendicular() => Vec2(-y, x);

  Vec2 lerp(Vec2 o, double t) =>
      Vec2(x + (o.x - x) * t, y + (o.y - y) * t);

  bool isFinite() => x.isFinite && y.isFinite;

  @override
  bool operator ==(Object other) =>
      other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() =>
      'Vec2(${x.toStringAsPrecision(12)}, ${y.toStringAsPrecision(12)})';
}

/// 3D vector — component-space geometry (metres).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const Vec3 zero = Vec3(0, 0, 0);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double get length => math.sqrt(x * x + y * y + z * z);
  double get lengthSquared => x * x + y * y + z * z;

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 cross(Vec3 o) => Vec3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  double distanceTo(Vec3 o) => (this - o).length;

  Vec3 normalized() {
    final double len = length;
    if (len == 0) return Vec3.zero;
    return Vec3(x / len, y / len, z / len);
  }

  bool isFinite() => x.isFinite && y.isFinite && z.isFinite;

  @override
  bool operator ==(Object other) =>
      other is Vec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() =>
      'Vec3(${x.toStringAsPrecision(12)}, ${y.toStringAsPrecision(12)}, '
      '${z.toStringAsPrecision(12)})';
}
