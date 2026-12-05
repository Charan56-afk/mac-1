import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';

/// Shared helper to identify sweet-spot "Best Seats" (center rows & center columns)
/// for optimal acoustics and viewing angle.
bool isBestSeat(Seat seat, SeatMap map) {
  if (seat.isBooked || map.layout.isEmpty) return false;
  final rowIdx = map.layout.indexWhere((r) => r.row == seat.row);
  if (rowIdx < 0) return false;

  final totalRows = map.layout.length;
  final minRow = (totalRows * 0.35).floor();
  final maxRow = (totalRows * 0.78).floor();
  if (rowIdx < minRow || rowIdx > maxRow) return false;

  final cols = map.layout[rowIdx].seats.length;
  final minCol = (cols * 0.30).ceil();
  final maxCol = (cols * 0.72).floor();
  return seat.col >= minCol && seat.col <= maxCol;
}

/// Animated "INTRODUCING BEST SEATS" showcase overlay matching the 4-stage
/// electric-blue reveal: Best Seats -> Best Sound -> Best Visuals -> Combined.
class BestSeatsIntroOverlay extends StatefulWidget {
  final VoidCallback onDismiss;
  const BestSeatsIntroOverlay({super.key, required this.onDismiss});

  @override
  State<BestSeatsIntroOverlay> createState() => _BestSeatsIntroOverlayState();
}

class _BestSeatsIntroOverlayState extends State<BestSeatsIntroOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  static const _blue = Color(0xFF3B82F6);
  static const _deepBlue = Color(0xFF0A162E);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          widget.onDismiss();
        }
      });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onDismiss,
      child: Container(
        color: Colors.black.withValues(alpha: 0.62),
        alignment: Alignment.bottomCenter,
        padding: const EdgeInsets.only(bottom: 76),
        child: GestureDetector(
          onTap: () {}, // keep card interactive without accidental miss
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final t = _ctrl.value;
              final int stage = t < 0.25
                  ? 0
                  : (t < 0.50 ? 1 : (t < 0.75 ? 2 : 3));

              final titles = [
                'BEST SEATS',
                'BEST SOUND',
                'BEST VISUALS',
                'BEST SEATS',
              ];
              final subtitles = [
                'INTRODUCING',
                'DOLBY ATMOS SWEET SPOT',
                'OPTIMAL VIEWING ANGLE',
                'FOR BEST CINEMATIC EXPERIENCES',
              ];

              return Container(
                width: 245,
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0D1D3B), _deepBlue],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _blue.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _blue.withValues(alpha: 0.45),
                      blurRadius: 30,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 118,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _BestSeatsStagePainter(
                          stage: stage,
                          progress: (t * 4) % 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (stage == 0)
                      Text(
                        subtitles[0],
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.2,
                          color: Colors.white70,
                        ),
                      ),
                    Text(
                      titles[stage],
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: Colors.white,
                      ),
                    ),
                    if (stage != 0) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitles[stage],
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: const Color(0xFF93C5FD),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: widget.onDismiss,
                      child: Text(
                        'Tap anywhere to continue',
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BestSeatsStagePainter extends CustomPainter {
  final int stage;
  final double progress;

  _BestSeatsStagePainter({required this.stage, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    if (stage == 0) {
      // Stage 0: Row of 6 cinema seats with middle 4 glowing electric blue
      const count = 6;
      const seatW = 22.0;
      const gap = 4.0;
      final startX = cx - ((count * seatW + (count - 1) * gap) / 2);
      for (int i = 0; i < count; i++) {
        final isBlue = i >= 1 && i <= 4;
        final x = startX + i * (seatW + gap);
        final y = size.height * 0.42;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, seatW, 28),
          const Radius.circular(5),
        );
        if (isBlue) {
          canvas.drawRRect(
            rect,
            Paint()
              ..color = const Color(0xFF3B82F6).withValues(alpha: 0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
        }
        canvas.drawRRect(
          rect,
          Paint()
            ..color =
                isBlue ? const Color(0xFF3B82F6) : Colors.white.withValues(alpha: 0.22),
        );
      }
      return;
    }

    // Mini grid of seats for stages 1, 2, 3
    const rows = 4;
    const cols = 7;
    const cell = 11.0;
    const cellGap = 3.5;
    final gridW = cols * cell + (cols - 1) * cellGap;
    final gx0 = cx - gridW / 2;
    final gy0 = 16.0;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final isBest = (r == 1 || r == 2) && (c >= 2 && c <= 4);
        final rx = gx0 + c * (cell + cellGap);
        final ry = gy0 + r * (cell + cellGap);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(rx, ry, cell, cell),
            const Radius.circular(2.5),
          ),
          Paint()
            ..color = isBest
                ? const Color(0xFF3B82F6)
                : Colors.white.withValues(alpha: 0.14),
        );
      }
    }

    // Glowing screen bar at bottom of mini theatre
    final screenRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 56, size.height - 14, 112, 6),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      screenRect,
      Paint()
        ..color = const Color(0xFF60A5FA)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(screenRect, Paint()..color = const Color(0xFF93C5FD));

    // Stage 1 & 3: Sound wave arcs
    if (stage == 1 || stage == 3) {
      final wavePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.55);
      for (int w = 0; w < 3; w++) {
        final r = 34.0 + w * 18.0 + (progress * 10.0);
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, size.height - 10), radius: r),
          -math.pi * 0.78,
          math.pi * 0.56,
          false,
          wavePaint,
        );
      }
    }

    // Stage 2 & 3: Visual light cone
    if (stage == 2 || stage == 3) {
      final cone = Path()
        ..moveTo(cx - 50, size.height - 14)
        ..lineTo(cx + 50, size.height - 14)
        ..lineTo(cx + 22, gy0 + 4)
        ..lineTo(cx - 22, gy0 + 4)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              const Color(0xFF3B82F6).withValues(alpha: 0.42),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BestSeatsStagePainter old) =>
      old.stage != stage || old.progress != progress;
}
