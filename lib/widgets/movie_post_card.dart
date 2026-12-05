import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_application_1/features/movies/movie_details_screen.dart';
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/core/theme_provider.dart';
import 'package:flutter_application_1/services/http_cache_service.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/widgets/cine_custom_share_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';

// --- SMART CARD WIDGET ---
class MoviePostCard extends StatefulWidget {
  final Map post;
  final String currentUserId;

  const MoviePostCard({
    super.key,
    required this.post,
    required this.currentUserId,
  });

  @override
  State<MoviePostCard> createState() => _MoviePostCardState();
}

class _MoviePostCardState extends State<MoviePostCard> {
  late bool isLiked;
  late int likeCount;
  late double currentRating;
  late List comments;
  bool isBookmarked = false;
  DateTime _lastLikeCall = DateTime(2000);

  @override
  void initState() {
    super.initState();
    List likedBy = widget.post['likedBy'] ?? [];
    isLiked = likedBy.contains(widget.currentUserId);
    likeCount = widget.post['likes'] ?? 0;
    currentRating = (widget.post['rating'] ?? 0).toDouble();
    comments = widget.post['commentsList'] ?? [];
    final bookmarkedBy = widget.post['bookmarkedBy'] as List? ?? [];
    isBookmarked = bookmarkedBy.contains(widget.currentUserId);
    _loadBookmarkedState();
  }

  Future<void> _loadBookmarkedState() async {
    final postId = widget.post['_id']?.toString();
    if (postId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final bookmarks = prefs.getStringList('local_bookmarked_reviews') ?? [];
      if (bookmarks.contains(postId) && mounted) {
        setState(() => isBookmarked = true);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant MoviePostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.post != oldWidget.post ||
        widget.currentUserId != oldWidget.currentUserId ||
        widget.post['likes'] != oldWidget.post['likes'] ||
        widget.post['rating'] != oldWidget.post['rating'] ||
        widget.post['commentsList'] != oldWidget.post['commentsList']) {
      setState(() {
        List likedBy = widget.post['likedBy'] ?? [];
        isLiked = likedBy.contains(widget.currentUserId);
        likeCount = widget.post['likes'] ?? 0;
        currentRating = (widget.post['rating'] ?? 0).toDouble();
        comments = widget.post['commentsList'] ?? [];
      });
    }
  }

  Future<void> _toggleLike() async {
    // Throttle: ignore if called within 1s (prevents spam at scale)
    final now = DateTime.now();
    if (now.difference(_lastLikeCall).inSeconds < 1) return;
    _lastLikeCall = now;

    final prevLiked = isLiked;
    final prevCount = likeCount;

    setState(() {
      if (isLiked) {
        isLiked = false;
        likeCount = (likeCount - 1).clamp(0, 999999999);
      } else {
        isLiked = true;
        likeCount++;
      }
      widget.post['likes'] = likeCount;
      final likedBy = (widget.post['likedBy'] as List?)?.cast<String>() ?? [];
      if (isLiked) {
        if (!likedBy.contains(widget.currentUserId)) likedBy.add(widget.currentUserId);
      } else {
        likedBy.remove(widget.currentUserId);
      }
      widget.post['likedBy'] = likedBy;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final likedReviews = prefs.getStringList('local_liked_reviews') ?? [];
      final idStr = widget.post['_id'].toString();
      if (isLiked) {
        if (!likedReviews.contains(idStr)) likedReviews.add(idStr);
      } else {
        likedReviews.remove(idStr);
      }
      await prefs.setStringList('local_liked_reviews', likedReviews);
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}

    try {
      final res = await http.put(
        Uri.parse('${AppConstants.reviews}/${widget.post['_id']}/like'),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"userId": widget.currentUserId}),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        // Sync server response back to local state
        final data = json.decode(res.body);
        // Bust the Flutter-side HttpCacheService entry so detail screen sees fresh data
        final reviewUrl = '${AppConstants.reviews}/${widget.post['_id']}';
        await HttpCacheService.get(Uri.parse(reviewUrl), forceRefresh: true);
        if (mounted) {
          setState(() {
            likeCount = (data['likes'] ?? likeCount) is int
                ? data['likes'] ?? likeCount
                : int.tryParse(data['likes'].toString()) ?? likeCount;
            final freshLikedBy = List<dynamic>.from(data['likedBy'] ?? []);
            isLiked = freshLikedBy.contains(widget.currentUserId);
            widget.post['likes'] = likeCount;
            widget.post['likedBy'] = freshLikedBy;
          });
        }
      } else {
        _rollbackLike(prevLiked, prevCount);
      }
    } catch (e) {
      debugPrint("Like failed: $e");
      _rollbackLike(prevLiked, prevCount);
    }
  }

  Future<void> _toggleBookmark() async {
    final postId = widget.post['_id']?.toString();
    if (postId == null) return;

    setState(() {
      isBookmarked = !isBookmarked;
      final bookmarkedBy = (widget.post['bookmarkedBy'] as List?)?.cast<String>() ?? [];
      if (isBookmarked) {
        if (!bookmarkedBy.contains(widget.currentUserId)) bookmarkedBy.add(widget.currentUserId);
      } else {
        bookmarkedBy.remove(widget.currentUserId);
      }
      widget.post['bookmarkedBy'] = bookmarkedBy;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final bookmarks = prefs.getStringList('local_bookmarked_reviews') ?? [];
      if (isBookmarked) {
        if (!bookmarks.contains(postId)) bookmarks.add(postId);
      } else {
        bookmarks.remove(postId);
      }
      await prefs.setStringList('local_bookmarked_reviews', bookmarks);
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}

    try {
      await http.put(
        Uri.parse('${AppConstants.reviews}/$postId/bookmark'),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"userId": widget.currentUserId}),
      ).timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  void _rollbackLike(bool prevLiked, int prevCount) {
    if (!mounted) return;
    setState(() {
      isLiked = prevLiked;
      likeCount = prevCount;
      widget.post['likes'] = likeCount;
      final likedBy = (widget.post['likedBy'] as List?)?.cast<String>() ?? [];
      if (isLiked) {
        if (!likedBy.contains(widget.currentUserId)) likedBy.add(widget.currentUserId);
      } else {
        likedBy.remove(widget.currentUserId);
      }
      widget.post['likedBy'] = likedBy;
    });
  }

  void _showShareSheet() {
    CineShareSheet.show(
      context,
      sharedItem: {
        'itemType': 'cinefeed',
        'itemId': widget.post['_id'] ?? 'post_1',
        'title': '${widget.post['movieTitle'] ?? "Movie Review"} - ${widget.post['comment'] ?? ""}',
        'image': widget.post['posterUrl'],
      },
    );
  }

  void _showCommentDialog() {
    TextEditingController commentController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: CineColors.bgDepth,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: CineColors.accentNebula.withValues(alpha: 0.3), width: 1),
          ),
          title: Text(
            "Add Comment",
            style: GoogleFonts.outfit(
              color: Colors.white, fontWeight: FontWeight.w800,
            ),
          ),
          content: TextField(
            controller: commentController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "Type your thoughts...",
              hintStyle: TextStyle(color: CineColors.textDim),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: CineColors.accentNebula.withValues(alpha: 0.5)),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: CineColors.accentNebula, width: 2),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel", style: GoogleFonts.outfit(color: CineColors.textMuted)),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [CineColors.accentNebula, CineColors.accentIce]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: ElevatedButton(
                onPressed: () async {
                  if (commentController.text.isNotEmpty) {
                    final text = commentController.text;
                    final optimisticComment = {
                      "user": widget.currentUserId,
                      "text": text,
                    };
                    if (mounted) {
                      setState(() {
                        comments.add(optimisticComment);
                        widget.post['commentsList'] = comments;
                      });
                    }
                    if (context.mounted) {
                      Navigator.pop(context);
                    }

                    try {
                      final url = Uri.parse(
                        '${AppConstants.reviews}/${widget.post['_id']}/comment'
                      );
                      final res = await http.post(
                        url,
                        headers: {"Content-Type": "application/json"},
                        body: json.encode({
                          "user": widget.currentUserId,
                          "text": text,
                        }),
                      ).timeout(const Duration(seconds: 8));

                      if (res.statusCode == 200) {
                        final data = json.decode(res.body);
                        if (mounted) {
                          setState(() {
                            comments = List.from(data['commentsList'] ?? comments);
                            widget.post['commentsList'] = comments;
                          });
                        }
                        UserActivityNotifier.instance.notifyChanged();
                      } else {
                        _rollbackComment(optimisticComment);
                      }
                    } catch (e) {
                      debugPrint("Comment failed: $e");
                      _rollbackComment(optimisticComment);
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
                child: Text(
                  "Post",
                  style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _rollbackComment(Map optimisticComment) {
    if (!mounted) return;
    setState(() {
      comments.remove(optimisticComment);
      widget.post['commentsList'] = comments;
    });
  }


  @override
  Widget build(BuildContext context) {
    final movieTitle = widget.post['movieTitle'] ?? "Unknown Title";
    final comment = widget.post['comment'] ?? "No description";
    final posterUrl = widget.post['posterUrl'] ?? "";

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(
              movie: widget.post,
              heroTag: widget.post['_id'],
              showBookingButton: false,
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              List likedBy = widget.post['likedBy'] ?? [];
              isLiked = likedBy.contains(widget.currentUserId);
              likeCount = widget.post['likes'] ?? 0;
              currentRating = (widget.post['rating'] ?? 0).toDouble();
              comments = widget.post['commentsList'] ?? [];
            });
          }
        });
      },
      child: Container(
        height: 470,
        margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            // 1. Base Panel — obsidian glass
            // 1. Base Panel — obsidian glass with frosted backdrop
            Positioned(
              top: 60,
              left: 0, right: 0, bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                      blurRadius: 24,
                      spreadRadius: -4,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.65),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF141726).withValues(alpha: 0.90),
                            const Color(0xFF0A0C16).withValues(alpha: 0.95),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 2. Floating Poster with ember glow
            Positioned(
              top: 0,
              left: 20, right: 20,
              height: 280,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.75),
                      blurRadius: 30,
                      offset: const Offset(0, 14),
                    ),
                    BoxShadow(
                      color: CineColors.accentEmber.withValues(alpha: 0.15),
                      blurRadius: 22,
                      spreadRadius: -4,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: CachedNetworkImage(
                    imageUrl: posterUrl,
                    fit: BoxFit.cover,
                    placeholder: (c, u) => Container(
                      color: CineColors.bgElevated,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: CineColors.accentNebula, strokeWidth: 2,
                        ),
                      ),
                    ),
                    errorWidget: (c, u, e) => Container(
                      color: CineColors.bgElevated,
                      child: const Icon(Icons.broken_image_rounded, color: Colors.white24, size: 40),
                    ),
                  ),
                ),
              ),
            ),

            // 3. Star Rating Badge — ember/gold glow
            Positioned(
              top: 258,
              right: 32,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [CineColors.accentStar, CineColors.accentEmber],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: CineColors.accentStar.withValues(alpha: 0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.white, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      currentRating.toStringAsFixed(1),
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Info Panel
            Positioned(
              top: 310,
              left: 20, right: 20, bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder: (context) {
                      final reviewer = (widget.post['user'] ?? widget.post['userHandle'] ?? '').toString();
                      if (reviewer.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(userHandle: reviewer),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 9,
                                backgroundColor: CineColors.accentNebula.withValues(alpha: 0.3),
                                child: Text(
                                  reviewer.replaceAll('@', '').isNotEmpty
                                      ? reviewer.replaceAll('@', '')[0].toUpperCase()
                                      : 'U',
                                  style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                reviewer.startsWith('@') ? reviewer : '@$reviewer',
                                style: GoogleFonts.outfit(
                                  color: CineColors.accentNebula,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          movieTitle,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.post['isVerified'] == true)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: CineColors.accentIce.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(color: CineColors.accentIce.withValues(alpha: 0.4), width: 1),
                            ),
                            child: const Icon(Icons.verified_rounded, color: CineColors.accentIce, size: 13),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Text(
                      comment,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: CineColors.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Interaction Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildInteractionIcon(
                        icon: isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: isLiked ? CineColors.accentCoral : CineColors.textMuted,
                        label: "$likeCount",
                        onTap: _toggleLike,
                        glowColor: isLiked ? CineColors.accentCoral : null,
                      ),
                      _buildInteractionIcon(
                        icon: Icons.chat_bubble_outline_rounded,
                        color: CineColors.textMuted,
                        label: "${comments.length}",
                        onTap: _showCommentDialog,
                      ),
                      _buildInteractionIcon(
                        icon: isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        color: isBookmarked ? CineColors.accentStar : CineColors.textMuted,
                        label: isBookmarked ? "Saved" : "Save",
                        onTap: _toggleBookmark,
                        glowColor: isBookmarked ? CineColors.accentStar : null,
                      ),
                      GestureDetector(
                        onTap: _showShareSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: CineColors.accentIce.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: CineColors.accentIce.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CineCustomShareIcon(
                                size: 15,
                                color: CineColors.accentIce,
                                style: CineShareIconStyle.standardShare,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "Share",
                                style: GoogleFonts.outfit(
                                  color: CineColors.accentIce,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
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
  }

  Widget _buildInteractionIcon({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
    Color? glowColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: glowColor != null ? glowColor.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
