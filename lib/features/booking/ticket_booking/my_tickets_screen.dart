import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_service.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_confirmation_screen.dart';

class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen>
    with SingleTickerProviderStateMixin {
  List<Booking> _bookings = [];
  bool _isLoading = true;
  String? _error;
  late TabController _tabController;

  static const _bg = Color(0xFF050510);
  static const _card = Color(0xFF0F0F22);
  static const _cyan = Color(0xFF00F0FF);
  static const _pink = Color(0xFFFF0055);
  static const _gold = Color(0xFFFFD700);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchBookings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await BookingService.getMyBookings();
      if (mounted) setState(() => _bookings = data);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Booking> get _upcoming =>
      _bookings.where((b) => b.isUpcoming && b.status == 'confirmed').toList();
  List<Booking> get _past =>
      _bookings.where((b) => !b.isUpcoming || b.status == 'cancelled').toList();

  Future<void> _cancelBooking(Booking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _card,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Cancel Booking?',
            style:
                GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          'This will cancel your booking for ${booking.movieTitle}.\nSeats will be released.',
          style: GoogleFonts.outfit(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Keep It',
                style: GoogleFonts.outfit(color: Colors.white38)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Cancel Booking',
                style: GoogleFonts.outfit(
                    color: _pink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await BookingService.cancelBooking(booking.id);
      await _fetchBookings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Booking cancelled', style: GoogleFonts.outfit()),
            backgroundColor: Colors.green[700],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: GoogleFonts.outfit()),
            backgroundColor: _pink,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Widget _buildBookingCard(Booking booking) {
    final isUpcoming = booking.isUpcoming && booking.status == 'confirmed';
    final isCancelled = booking.status == 'cancelled';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BookingConfirmationScreen(booking: booking),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isCancelled
                ? Colors.white10
                : isUpcoming
                    ? _cyan.withValues(alpha: 0.3)
                    : Colors.white10,
            width: isUpcoming ? 1.5 : 1,
          ),
          boxShadow: isUpcoming
              ? [
                  BoxShadow(
                    color: _cyan.withValues(alpha: 0.08),
                    blurRadius: 20,
                    spreadRadius: 2,
                  )
                ]
              : null,
        ),
        child: Stack(
          children: [
            Row(
              children: [
                // Poster
                ClipRRect(
                  borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20)),
                  child: booking.moviePoster.isNotEmpty
                      ? Image.network(
                          booking.moviePoster,
                          width: 90,
                          height: 130,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, url, err) =>
                              _posterFallback(),
                        )
                      : _posterFallback(),
                ),

                // Info
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.movieTitle,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isCancelled
                                ? Colors.white38
                                : Colors.white,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          booking.theatreName,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white38,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        _tagRow(
                            Icons.calendar_today_rounded, booking.date),
                        const SizedBox(height: 4),
                        _tagRow(Icons.access_time_rounded, booking.time),
                        const SizedBox(height: 4),
                        _tagRow(
                          Icons.event_seat_rounded,
                          booking.seats.join(', '),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isCancelled
                                    ? Colors.red.withValues(alpha: 0.1)
                                    : isUpcoming
                                        ? Colors.green
                                            .withValues(alpha: 0.15)
                                        : Colors.white.withValues(
                                            alpha: 0.05),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isCancelled
                                      ? Colors.red.withValues(alpha: 0.3)
                                      : isUpcoming
                                          ? Colors.green
                                              .withValues(alpha: 0.5)
                                          : Colors.white12,
                                ),
                              ),
                              child: Text(
                                isCancelled
                                    ? '\u2717 Cancelled'
                                    : isUpcoming
                                        ? '\u2713 Confirmed'
                                        : '\u2713 Attended',
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isCancelled
                                      ? Colors.red[300]
                                      : isUpcoming
                                          ? Colors.green[300]
                                          : Colors.white38,
                                ),
                              ),
                            ),
                            // ── DISTRICT badge ───────────────────────────
                            if (booking.paymentId == 'DISTRICT_BOOKING') ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF6C00FF),
                                      Color(0xFF00C6FF),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'DISTRICT',
                                  style: GoogleFonts.outfit(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              '\u20b9${booking.totalAmount}',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: isUpcoming ? _gold : Colors.white38,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Cancel button for upcoming
            if (isUpcoming)
              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: () => _cancelBooking(booking),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _pink.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: _pink.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.close,
                        size: 14, color: _pink),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _posterFallback() => Container(
        width: 90,
        height: 130,
        color: Colors.white10,
        child: const Icon(Icons.movie, color: Colors.white24, size: 32),
      );

  Widget _tagRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 12, color: _cyan.withValues(alpha: 0.6)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.outfit(fontSize: 11, color: Colors.white38),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.confirmation_number_outlined,
              size: 64,
              color: Colors.white.withValues(alpha: 0.1),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 18,
                color: Colors.white30,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTab(List<Booking> items, String emptyMsg) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: _cyan));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: _pink, size: 48),
            const SizedBox(height: 12),
            Text('Failed to load tickets',
                style:
                    GoogleFonts.outfit(color: Colors.white54, fontSize: 16)),
            TextButton(
              onPressed: _fetchBookings,
              child: Text('Retry',
                  style: GoogleFonts.outfit(color: _cyan)),
            ),
          ],
        ),
      );
    }
    if (items.isEmpty) return _buildEmptyState(emptyMsg);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (_, i) => _buildBookingCard(items[i]),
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
        title: ShaderMask(
          shaderCallback: (b) => const LinearGradient(
            colors: [_cyan, _pink],
          ).createShader(b),
          child: Text(
            'MY TICKETS',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 1.5,
            ),
          ),
        ),
        actions: [
          IconButton(
            onPressed: _fetchBookings,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white38),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: _cyan,
          indicatorWeight: 2,
          labelColor: _cyan,
          unselectedLabelColor: Colors.white38,
          labelStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
          unselectedLabelStyle: GoogleFonts.outfit(fontSize: 14),
          dividerColor: Colors.transparent,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.upcoming_rounded, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'UPCOMING',
                    style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (!_isLoading && _upcoming.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: _cyan.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_upcoming.length}',
                        style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: _cyan,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.history_rounded, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'HISTORY',
                    style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTab(_upcoming, 'No upcoming tickets\nBook a movie now!'),
          _buildTab(_past, 'No ticket history yet'),
        ],
      ),
    );
  }
}
