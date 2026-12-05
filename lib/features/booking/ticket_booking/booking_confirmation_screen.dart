import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math' as math;
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/my_tickets_screen.dart';
import 'package:flutter_application_1/widgets/scale_tap.dart';

class BookingConfirmationScreen extends StatefulWidget {
  final Booking booking;

  const BookingConfirmationScreen({super.key, required this.booking});

  @override
  State<BookingConfirmationScreen> createState() =>
      _BookingConfirmationScreenState();
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen>
    with TickerProviderStateMixin {
  late AnimationController _checkController;
  late AnimationController _ticketController;
  late AnimationController _pulseController;

  late Animation<double> _checkScale;
  late Animation<double> _checkOpacity;
  late Animation<double> _ticketSlide;
  late Animation<double> _ticketOpacity;

  static const _bg = Color(0xFF050510);
  static const _card = Color(0xFF0F0F22);
  static const _cyan = Color(0xFF00F0FF);
  static const _gold = Color(0xFFFFD700);
  static const _purple = Color(0xFF9D00FF);

  @override
  void initState() {
    super.initState();

    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _ticketController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _checkScale = CurvedAnimation(
      parent: _checkController,
      curve: Curves.elasticOut,
    );
    _checkOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _checkController, curve: Curves.easeIn),
    );
    _ticketSlide = Tween<double>(begin: 60, end: 0).animate(
      CurvedAnimation(parent: _ticketController, curve: Curves.easeOutCubic),
    );
    _ticketOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ticketController, curve: Curves.easeIn),
    );

    // Chain animations
    _checkController.forward().then((_) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) _ticketController.forward();
      });
    });
  }

  @override
  void dispose() {
    _checkController.dispose();
    _ticketController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // Simple QR visual from booking ID
  Widget _buildQrCode() {
    final id = widget.booking.id;
    final seed = id.hashCode.abs();
    final random = math.Random(seed);

    return Container(
      width: 160,
      height: 160,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _cyan.withValues(alpha: 0.3),
            blurRadius: 20,
            spreadRadius: 2,
          )
        ],
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 10,
          crossAxisSpacing: 1.5,
          mainAxisSpacing: 1.5,
        ),
        itemCount: 100,
        itemBuilder: (_, i) {
          // Fixed corners for QR-like appearance
          final isCorner = (i < 30 && i % 10 < 3) ||
              (i < 30 && i % 10 > 6) ||
              (i > 69 && i % 10 < 3);
          final filled = isCorner || random.nextBool();
          return Container(
            decoration: BoxDecoration(
              color: filled ? const Color(0xFF050510) : Colors.transparent,
              borderRadius: BorderRadius.circular(1),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTicketCard() {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cyan.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _cyan.withValues(alpha: 0.1),
            blurRadius: 30,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          // Top: Movie info
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  widget.booking.movieTitle,
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.booking.theatreName,
                  style: GoogleFonts.outfit(fontSize: 14, color: _cyan),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ticketInfoBox('DATE', widget.booking.date, _gold),
                    _ticketInfoBox('TIME', widget.booking.time, _cyan),
                    _ticketInfoBox(
                        'SEATS',
                        widget.booking.seats.length.toString(),
                        _purple),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: widget.booking.seats
                      .map((s) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: _cyan.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: _cyan.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              s,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _cyan,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),

          // Dashed divider (ticket perforation style)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _semiCircle(left: true),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final dashWidth = 8.0;
                      final dashSpace = 6.0;
                      final count = (constraints.maxWidth /
                              (dashWidth + dashSpace))
                          .floor();
                      return Row(
                        children: List.generate(
                          count,
                          (_) => Padding(
                            padding:
                                EdgeInsets.only(right: dashSpace),
                            child: Container(
                              width: dashWidth,
                              height: 1.5,
                              color: Colors.white12,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                _semiCircle(left: false),
              ],
            ),
          ),

          // Bottom: QR code
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _buildQrCode(),
                const SizedBox(height: 12),
                Text(
                  'Booking ID: ${widget.booking.id}',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    color: Colors.white24,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.green.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '✓  CONFIRMED  •  ₹${widget.booking.totalAmount}',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.green[300],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketInfoBox(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10,
            color: Colors.white38,
            letterSpacing: 1,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _semiCircle({required bool left}) {
    return Container(
      width: 14,
      height: 28,
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.only(
          topRight: left ? const Radius.circular(50) : Radius.zero,
          bottomRight: left ? const Radius.circular(50) : Radius.zero,
          topLeft: left ? Radius.zero : const Radius.circular(50),
          bottomLeft: left ? Radius.zero : const Radius.circular(50),
        ),
        border: Border(
          top: const BorderSide(color: Colors.white10),
          bottom: const BorderSide(color: Colors.white10),
          right: left
              ? const BorderSide(color: Colors.white10)
              : BorderSide.none,
          left: left
              ? BorderSide.none
              : const BorderSide(color: Colors.white10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 20),

              // ── Animated check icon ──────────────────────────────────────
              ScaleTransition(
                scale: _checkScale,
                child: FadeTransition(
                  opacity: _checkOpacity,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, child) {
                      return Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF00C853),
                              Color(0xFF00E676),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00E676).withValues(
                                  alpha: 0.3 + 0.2 * _pulseController.value),
                              blurRadius:
                                  20 + 10 * _pulseController.value,
                              spreadRadius: 3,
                            )
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 52,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ── Title ────────────────────────────────────────────────────
              FadeTransition(
                opacity: _checkOpacity,
                child: Column(
                  children: [
                    Text(
                      'BOOKING CONFIRMED!',
                      style: GoogleFonts.outfit(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your tickets are ready 🎉',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // ── Ticket card ──────────────────────────────────────────────
              AnimatedBuilder(
                animation: _ticketController,
                builder: (_, child) => Transform.translate(
                  offset: Offset(0, _ticketSlide.value),
                  child: Opacity(
                    opacity: _ticketOpacity.value,
                    child: child,
                  ),
                ),
                child: _buildTicketCard(),
              ),

              const SizedBox(height: 28),

              // ── Action buttons ───────────────────────────────────────────
              FadeTransition(
                opacity: _ticketOpacity,
                child: Column(
                  children: [
                    ScaleTap(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyTicketsScreen(),
                          ),
                        );
                      },
                      child: ElevatedButton.icon(
                        onPressed: () {},
                        icon: const Icon(
                            Icons.confirmation_number_rounded,
                            size: 20),
                        label: Text(
                          'MY TICKETS',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _cyan,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ScaleTap(
                      onTap: () {
                        // Pop back to main screen
                        Navigator.popUntil(
                            context, (route) => route.isFirst);
                      },
                      child: OutlinedButton(
                        onPressed: () {},
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white54,
                          side: const BorderSide(color: Colors.white12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Back to Home',
                          style: GoogleFonts.outfit(
                              fontSize: 14, color: Colors.white38),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
