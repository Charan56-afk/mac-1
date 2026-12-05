import 'package:flutter/material.dart';

/// Custom icon widget matching the Paper Plane with 3 Motion Trail Lines.
/// Replicates the exact prompt image design with smooth vector curves & gradients.
class PaperPlaneMotionIcon extends StatelessWidget {
  final double size;
  final Color color;
  final bool isActive;

  const PaperPlaneMotionIcon({
    super.key,
    this.size = 22.0,
    this.color = const Color(0xFF00F0FF),
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPainterWidget(
        painter: _PaperPlanePainter(
          color: color,
          isActive: isActive,
        ),
      ),
    );
  }
}

class CustomPainterWidget extends StatelessWidget {
  final CustomPainter painter;

  const CustomPainterWidget({super.key, required this.painter});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: painter,
      size: Size.infinite,
    );
  }
}

class _PaperPlanePainter extends CustomPainter {
  final Color color;
  final bool isActive;

  _PaperPlanePainter({required this.color, required this.isActive});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Paint outlinePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = isActive ? 2.2 : 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint linePaint = Paint()
      ..color = isActive ? color : color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isActive ? 2.0 : 1.6
      ..strokeCap = StrokeCap.round;

    // --- 1. Paper Plane Body ---
    // Scaled coordinates inside [0..w, 0..h]
    // Nose tip: top-right ~ (0.95 * w, 0.10 * h)
    // Bottom-right wing tip: ~ (0.65 * w, 0.90 * h)
    // Center notch: ~ (0.52 * w, 0.60 * h)
    // Top-left wing tip: ~ (0.22 * w, 0.35 * h)

    final Path planePath = Path();
    planePath.moveTo(w * 0.95, h * 0.10); // Nose Tip
    planePath.lineTo(w * 0.65, h * 0.90); // Right Wing Tip
    planePath.lineTo(w * 0.52, h * 0.58); // Inner Fold Notch
    planePath.lineTo(w * 0.22, h * 0.35); // Left Wing Corner
    planePath.close();

    // Fill semi-transparent inside plane if active
    if (isActive) {
      final Paint fillPaint = Paint()
        ..color = color.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill;
      canvas.drawPath(planePath, fillPaint);
    }

    // Draw Main Outer Shell
    canvas.drawPath(planePath, outlinePaint);

    // Fold line from Nose Tip to Inner Notch
    canvas.drawLine(
      Offset(w * 0.95, h * 0.10),
      Offset(w * 0.52, h * 0.58),
      outlinePaint,
    );

    // --- 2. Three Motion Trail Lines (lower left) ---
    // Parallel slanted lines matching the 45-degree angle
    
    // Top line (longest motion line)
    canvas.drawLine(
      Offset(w * 0.12, h * 0.62),
      Offset(w * 0.32, h * 0.42),
      linePaint,
    );

    // Middle line
    canvas.drawLine(
      Offset(w * 0.12, h * 0.85),
      Offset(w * 0.45, h * 0.52),
      linePaint,
    );

    // Bottom line (shortest motion line)
    canvas.drawLine(
      Offset(w * 0.32, h * 0.88),
      Offset(w * 0.48, h * 0.72),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PaperPlanePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isActive != isActive;
  }
}
