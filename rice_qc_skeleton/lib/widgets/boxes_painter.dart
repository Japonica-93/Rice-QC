import 'package:flutter/material.dart';
import '../services/analyzer.dart';

class BoxesPainter extends CustomPainter {
  final List<Detection> detections;
  final List<Offset> pending;
  final TransformationController zoom;

  BoxesPainter(this.detections, this.pending, this.zoom) : super(repaint: zoom);

  @override
  void paint(Canvas canvas, Size size) {
    // Keep symbols readable at 8x without hiding the grain being inspected.
    final unit = 1 / zoom.value.getMaxScaleOnAxis();
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * unit
      ..color = const Color(0xb3000000);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * unit
      ..color = const Color(0xffffc43a);
    Offset screen(Offset p) => Offset(p.dx * size.width, p.dy * size.height);

    for (final p in pending) {
      final center = screen(p);
      canvas.drawCircle(center, 3.5 * unit, halo);
      canvas.drawCircle(center, 3.5 * unit, line);
    }
    for (final d in detections) {
      final rect = d.score == 0
          ? Rect.fromPoints(screen(d.box.topLeft), screen(d.box.bottomRight))
          : Rect.fromCenter(center: screen(d.box.center), width: 8 * unit, height: 8 * unit);
      line.color = d.label == 'good' ? Colors.greenAccent : Colors.redAccent;
      canvas.drawRect(rect, halo);
      canvas.drawRect(rect, line);
    }
  }

  @override
  bool shouldRepaint(covariant BoxesPainter oldDelegate) =>
      oldDelegate.detections != detections || oldDelegate.pending != pending ||
      oldDelegate.zoom != zoom;
}
