/// Canvas painter for the software-rendered viewer: fills the
/// depth-sorted triangles the pipeline produced, strokes the selected
/// component's outline and draws the measure overlay (pick markers +
/// point-to-point distance in model units).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../application/viewer_session.dart';
import '../domain/math3d.dart';
import '../domain/render_pipeline.dart';
import '../domain/scene_graph.dart';

class ViewerPainter extends CustomPainter {
  ViewerPainter({required this.session});

  final ViewerSession session;

  @override
  void paint(Canvas canvas, Size size) {
    // Dark-navy stage: navy900 base with an navy800 radial lift behind
    // the model (tokens only — no invented colours).
    final Rect rect = Offset.zero & size;
    final Paint bg = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.85,
        colors: const <Color>[AppColors.navy800, AppColors.navy900],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    final List<ScreenTriangle> tris =
        session.buildFrame(size.width, size.height);
    if (tris.isEmpty) {
      return;
    }

    // Batch fills by packed colour to cut paint state changes.
    final Map<int, Path> byColor = <int, Path>{};
    final Path selected = Path();
    final String? selectedId = session.selectedComponentId;
    for (final ScreenTriangle t in tris) {
      final Path p = byColor.putIfAbsent(t.color, () => Path());
      p.moveTo(t.x0, t.y0);
      p.lineTo(t.x1, t.y1);
      p.lineTo(t.x2, t.y2);
      p.close();
      if (selectedId != null && t.componentId == selectedId) {
        selected.moveTo(t.x0, t.y0);
        selected.lineTo(t.x1, t.y1);
        selected.lineTo(t.x2, t.y2);
        selected.close();
      }
    }
    final Paint fill = Paint()..style = PaintingStyle.fill;
    for (final MapEntry<int, Path> e in byColor.entries) {
      fill.color = Color(0xFF000000 | e.key);
      canvas.drawPath(e.value, fill);
    }

    if (selectedId != null) {
      // Selection feedback: brand-blue outline over the chosen
      // component's triangles (identity comes from node names).
      final Paint outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF3D9BFF);
      canvas.drawPath(selected, outline);
    }

    _paintMeasure(canvas, size);
  }

  void _paintMeasure(Canvas canvas, Size size) {
    final List<SceneHit> picks = session.measurePicks;
    if (picks.isEmpty) {
      return;
    }
    final RenderCamera camera = session.camera;
    final double aspect =
        size.width <= 0 || size.height <= 0 ? 1 : size.width / size.height;
    final Mat4 viewProj =
        camera.projectionMatrix(aspect).multiply(camera.viewMatrix());

    List<double>? project(SceneHit hit) {
      final List<double> clip = viewProj
          .transformVec4(<double>[hit.pointM.x, hit.pointM.y, hit.pointM.z, 1]);
      if (clip[3] <= 1e-6) {
        return null;
      }
      return <double>[
        (clip[0] / clip[3] * 0.5 + 0.5) * size.width,
        (0.5 - clip[1] / clip[3] * 0.5) * size.height,
      ];
    }

    final Paint dot = Paint()..color = const Color(0xFFFFC94A);
    final Paint line = Paint()
      ..color = const Color(0xFFFFC94A)
      ..strokeWidth = 2;
    final List<List<double>> screen = <List<double>>[];
    for (final SceneHit h in picks) {
      final List<double>? p = project(h);
      if (p != null) {
        screen.add(p);
      }
    }
    if (screen.length == 2) {
      canvas.drawLine(Offset(screen[0][0], screen[0][1]),
          Offset(screen[1][0], screen[1][1]), line);
    }
    for (final List<double> p in screen) {
      canvas.drawCircle(Offset(p[0], p[1]), 6, dot);
      canvas.drawCircle(Offset(p[0], p[1]), 6, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.navy900);
    }
  }

  @override
  bool shouldRepaint(ViewerPainter oldDelegate) =>
      oldDelegate.session != session;
}
