import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_service.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_confirmation_screen.dart';
import 'package:flutter_application_1/features/booking/razorpay_gateway.dart';
import 'package:flutter_application_1/widgets/scale_tap.dart';
import 'package:flutter_application_1/core/app_config.dart';

class BookingSummaryScreen extends StatefulWidget {
  final Map movie;
  final Theatre theatre;
  final ShowtimeSlot slot;
  final String date;
  final List<Seat> selectedSeats;
  final int totalAmount;
  final SeatMap seatMap;

  const BookingSummaryScreen({
    super.key,
    required this.movie,
    required this.theatre,
    required this.slot,
    required this.date,
    required this.selectedSeats,
    required this.totalAmount,
    required this.seatMap,
  });

  @override
  State<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends State<BookingSummaryScreen> {
  bool _isProcessing = false;

  static const _bg = Color(0xFF050510);
  static const _card = Color(0xFF0F0F22);
  static const _cyan = Color(0xFF00F0FF);
  static const _pink = Color(0xFFFF0055);
  static const _gold = Color(0xFFFFD700);
  static const _purple = Color(0xFF9D00FF);

  Color _typeColor(String type) {
    switch (type) {
      case 'premium':
        return _gold;
      case 'recliner':
        return _purple;
      default:
        return _cyan;
    }
  }

  // Group selected seats by type
  Map<String, List<Seat>> get _seatsByType {
    final map = <String, List<Seat>>{};
    for (final seat in widget.selectedSeats) {
      map.putIfAbsent(seat.type, () => []).add(seat);
    }
    return map;
  }

  int _convenienceFee() => (widget.totalAmount * 0.04).round().clamp(30, 200);
  int get _grandTotal => widget.totalAmount + _convenienceFee();

  Future<void> _onPay({bool testMode = false}) async {
    setState(() => _isProcessing = true);
    try {
      String paymentId = 'TEST_${DateTime.now().millisecondsSinceEpoch}';

      if (!testMode) {
        // Navigate to Razorpay
        final paid = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => _RazorpayWrapper(amount: _grandTotal),
          ),
        );
        if (paid != true) {
          if (mounted) setState(() => _isProcessing = false);
          return;
        }
        paymentId = 'RZP_${DateTime.now().millisecondsSinceEpoch}';
      }

      // Create booking
      final booking = await BookingService.createBooking(
        movieId: widget.movie['_id']?.toString() ?? 'movie_001',
        movieTitle: widget.movie['title'] ??
            widget.movie['movieTitle'] ??
            'Movie',
        moviePoster:
            widget.movie['posterUrl'] ?? widget.movie['image'] ?? '',
        showtimeId: widget.slot.id,
        theatreId: widget.theatre.id,
        theatreName: widget.theatre.name,
        date: widget.date,
        time: widget.slot.time,
        seats: widget.selectedSeats.map((s) => s.code).toList(),
        totalAmount: _grandTotal,
        paymentId: paymentId,
      );

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => BookingConfirmationScreen(booking: booking),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: GoogleFonts.outfit()),
            backgroundColor: _pink,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  /// Beta: Launches partner app (District), then asks the user if they
  /// completed the booking. If yes, creates a local record so the ticket
  /// appears in My Tickets.
  Future<void> _onBookExternal() async {
    // Build a movie-specific District search URL
    final movieTitle = Uri.encodeComponent(
      widget.movie['title'] ?? widget.movie['movieTitle'] ?? '',
    );
    final districtUrl = Uri.parse(
      'https://district.in/movies?search=$movieTitle',
    );

    // Try to open in the external browser / District app
    try {
      if (!await launchUrl(districtUrl, mode: LaunchMode.externalApplication)) {
        throw 'Launch failed';
      }
    } catch (_) {
      try {
        await launchUrl(
          Uri.parse('https://district.in'),
          mode: LaunchMode.externalApplication,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Could not open District. Please try again.',
                style: GoogleFonts.outfit(),
              ),
              backgroundColor: _pink,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
        return;
      }
    }

    // After returning, show a confirmation dialog
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Booking Completed?',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        content: Text(
          'Did you successfully complete your booking on the partner app?\n\n'
          'Tap \'Yes, Import Ticket\' to save it to your My Tickets.',
          style: GoogleFonts.outfit(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'No, Cancel',
              style: GoogleFonts.outfit(color: Colors.white38),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _cyan,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Yes, Import Ticket',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Save booking locally using test-mode (no real payment ID needed)
      await _onPay(testMode: true);
    }
  }

  Widget _buildSection(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.white38,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }

  Widget _buildMovieCard() {
    final poster =
        widget.movie['posterUrl'] ?? widget.movie['image'] ?? '';
    final title = widget.movie['title'] ??
        widget.movie['movieTitle'] ??
        'Movie';
    final genre = widget.movie['genre'] ?? '';

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          // Poster
          ClipRRect(
            borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(20)),
            child: poster.isNotEmpty
                ? Image.network(
                    poster,
                    width: 90,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, url, err) => Container(
                      width: 90,
                      height: 120,
                      color: Colors.white10,
                      child: const Icon(Icons.movie,
                          color: Colors.white24, size: 32),
                    ),
                  )
                : Container(
                    width: 90,
                    height: 120,
                    color: Colors.white10,
                    child: const Icon(Icons.movie,
                        color: Colors.white24, size: 32),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(genre,
                      style:
                          GoogleFonts.outfit(fontSize: 12, color: Colors.white38)),
                  const SizedBox(height: 12),
                  _infoRow(Icons.calendar_today_rounded, widget.date),
                  const SizedBox(height: 4),
                  _infoRow(Icons.access_time_rounded, widget.slot.time),
                  const SizedBox(height: 4),
                  _infoRow(
                    Icons.spatial_audio_off_rounded,
                    '${widget.slot.language}  •  ${widget.slot.format}',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 13, color: _cyan.withValues(alpha: 0.7)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style:
                  GoogleFonts.outfit(fontSize: 12, color: Colors.white54)),
        ),
      ],
    );
  }

  Widget _buildTheatreCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          const Icon(Icons.theater_comedy, color: _cyan, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.theatre.name,
                    style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                const SizedBox(height: 2),
                Text(widget.theatre.location,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: Colors.white38)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeatsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          // Seat codes
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.selectedSeats.map((s) {
              final color = _typeColor(s.type);
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(
                  s.code,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),
          const Divider(color: Colors.white10),
          const SizedBox(height: 12),

          // Price breakdown by type
          ..._seatsByType.entries.map((entry) {
            final type = entry.key;
            final seats = entry.value;
            final unitPrice = widget.slot.price[type] ?? 150;
            final subtotal = seats.length * unitPrice;
            final color = _typeColor(type);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${type[0].toUpperCase()}${type.substring(1)} × ${seats.length}',
                    style: GoogleFonts.outfit(
                        fontSize: 14, color: Colors.white70),
                  ),
                  const Spacer(),
                  Text(
                    '₹$subtotal',
                    style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.white,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPriceSummary() {
    final fee = _convenienceFee();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _cyan.withValues(alpha: 0.08),
            _purple.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cyan.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          _priceRow('Ticket Price', '₹${widget.totalAmount}',
              Colors.white70, Colors.white),
          const SizedBox(height: 8),
          _priceRow('Convenience Fee', '+₹$fee', Colors.white38,
              Colors.white54),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Colors.white12),
          ),
          _priceRow('Total Amount', '₹$_grandTotal', _cyan, _cyan,
              bold: true, large: true),
        ],
      ),
    );
  }

  Widget _priceRow(String label, String value, Color labelColor,
      Color valueColor,
      {bool bold = false, bool large = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: GoogleFonts.outfit(fontSize: 14, color: labelColor)),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: large ? 22 : 14,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'BOOKING SUMMARY',
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 1,
          ),
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
            children: [
              _buildSection('MOVIE', _buildMovieCard()),
              const SizedBox(height: 24),
              _buildSection('THEATRE', _buildTheatreCard()),
              const SizedBox(height: 24),
              _buildSection('YOUR SEATS', _buildSeatsCard()),
              const SizedBox(height: 24),
              _buildSection('PRICE BREAKDOWN', _buildPriceSummary()),
              const SizedBox(height: 32),

              // Cancellation note
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: Colors.white38),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cancellation allowed up to 2 hours before show time.',
                        style: GoogleFonts.outfit(
                            fontSize: 11, color: Colors.white38),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Bottom payment buttons
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, MediaQuery.of(context).padding.bottom + 16),
              decoration: BoxDecoration(
                color: _card,
                border: const Border(
                    top: BorderSide(color: Colors.white10)),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: _isProcessing
                  ? const Center(
                      child: CircularProgressIndicator(color: _cyan))
                  : AppConfig.isBeta
                   // ── BETA: redirect to partner app ──────────────────
                       ? Column(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             // Partner booking CTA
                             ScaleTap(
                               onTap: _onBookExternal,
                               child: ElevatedButton(
                                 onPressed: () {},
                                 style: ElevatedButton.styleFrom(
                                   backgroundColor: _cyan,
                                   foregroundColor: Colors.black,
                                   minimumSize:
                                       const Size(double.infinity, 50),
                                   shape: RoundedRectangleBorder(
                                     borderRadius: BorderRadius.circular(14),
                                   ),
                                 ),
                                 child: Row(
                                   mainAxisAlignment: MainAxisAlignment.center,
                                   children: [
                                     const Icon(
                                         Icons.open_in_new_rounded, size: 20),
                                     const SizedBox(width: 8),
                                     Text(
                                       'BOOK VIA DISTRICT',
                                       style: GoogleFonts.outfit(
                                         fontSize: 16,
                                         fontWeight: FontWeight.w900,
                                         letterSpacing: 0.5,
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                             ),
                             const SizedBox(height: 8),
                             Text(
                               'Opens District • Your ticket will be saved here',
                               textAlign: TextAlign.center,
                               style: GoogleFonts.outfit(
                                 fontSize: 12,
                                 color: Colors.white38,
                               ),
                             ),
                           ],
                         )
                       // ── PRODUCTION: direct Razorpay payment ────────────
                       : Column(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             // Pay with Razorpay
                             ScaleTap(
                               onTap: () => _onPay(testMode: false),
                               child: ElevatedButton(
                                 onPressed: () {},
                                 style: ElevatedButton.styleFrom(
                                   backgroundColor: _cyan,
                                   foregroundColor: Colors.black,
                                   shape: RoundedRectangleBorder(
                                     borderRadius: BorderRadius.circular(14),
                                   ),
                                 ),
                                 child: Row(
                                   mainAxisAlignment: MainAxisAlignment.center,
                                   children: [
                                     const Icon(Icons.payment_rounded, size: 20),
                                     const SizedBox(width: 8),
                                     Text(
                                       'PAY ₹$_grandTotal',
                                       style: GoogleFonts.outfit(
                                         fontSize: 16,
                                         fontWeight: FontWeight.w900,
                                         letterSpacing: 0.5,
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                             ),
                             const SizedBox(height: 10),
                             // Test mode skip
                             ScaleTap(
                               onTap: () => _onPay(testMode: true),
                               child: OutlinedButton(
                                 onPressed: () {},
                                 style: OutlinedButton.styleFrom(
                                   foregroundColor: Colors.white38,
                                   side: const BorderSide(
                                       color: Colors.white12),
                                   shape: RoundedRectangleBorder(
                                     borderRadius: BorderRadius.circular(14),
                                   ),
                                 ),
                                 child: Text(
                                   'Skip Payment (Test Mode)',
                                   style: GoogleFonts.outfit(
                                     fontSize: 13,
                                     color: Colors.white38,
                                   ),
                                 ),
                               ),
                             ),
                           ],
                         ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin wrapper to import RazorpayPaymentScreen without circular deps
class _RazorpayWrapper extends StatelessWidget {
  final int amount;
  const _RazorpayWrapper({required this.amount});

  @override
  Widget build(BuildContext context) {
    // We import dynamically via Navigator to avoid circular imports
    // The result (true/false) is passed back
    return _RazorpayScreen(amount: amount);
  }
}

// Inline lightweight Razorpay screen caller
class _RazorpayScreen extends StatelessWidget {
  final int amount;
  const _RazorpayScreen({required this.amount});

  @override
  Widget build(BuildContext context) {
    // Defer navigation to post-frame to avoid builder issues
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RazorpayPaymentScreen(amount: amount.toString()),
        ),
      );
      if (context.mounted) {
        Navigator.pop(context, result == true);
      }
    });
    return const Scaffold(
      backgroundColor: Color(0xFF050510),
      body: Center(
        child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
      ),
    );
  }
}
