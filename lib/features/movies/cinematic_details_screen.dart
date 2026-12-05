import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_application_1/features/booking/ticket_booking/showtime_screen.dart';
import 'package:flutter_application_1/widgets/scale_tap.dart';
import 'package:flutter_application_1/widgets/feed_video_player.dart';

// =========================================================
// --- THE CINEMATIC DETAILS SCREEN (Vertical Background Trailer + Left-Bottom Transition) ---
// =========================================================
class CinematicDetailsScreen extends StatefulWidget {
  final Map movie;
  final String heroTag;

  const CinematicDetailsScreen({
    super.key,
    required this.movie,
    required this.heroTag,
  });

  @override
  State<CinematicDetailsScreen> createState() => _CinematicDetailsScreenState();
}

class _CinematicDetailsScreenState extends State<CinematicDetailsScreen> {
  // Theme Colors
  final Color kBgColor = const Color(0xFF0A0A0A);
  final Color kCardColor = const Color(0xFF1E1E1E);
  final Color kAccent = const Color(0xFFFF3366);

  bool _isCardMinimized = false;
  Timer? _transitionTimer;
  final ValueNotifier<bool> _isMuted = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    // After 1.3 seconds (giving user time to see the poster hero and as trailer initializes),
    // trigger the smooth transition of the card to bottom-left so the vertical video is revealed!
    _transitionTimer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) {
        setState(() => _isCardMinimized = true);
      }
    });
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    _isMuted.dispose();
    super.dispose();
  }

  void _toggleCardPosition() {
    setState(() => _isCardMinimized = !_isCardMinimized);
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.movie['movieTitle'] ?? "Untitled";
    final String poster = widget.movie['posterUrl'] ?? "";
    final String synopsis = widget.movie['synopsis'] ?? "No synopsis available.";
    final String rating = "${widget.movie['rating'] ?? 0}";
    final List cast = widget.movie['cast'] ?? [];
    final String runtime = widget.movie['runtime'] ?? "2h 30m";
    final bool hasVideo = widget.movie['videoUrl'] != null &&
        widget.movie['videoUrl'].toString().trim().isNotEmpty;

    final double screenWidth = MediaQuery.of(context).size.width;
    const double heroHeight = 560.0;

    // Centered card dimensions
    const double centerCardW = 220.0;
    const double centerCardH = 320.0;
    final double centerCardLeft = (screenWidth - centerCardW) / 2;
    const double centerCardTop = 95.0;

    // Minimized card dimensions (bottom-left)
    const double miniCardW = 100.0;
    const double miniCardH = 145.0;
    const double miniCardLeft = 20.0;
    const double miniCardTop = heroHeight - miniCardH - 24.0;

    return Scaffold(
      backgroundColor: kBgColor,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── HERO SECTION (Backside Vertical Video + Transitioning Card) ──
            SizedBox(
              height: heroHeight,
              child: Stack(
                children: [
                  // 1. VERTICAL VIDEO PLAYING IN THE BACKSIDE OF THE CARD
                  Positioned.fill(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Static poster fallback behind video
                        if (poster.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: poster,
                            fit: BoxFit.cover,
                            errorWidget: (c, u, e) => Container(color: kCardColor),
                          )
                        else
                          Container(color: kCardColor),

                        // Vertical video player covering full hero height
                        if (hasVideo)
                          FeedVideoPlayer(
                            videoUrl: widget.movie['videoUrl'].toString(),
                            thumbnailUrl: poster,
                            autoPlay: true,
                            fit: BoxFit.cover,
                            startMuted: false,
                            muteNotifier: _isMuted,
                          ),

                        // Cinematic dark gradient scrim
                        IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.60),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.35),
                                  kBgColor.withValues(alpha: 0.85),
                                  kBgColor,
                                ],
                                stops: const [0.0, 0.22, 0.55, 0.88, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. TOP ACTIONS (Back Button, Mute / Unmute & View Mode Toggle)
                  Positioned(
                    top: 50,
                    left: 20,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.white,
                          size: 18,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ),

                  // MUTE / UNMUTE BUTTON
                  if (hasVideo)
                    Positioned(
                      top: 50,
                      right: 74,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _isMuted,
                        builder: (context, muted, child) {
                          return CircleAvatar(
                            backgroundColor: muted ? Colors.black54 : kAccent.withValues(alpha: 0.85),
                            child: IconButton(
                              icon: Icon(
                                muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              tooltip: muted ? 'Unmute Trailer' : 'Mute Trailer',
                              onPressed: () => _isMuted.value = !muted,
                            ),
                          );
                        },
                      ),
                    ),

                  Positioned(
                    top: 50,
                    right: 20,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: Icon(
                          _isCardMinimized
                              ? Icons.fullscreen_rounded
                              : Icons.fullscreen_exit_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        tooltip: _isCardMinimized ? 'Center Poster' : 'Show Full Video',
                        onPressed: _toggleCardPosition,
                      ),
                    ),
                  ),

                  // 3. DETAILS AT BOTTOM-LEFT (Smoothly glides into place next to minimized card)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    left: _isCardMinimized ? (miniCardLeft + miniCardW + 14.0) : 20.0,
                    bottom: _isCardMinimized ? 24.0 : -120.0,
                    right: 20.0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 550),
                      curve: Curves.easeInOut,
                      opacity: _isCardMinimized ? 1.0 : 0.0,
                      child: IgnorePointer(
                        ignoring: !_isCardMinimized,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Title
                            Text(
                              title.toUpperCase(),
                              style: GoogleFonts.antonio(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1.2,
                                height: 1.1,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            // Info Pills
                            Row(
                              children: [
                                _buildInfoPill("IMDb $rating", Icons.star, Colors.amber, isCompact: true),
                                const SizedBox(width: 8),
                                _buildInfoPill(runtime, Icons.access_time, Colors.white70, isCompact: true),
                                const SizedBox(width: 8),
                                _buildInfoPill("4K", Icons.hd, kAccent, isCompact: true),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // "TRAILER PLAYING / AUDIO TOGGLE" interactive badge
                            if (hasVideo)
                              GestureDetector(
                                onTap: () => _isMuted.value = !_isMuted.value,
                                child: ValueListenableBuilder<bool>(
                                  valueListenable: _isMuted,
                                  builder: (context, muted, child) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: muted ? Colors.white30 : const Color(0xFF00FF88),
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: muted ? Colors.white54 : const Color(0xFF00FF88),
                                              boxShadow: muted
                                                  ? null
                                                  : const [
                                                      BoxShadow(
                                                        color: Color(0xFF00FF88),
                                                        blurRadius: 6,
                                                        spreadRadius: 1,
                                                      ),
                                                    ],
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            muted ? "MUTED (TAP FOR SOUND)" : "TRAILER AUDIO ON",
                                            style: GoogleFonts.outfit(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: muted ? Colors.white70 : const Color(0xFF00FF88),
                                              letterSpacing: 1.1,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Icon(
                                            muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                                            size: 13,
                                            color: muted ? Colors.white70 : const Color(0xFF00FF88),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 4. THE POSTER CARD WITH CINEMATIC TRANSITION TO BOTTOM-LEFT
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    left: _isCardMinimized ? miniCardLeft : centerCardLeft,
                    top: _isCardMinimized ? miniCardTop : centerCardTop,
                    width: _isCardMinimized ? miniCardW : centerCardW,
                    height: _isCardMinimized ? miniCardH : centerCardH,
                    child: GestureDetector(
                      onTap: _toggleCardPosition,
                      child: Hero(
                        tag: widget.heroTag,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_isCardMinimized ? 14 : 22),
                            boxShadow: [
                              BoxShadow(
                                color: kAccent.withValues(alpha: _isCardMinimized ? 0.35 : 0.4),
                                blurRadius: _isCardMinimized ? 20 : 40,
                                offset: const Offset(0, 8),
                              ),
                            ],
                            border: Border.all(
                              color: Colors.white.withValues(alpha: _isCardMinimized ? 0.35 : 0.25),
                              width: 1.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(_isCardMinimized ? 14 : 22),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (poster.isNotEmpty)
                                  CachedNetworkImage(
                                    imageUrl: poster,
                                    fit: BoxFit.cover,
                                    errorWidget: (c, u, e) => Container(color: kCardColor),
                                  )
                                else
                                  Container(color: kCardColor),

                                // Subtle tap indicator when minimized
                                if (_isCardMinimized)
                                  Positioned(
                                    bottom: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(
                                        Icons.fullscreen_rounded,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── DETAILS SECTION BELOW HERO (when poster is centered) ──
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 400),
              crossFadeState: _isCardMinimized
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                child: Column(
                  children: [
                    Text(
                      title.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.antonio(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildInfoPill("IMDb $rating", Icons.star, Colors.amber),
                        const SizedBox(width: 10),
                        _buildInfoPill(runtime, Icons.access_time, Colors.white70),
                        const SizedBox(width: 10),
                        _buildInfoPill("4K", Icons.hd, kAccent),
                      ],
                    ),
                  ],
                ),
              ),
              secondChild: const SizedBox(height: 12),
            ),

            // ── THE STORY ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "THE STORY",
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    synopsis,
                    style: GoogleFonts.outfit(
                      color: Colors.grey[400],
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    "CAST & CREW",
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  cast.isEmpty
                      ? const Text(
                          "Loading Cast...",
                          style: TextStyle(color: Colors.grey),
                        )
                      : SizedBox(
                          height: 90,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: cast.length,
                            itemBuilder: (context, index) {
                              final actor = cast[index];
                              return Container(
                                margin: const EdgeInsets.only(right: 20),
                                child: Column(
                                  children: [
                                    CircleAvatar(
                                      radius: 30,
                                      backgroundColor: kCardColor,
                                      backgroundImage: NetworkImage(
                                        actor['imageUrl'] ?? "",
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      actor['name'] ?? "",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ],
              ),
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),

      // ── FLOATING ACTION BUTTON ──
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        width: double.infinity,
        height: 60,
        child: ScaleTap(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ShowtimeScreen(movie: widget.movie),
            ),
          ),
          child: ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: kAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 10,
            ),
            child: const Text(
              "BOOK TICKETS",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoPill(String text, IconData icon, Color color, {bool isCompact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 8 : 12,
        vertical: isCompact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(isCompact ? 12 : 20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: isCompact ? 13 : 16),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: Colors.white,
              fontSize: isCompact ? 10.5 : 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
