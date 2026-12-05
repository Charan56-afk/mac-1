import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/features/social/buzz_details_screen.dart';
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';

// Note: _kPrismUserId is now loaded dynamically from SharedPreferences in each tile instance.

// ---------------------------------------------------------------------------
// PRISMATIC GLASS BUZZ TILE  –  v2 (Full-photo editorial card)
// Design: Full-bleed single photo + gradient overlay + rotating prism border
//         + INDUSTRY BUZZ pill + animated like button
// ---------------------------------------------------------------------------
class PrismaticGlassBuzzTile extends StatefulWidget {
  final Map<String, dynamic> post;
  final Color accentColor;
  final VoidCallback? onReturnFromDetail;

  const PrismaticGlassBuzzTile({
    super.key,
    required this.post,
    required this.accentColor,
    this.onReturnFromDetail,
  });

  @override
  State<PrismaticGlassBuzzTile> createState() => _PrismaticGlassBuzzTileState();
}

class _PrismaticGlassBuzzTileState extends State<PrismaticGlassBuzzTile>
    with TickerProviderStateMixin {
  late int _likes;
  bool _hasLiked = false;
  bool _hasBookmarked = false;
  String _localUserId = '@cineuser'; // Loaded from SharedPreferences

  // Like bounce
  late AnimationController _likeController;
  late Animation<double> _likeScale;

  // Double tap heart burst
  late AnimationController _doubleTapHeartController;
  late Animation<double> _doubleTapHeartScale;
  late Animation<double> _doubleTapHeartOpacity;
  bool _showDoubleTapHeart = false;

  // Rotation animation for rainbow border
  late AnimationController _rotationController;

  // Press scale
  double _scale = 1.0;

  @override
  void initState() {
    super.initState();
    _likes = ((widget.post['likes'] ?? 0) as num).toInt();
    // Initial state — will be corrected by _loadLocalState() after handle is loaded
    _hasLiked = false;
    _hasBookmarked = false;

    _likeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _likeScale = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.45), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.45, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _likeController, curve: Curves.easeOut));

    _doubleTapHeartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _doubleTapHeartScale = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 1.3), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.8), weight: 30),
    ]).animate(CurvedAnimation(parent: _doubleTapHeartController, curve: Curves.easeOut));

    _doubleTapHeartOpacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _doubleTapHeartController, curve: Curves.easeIn));

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _loadLocalState();
  }

  Future<void> _loadLocalState() async {
    final postId = widget.post['_id']?.toString();
    try {
      final prefs = await SharedPreferences.getInstance();
      // Load real logged-in user handle (CacheUtility stores with 'profile_' prefix)
      final handle = prefs.getString('profile_handle') ??
          prefs.getString('userHandle') ??
          prefs.getString('handle') ??
          prefs.getString('userId') ??
          '@cineuser';

      // Load local override keys (for buzz posts that have a separate like endpoint)
      final likedKeys = prefs.getStringList('local_liked_buzz') ?? [];
      final bookmarkKeys = prefs.getStringList('local_bookmarked_buzz') ?? [];

      if (mounted) {
        setState(() {
          _localUserId = handle;
          // Re-check server-side like/bookmark status with real handle
          final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
          final bookmarkedBy = (widget.post['bookmarkedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
          final cleanHandle = handle.replaceAll('@', '').toLowerCase();
          _hasLiked = likedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle) ||
              (postId != null && likedKeys.contains(postId));
          _hasBookmarked = bookmarkedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle) ||
              (postId != null && bookmarkKeys.contains(postId));
          // Adjust like count if local override has a like not reflected on server
          if (postId != null && likedKeys.contains(postId) && !likedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle)) {
            _likes++;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _likeController.dispose();
    _doubleTapHeartController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PrismaticGlassBuzzTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.post != oldWidget.post) {
      setState(() {
        _likes = ((widget.post['likes'] ?? 0) as num).toInt();
        final cleanHandle = _localUserId.replaceAll('@', '').toLowerCase();
        final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
        _hasLiked = likedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle);
        final bookmarkedBy = (widget.post['bookmarkedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
        _hasBookmarked = bookmarkedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle);
      });
    }
  }

  String _relativeTime(dynamic rawDate) {
    if (rawDate == null) return '';
    try {
      final dt = DateTime.parse(rawDate.toString()).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return '';
    }
  }

  Future<void> _toggleBookmark() async {
    final postId = widget.post['_id']?.toString();
    setState(() {
      _hasBookmarked = !_hasBookmarked;
      final bookmarkedBy = (widget.post['bookmarkedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasBookmarked) {
        if (!bookmarkedBy.contains(_localUserId)) bookmarkedBy.add(_localUserId);
      } else {
        bookmarkedBy.remove(_localUserId);
      }
      widget.post['bookmarkedBy'] = bookmarkedBy;
    });

    if (postId == null) return;
    try {
      // Also call backend bookmark endpoint so it persists
      http.post(
        Uri.parse('${AppConstants.industryBuzz}/$postId/bookmark'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'userHandle': _localUserId}),
      ).timeout(const Duration(seconds: 5));

      final prefs = await SharedPreferences.getInstance();
      final bookmarkKeys = prefs.getStringList('local_bookmarked_buzz') ?? [];
      if (_hasBookmarked) {
        if (!bookmarkKeys.contains(postId)) bookmarkKeys.add(postId);
      } else {
        bookmarkKeys.remove(postId);
      }
      await prefs.setStringList('local_bookmarked_buzz', bookmarkKeys);
      // Notify profile screen to refresh bookmarks tab
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}
  }

  void _onDoubleTapLike() {
    if (!_hasLiked) {
      _toggleLike();
    }
    setState(() => _showDoubleTapHeart = true);
    _doubleTapHeartController.forward(from: 0).then((_) {
      if (mounted) setState(() => _showDoubleTapHeart = false);
    });
  }

  Future<void> _toggleLike() async {
    _likeController.forward(from: 0);
    final postId = widget.post['_id']?.toString();

    setState(() {
      if (_hasLiked) {
        _likes = (_likes - 1).clamp(0, 999999999);
        _hasLiked = false;
      } else {
        _likes++;
        _hasLiked = true;
      }
      widget.post['likes'] = _likes;
      final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasLiked) {
        if (!likedBy.contains(_localUserId)) likedBy.add(_localUserId);
      } else {
        likedBy.remove(_localUserId);
      }
      widget.post['likedBy'] = likedBy;
    });

    if (postId == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final likedKeys = prefs.getStringList('local_liked_buzz') ?? [];
      if (_hasLiked) {
        if (!likedKeys.contains(postId)) likedKeys.add(postId);
      } else {
        likedKeys.remove(postId);
      }
      await prefs.setStringList('local_liked_buzz', likedKeys);
      // Notify profile screen to refresh liked posts tab
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}

    try {
      await http
          .post(
            Uri.parse('${AppConstants.industryBuzz}/$postId/like'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userId': _localUserId, 'userHandle': _localUserId}),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final String text = widget.post['content'] ?? widget.post['title'] ?? 'Industry Update';
    final List<dynamic> images = widget.post['images'] as List<dynamic>? ?? [];
    final String? imageUrl = images.isNotEmpty ? images[0] as String : widget.post['image'] as String?;
    final String timeAgo = _relativeTime(widget.post['createdAt']);

    final Color accent = widget.accentColor;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BuzzDetailsScreen(
            post: widget.post,
            accentColor: accent,
          ),
        ),
      ).then((_) {
        if (mounted) {
          setState(() {
            _likes = ((widget.post['likes'] ?? 0) as num).toInt();
            final likedBy = (widget.post['likedBy'] as List?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [];
            _hasLiked = likedBy.any((h) =>
                h.replaceAll('@', '').toLowerCase() ==
                _localUserId.replaceAll('@', '').toLowerCase());
          });
        }
        widget.onReturnFromDetail?.call();
      }),
      onTapDown: (_) => setState(() => _scale = 0.96),
      onTapUp: (_) => setState(() => _scale = 1.0),
      onTapCancel: () => setState(() => _scale = 1.0),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: _rotationController,
          builder: (context, child) {
            final double glowMultiplier = 0.18 + 0.06 * math.sin(_rotationController.value * 2 * math.pi);
            final double blurRadiusMultiplier = 16 + 4 * math.sin(_rotationController.value * 2 * math.pi);

            return Container(
              width: 275,
              height: 205,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: glowMultiplier),
                    blurRadius: blurRadiusMultiplier,
                    spreadRadius: 1.5,
                    offset: const Offset(0, 5),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: RainbowBorderPainter(
                  rotation: _rotationController.value,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2.5),
                  child: child,
                ),
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19.5),
            child: _buildCardInner(
              imageUrl: imageUrl,
              text: text,
              timeAgo: timeAgo,
              accent: accent,
            ),
          ),
        ),
      ),
    );
  }

  void _showQuickReadModal(BuildContext context, Color accent, String text, String? imageUrl, String timeAgo) {
    final int commentsCount = (widget.post['comments'] as List?)?.length ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.78,
            decoration: BoxDecoration(
              color: const Color(0xFF0F0C1B),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(
                color: accent.withValues(alpha: 0.4),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.25),
                  blurRadius: 25,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: Column(
                children: [
                  // Top Drag handle & Header Image
                  Stack(
                    children: [
                      if (imageUrl != null && imageUrl.isNotEmpty)
                        CachedNetworkImage(
                          imageUrl: imageUrl,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                        )
                      else
                        Container(
                          width: double.infinity,
                          height: 180,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [const Color(0xFF1E102E), accent.withValues(alpha: 0.4), const Color(0xFF0B0816)],
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.5),
                                Colors.transparent,
                                const Color(0xFF0F0C1B),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Top pill handle
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white38,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                      // Category Tag
                      Positioned(
                        bottom: 12,
                        left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 8),
                            ],
                          ),
                          child: Text(
                            '⚡ INDUSTRY BUZZ',
                            style: GoogleFonts.outfit(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      // Close button
                      Positioned(
                        top: 14,
                        right: 14,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(ctx),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Article Content Body
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      children: [
                        // Timestamp & Author line
                        Row(
                          children: [
                            const Icon(Icons.access_time_rounded, color: Colors.white38, size: 13),
                            const SizedBox(width: 5),
                            Text(
                              timeAgo.isEmpty ? 'Just now' : timeAgo,
                              style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                            ),
                            Builder(
                              builder: (context) {
                                final author = (widget.post['author'] ?? widget.post['user'] ?? '').toString();
                                if (author.isEmpty) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ProfileScreen(userHandle: author),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      author.startsWith('@') ? author : '@$author',
                                      style: GoogleFonts.outfit(
                                        color: widget.accentColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'VERIFIED SOURCE',
                                style: GoogleFonts.outfit(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // Title
                        Text(
                          text,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Full Article Text body
                        Text(
                          widget.post['desc'] ?? widget.post['description'] ?? widget.post['content'] ?? 'Latest updates from the film industry.',
                          style: GoogleFonts.outfit(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.55,
                            fontWeight: FontWeight.w400,
                          ),
                        ),

                        const SizedBox(height: 24),
                        const Divider(color: Colors.white12, height: 1),
                        const SizedBox(height: 16),

                        // Interactive Action Controls Bar
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            // Like
                            GestureDetector(
                              onTap: () {
                                _toggleLike();
                                setModalState(() {});
                              },
                              child: Row(
                                children: [
                                  Icon(
                                    _hasLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: _hasLiked ? const Color(0xFFFF0055) : Colors.white60,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text('$_likes', style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),

                            // Comments Count
                            Row(
                              children: [
                                const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white60, size: 18),
                                const SizedBox(width: 6),
                                Text('$commentsCount', style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                              ],
                            ),

                            // Bookmark
                            GestureDetector(
                              onTap: () {
                                _toggleBookmark();
                                setModalState(() {});
                              },
                              child: Row(
                                children: [
                                  Icon(
                                    _hasBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                                    color: _hasBookmarked ? const Color(0xFFFFD700) : Colors.white60,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(_hasBookmarked ? 'Saved' : 'Save', style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),

                            // Share
                            GestureDetector(
                              onTap: () {
                                CineShareSheet.show(context, sharedItem: {
                                  'itemType': 'buzz',
                                  'itemId': widget.post['_id'] ?? 'buzz_1',
                                  'title': text,
                                  'image': imageUrl,
                                });
                              },
                              child: Row(
                                children: [
                                  const Icon(Icons.share_rounded, color: Color(0xFF00F0FF), size: 18),
                                  const SizedBox(width: 6),
                                  Text('Share', style: GoogleFonts.outfit(color: const Color(0xFF00F0FF), fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardInner({
    required String? imageUrl,
    required String text,
    required String timeAgo,
    required Color accent,
  }) {
    final int commentsCount = (widget.post['comments'] as List?)?.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. TOP SECTION: HERO IMAGE WITH FROSTED BADGES + DOUBLE TAP LIKE (54% height)
        Expanded(
          flex: 54,
          child: GestureDetector(
            onDoubleTap: _onDoubleTapLike,
            onLongPress: () => _showQuickReadModal(context, accent, text, imageUrl, timeAgo),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Cover Image / Fallback Gradient
                imageUrl != null && imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: const Color(0xFF0D0B18),
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                        errorWidget: (context, url, error) => Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                const Color(0xFF1E102E),
                                accent.withValues(alpha: 0.3),
                                const Color(0xFF0B0816),
                              ],
                            ),
                          ),
                          child: const Center(
                            child: Icon(Icons.movie_filter_rounded,
                                color: Colors.white24, size: 28),
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFF1E102E),
                              accent.withValues(alpha: 0.35),
                              const Color(0xFF0B0816),
                            ],
                          ),
                        ),
                        child: const Center(
                          child: Icon(Icons.bolt_rounded,
                              color: Colors.white30, size: 32),
                        ),
                      ),

                // Frosted Vignette Dark Gradient Overlay
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.4, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.black.withValues(alpha: 0.15),
                          Colors.black.withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),
                ),

                // Double Tap Animated Glowing Heart Overlay
                if (_showDoubleTapHeart)
                  Center(
                    child: FadeTransition(
                      opacity: _doubleTapHeartOpacity,
                      child: ScaleTransition(
                        scale: _doubleTapHeartScale,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF0055).withValues(alpha: 0.3),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF0055).withValues(alpha: 0.6),
                                blurRadius: 20,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: Colors.white,
                            size: 44,
                          ),
                        ),
                      ),
                    ),
                  ),

                // INDUSTRY BUZZ Frosted Glass Pill Tag (top-left)
                Positioned(
                  top: 9,
                  left: 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.6),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.2),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: accent,
                                    blurRadius: 5,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '⚡ INDUSTRY BUZZ',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Top-Right Badges: Bookmark & Time-Ago
                Positioned(
                  top: 9,
                  right: 9,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Bookmark toggle button
                      GestureDetector(
                        onTap: _toggleBookmark,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              padding: const EdgeInsets.all(4.5),
                              decoration: BoxDecoration(
                                color: _hasBookmarked
                                    ? const Color(0xFFFFD700).withValues(alpha: 0.3)
                                    : Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _hasBookmarked
                                      ? const Color(0xFFFFD700)
                                      : Colors.white12,
                                  width: 0.8,
                                ),
                              ),
                              child: Icon(
                                _hasBookmarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_outline_rounded,
                                color: _hasBookmarked
                                    ? const Color(0xFFFFD700)
                                    : Colors.white70,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                      ),

                      if (timeAgo.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white12, width: 0.8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.access_time_rounded,
                                      color: Colors.white70, size: 9),
                                  const SizedBox(width: 3),
                                  Text(
                                    timeAgo,
                                    style: GoogleFonts.outfit(
                                      color: Colors.white70,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 2. NEON SPECTRUM GLOW DIVIDER LINE
        Container(
          height: 1.5,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: 0.2),
                accent,
                const Color(0xFF00F0FF),
                accent,
                accent.withValues(alpha: 0.2),
              ],
            ),
          ),
        ),

        // 3. BOTTOM SECTION: OBSIDIAN GLASS CONTENT & ACTIONS (46% height)
        Expanded(
          flex: 46,
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF0E0D17),
            ),
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Headline Text with Left Accent Indicator
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 3.5,
                        height: 26,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // Footer Row: READ STORY pill + Actions (Like, Comment, Share)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // READ STORY Pill Button (Opens Quick Read Modal)
                    GestureDetector(
                      onTap: () => _showQuickReadModal(context, accent, text, imageUrl, timeAgo),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'READ',
                              style: GoogleFonts.outfit(
                                color: accent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(Icons.arrow_forward_ios_rounded,
                                color: accent, size: 8.5),
                          ],
                        ),
                      ),
                    ),

                    // Actions Group: Like, Comment, Share
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Interactive Like Button with Bounce & Count
                        GestureDetector(
                          onTap: _toggleLike,
                          child: ScaleTransition(
                            scale: _likeScale,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: _hasLiked
                                    ? const Color(0xFFFF0055).withValues(alpha: 0.15)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _hasLiked
                                      ? const Color(0xFFFF0055).withValues(alpha: 0.5)
                                      : Colors.white10,
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _hasLiked
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: _hasLiked
                                        ? const Color(0xFFFF0055)
                                        : Colors.white60,
                                    size: 13.5,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$_likes',
                                    style: GoogleFonts.outfit(
                                      color: _hasLiked
                                          ? const Color(0xFFFF0055)
                                          : Colors.white70,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        // Comments Badge
                        GestureDetector(
                          onTap: () => _showQuickReadModal(context, accent, text, imageUrl, timeAgo),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white10, width: 0.8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: Colors.white60,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '$commentsCount',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        // Share Action Button
                        GestureDetector(
                          onTap: () {
                            CineShareSheet.show(
                              context,
                              sharedItem: {
                                'itemType': 'buzz',
                                'itemId': widget.post['_id'] ?? 'buzz_1',
                                'title': text,
                                'image': imageUrl,
                              },
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                            child: const Icon(
                              Icons.share_rounded,
                              size: 12.5,
                              color: Color(0xFF00F0FF),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RainbowBorderPainter - Paints a precise rotating rainbow stroke around the card.
// This prevents background color bleed under the card body.
// ─────────────────────────────────────────────────────────────────────────────
class RainbowBorderPainter extends CustomPainter {
  final double rotation;

  RainbowBorderPainter({required this.rotation});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const strokeWidth = 2.5;
    // Deflate the rect so the entire stroke width sits inside the container bounds
    final borderRect = rect.deflate(strokeWidth / 2);
    final rrect = RRect.fromRectAndRadius(borderRect, const Radius.circular(21));

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        colors: const [
          Color(0xFFFF3366), // Red/Pink
          Color(0xFFFF9933), // Amber
          Color(0xFF00F0FF), // Neon Cyan
          Color(0xFF33FF99), // Mint Green
          Color(0xFF9933FF), // Electric Indigo
          Color(0xFFFF33CC), // Magenta
          Color(0xFFFF3366), // Red (loop)
        ],
        transform: GradientRotation(rotation * 2 * math.pi),
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant RainbowBorderPainter oldDelegate) {
    return oldDelegate.rotation != rotation;
  }
}