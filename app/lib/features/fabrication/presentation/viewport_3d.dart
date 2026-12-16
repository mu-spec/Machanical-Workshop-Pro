/// m43 — 3D viewport: orbit / pan / zoom / reset over the engine's mesh.
///
/// The mesh comes from `FabricationEngine.buildMesh` (the same model the
/// pattern is derived from — never re-derived or decorated geometry).
/// Camera: yaw + pitch orbit with painter's-algorithm depth sort and simple
/// directional shading. Touch: one finger orbits, two fingers pan and pinch
/// zoom, Reset returns to the default view.
library;

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/geometry/vec.dart';
import '../domain/pattern/pattern_dto.dart';

class Viewport3D extends StatefulWidget {
  const Viewport3D({
    required this.mesh,
    required this.design,
    super.key,
  });

  final List<Vec3> mesh; // triangle list (3 vertices per triangle)
  final PatternDesign? design;

  @override
  State<Viewport3D> createState() => _Viewport3DState();
}

class _Viewport3DState extends State<Viewport3D> {
  double _yaw = -0.7;
  double _pitch = 0.5;
  double _zoom = 1;
  Offset _pan = Offset.zero;
  Offset? _lastFocal;
  double? _lastScale;

  void _reset() {
    setState(() {
      _yaw = -0.7;
      _pitch = 0.5;
      _zoom = 1;
      _pan = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mesh.isEmpty) {
      return Container(
        color: AppColors.surface100,
        alignment: Alignment.center,
        child: Text(
          'No 3-D model for the current form — fix the inputs to build one.',
          style: AppTypography.emptyBody?.copyWith(color: AppColors.ink500),
        ),
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return GestureDetector(
          onScaleStart: (ScaleStartDetails d) => _lastFocal = d.focalPoint,
          onScaleUpdate: (ScaleUpdateDetails d) {
            setState(() {
              if (d.pointerCount == 1) {
                final Offset delta =
                    _lastFocal == null ? Offset.zero : d.focalPoint - _lastFocal!;
                _yaw += delta.dx * 0.01;
                _pitch = (_pitch + delta.dy * 0.01).clamp(-1.5, 1.5);
              } else {
                if (_lastFocal != null) {
                  _pan += d.focalPoint - _lastFocal!;
                }
                if (_lastScale != null && d.scale != 0) {
                  _zoom = (_zoom * (d.scale / _lastScale!)).clamp(0.2, 12);
                }
                _lastScale = d.scale;
              }
              _lastFocal = d.focalPoint;
            });
          },
          onScaleEnd: (_) {
            _lastFocal = null;
            _lastScale = null;
          },
          onDoubleTap: _reset,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: ClipRect(
                  child: CustomPaint(
                    painter: _MeshPainter(
                      mesh: widget.mesh,
                      yaw: _yaw,
                      pitch: _pitch,
                      zoom: _zoom,
                      pan: _pan,
                      viewport: Size(c.maxWidth, c.maxHeight),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: AppSpacing.sm,
                top: AppSpacing.sm,
                child: Column(
                  children: <Widget>[
                    _RoundBtn(
                      icon: Icons.zoom_in_map_rounded,
                      tip: 'Reset view',
                      onTap: _reset,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Drag to orbit · two fingers to pan and zoom · '
                    'double-tap to reset',
                    style: AppTypography.projectMeta?.copyWith(
                      color: AppColors.ink500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.tip, required this.onTap});
  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: CircleBorder(side: BorderSide(color: AppColors.border)),
      child: IconButton(
        icon: Icon(icon, size: 20, color: AppColors.navy900),
        tooltip: tip,
        onPressed: onTap,
      ),
    );
  }
}

class _MeshPainter extends CustomPainter {
  const _MeshPainter({
    required this.mesh,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.pan,
    required this.viewport,
  });

  final List<Vec3> mesh;
  final double yaw;
  final double pitch;
  final double zoom;
  final Offset pan;
  final Size viewport;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.surface100);
    if (mesh.length < 3) return;

    // Model bounds → fit.
    double minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    for (final Vec3 v in mesh) {
      minX = math.min(minX, v.x);
      minY = math.min(minY, v.y);
      minZ = math.min(minZ, v.z);
      maxX = math.max(maxX, v.x);
      maxY = math.max(maxY, v.y);
      maxZ = math.max(maxZ, v.z);
    }
    final double cx = (minX + maxX) / 2, cy = (minY + maxY) / 2, cz = (minZ + maxZ) / 2;
    final double ext = math.max(
      math.max(maxX - minX, maxY - minY),
      math.max(maxZ - minZ, 1e-6),
    );
    final double fit = math.min(size.width, size.height) * 0.7 / (ext * 1000);

    final double sy = math.sin(yaw), cyaw = math.cos(yaw);
    final double sp = math.sin(pitch), cp = math.cos(pitch);

    Offset project(Vec3 v) {
      final double x = (v.x - cx) * 1000, y = (v.y - cy) * 1000, z = (v.z - cz) * 1000;
      // yaw about z, then pitch about x.
      final double x1 = x * cyaw - y * sy;
      final double y1 = x * sy + y * cyaw;
      final double y2 = y1 * cp - z * sp;
      final double s = fit * zoom;
      return Offset(
        size.width / 2 + pan.dx + x1 * s,
        size.height / 2 + pan.dy - y2 * s,
      );
    }

    // Build triangle records with depth.
    final List<({Offset a, Offset b, Offset c2, double depth, double shade})>
        tris = <({Offset a, Offset b, Offset c2, double depth, double shade})>[];
    for (int i = 0; i + 2 < mesh.length; i += 3) {
      final Vec3 v0 = mesh[i], v1 = mesh[i + 1], v2 = mesh[i + 2];
      final Offset p0 = project(v0);
      final Offset p1 = project(v1);
      final Offset p2 = project(v2);
      // Face normal in model space for shading.
      final double ux = v1.x - v0.x, uy = v1.y - v0.y, uz = v1.z - v0.z;
      final double wx = v2.x - v0.x, wy = v2.y - v0.y, wz = v2.z - v0.z;
      double nx = uy * wz - uz * wy;
      double ny = uz * wx - ux * wz;
      double nz = ux * wy - uy * wx;
      final double nl = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nl > 0) {
        nx /= nl;
        ny /= nl;
        nz /= nl;
      }
      // Light from upper-left-front in camera space (approx: model space).
      final double lx = -0.4, ly = -0.6, lz = 0.7;
      final double lam = (nx * lx + ny * ly + nz * lz).abs();
      final double shade = 0.45 + 0.5 * lam;
      // Camera-space depth: after yaw+pitch, z2 of the centroid.
      final Vec3 mid = Vec3((v0.x + v1.x + v2.x) / 3, (v0.y + v1.y + v2.y) / 3,
          (v0.z + v1.z + v2.z) / 3);
      final double x = (mid.x - cx) * 1000, y = (mid.y - cy) * 1000, z = (mid.z - cz) * 1000;
      final double x1 = x * cyaw - y * sy;
      final double y1 = x * sy + y * cyaw;
      final double y2 = y1 * cp - z * sp;
      final double z2 = y1 * sp + z * cp;
      tris.add((
        a: p0,
        b: p1,
        c2: p2,
        depth: z2,
        shade: shade,
      ));
    }
    tris.sort((a, b) => a.depth.compareTo(b.depth));
    for (final t in tris) {
      final Path path = Path()
        ..moveTo(t.a.dx, t.a.dy)
        ..lineTo(t.b.dx, t.b.dy)
        ..lineTo(t.c2.dx, t.c2.dy)
        ..close();
      final double sh = t.shade;
      canvas.drawPath(
        path,
        Paint()
          ..color = Color.fromARGB(255, (30 + 160 * sh).round().clamp(0, 255),
              (70 + 150 * sh).round().clamp(0, 255), (120 + 110 * sh).round().clamp(0, 255))
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.navy900.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MeshPainter old) =>
      old.mesh != mesh ||
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.zoom != zoom ||
      old.pan != pan;
}
