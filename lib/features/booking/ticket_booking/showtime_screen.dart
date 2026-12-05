import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/my_tickets_screen.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/seat_selection_screen.dart';
import 'package:flutter_application_1/widgets/feed_video_player.dart';

class ShowtimeScreen extends StatefulWidget {
  final Map movie;

  const ShowtimeScreen({super.key, required this.movie});

  @override
  State<ShowtimeScreen> createState() => _ShowtimeScreenState();
}

class _ShowtimeScreenState extends State<ShowtimeScreen> {
  // ── Theme ──────────────────────────────────────────────────────────────────
  static const _bg = Color(0xFF050510);
  static const _card = Color(0xFF0F0F22);
  static const _cyan = Color(0xFF00F0FF);
  static const _pink = Color(0xFFFF0055);

  String get _movieId {
    final title = _movieTitle.toLowerCase();
    if (title.contains('pushpa')) return 'movie_002';
    if (title.contains('devara')) return 'movie_003';
    if (title.contains('dhurandhar') || title.contains('kalki')) return 'movie_001';

    final rawId = widget.movie['_id'] ?? widget.movie['id'];
    if (rawId != null) return rawId.toString();

    return 'movie_001';
  }

  String get _movieTitle =>
      widget.movie['title'] ??
      widget.movie['movieTitle'] ??
      widget.movie['name'] ??
      'Movie';

  String get _moviePoster =>
      widget.movie['posterUrl'] ?? widget.movie['image'] ?? '';

  String get _movieVideoUrl =>
      widget.movie['videoUrl'] ?? widget.movie['trailerUrl'] ?? '';

  String _selectedTime = '07:30 PM';
  static const _showtimes = ['10:30 AM', '02:15 PM', '07:30 PM', '10:45 PM'];

  void _open3DTheatre() {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final theatre = Theatre(
      id: 'theatre_imax_1',
      name: 'Prasads IMAX · 70MM',
      location: 'Necklace Road',
      city: 'Hyderabad',
      area: 'Khairatabad',
      screens: const ['IMAX 70MM'],
      facilities: const ['Dolby Atmos', 'Laser 4K'],
      rating: 4.8,
    );
    final slot = ShowtimeSlot(
      id: 'demo_3d_${_movieId.isNotEmpty ? _movieId : "show"}',
      time: _selectedTime,
      price: const {'standard': 180, 'premium': 280, 'recliner': 450},
      availableSeats: 91,
      totalSeats: 96,
      language: 'Telugu',
      format: '70MM 3D',
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SeatSelectionScreen(
          movie: widget.movie,
          theatre: theatre,
          slot: slot,
          date: dateStr,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: CustomScrollView(
        slivers: [
          // ── App Bar ──────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 480,
            pinned: true,
            backgroundColor: _bg,
            leading: Container(
              margin: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.black45,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
                decoration: const BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.confirmation_number_outlined,
                      color: _cyan),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyTicketsScreen(),
                      ),
                    );
                  },
                  tooltip: 'My Tickets',
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Blurred poster bg
                  if (_movieVideoUrl.isNotEmpty)
                    FeedVideoPlayer(
                      videoUrl: _movieVideoUrl,
                      thumbnailUrl: _moviePoster,
                      autoPlay: true,
                      fit: BoxFit.cover,
                    )
                  else if (_moviePoster.isNotEmpty)
                    Image.network(
                      _moviePoster,
                      fit: BoxFit.cover,
                      errorBuilder: (ctx, url, err) => Container(color: _card),
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, _bg],
                        stops: [0.3, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _movieTitle.toUpperCase(),
                          style: GoogleFonts.outfit(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1,
                            shadows: [
                              const Shadow(
                                color: Colors.black54,
                                blurRadius: 10,
                              )
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _cyan.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: _cyan.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                'BOOK TICKETS',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _cyan,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.movie['genre'] ?? '',
                              style: GoogleFonts.outfit(
                                  fontSize: 12, color: Colors.white54),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── District Booking CTA ─────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _cyan.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _cyan.withValues(alpha: 0.05),
                      blurRadius: 30,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF0055), Color(0xFFFF5722)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '70MM 3D EXPERIENCE',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Prasads IMAX · Hyderabad',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a showtime, explore the 3D hall, sit in any seat to check the screen angle & watch the trailer.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: Colors.white54,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: _showtimes.map((t) {
                        final selected = t == _selectedTime;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedTime = t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected
                                  ? _cyan.withValues(alpha: 0.18)
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? _cyan : Colors.white24,
                              ),
                            ),
                            child: Text(
                              t,
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: selected ? _cyan : Colors.white70,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _open3DTheatre,
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                        ),
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF0055), Color(0xFFFF5722)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: _pink.withValues(alpha: 0.35),
                                blurRadius: 16,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.view_in_ar_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'ENTER 3D THEATRE & SEATS',
                                  style: GoogleFonts.outfit(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}
