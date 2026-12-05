import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';

class BuzzDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> post;
  final Color accentColor;

  const BuzzDetailsScreen({
    super.key,
    required this.post,
    required this.accentColor,
  });

  @override
  State<BuzzDetailsScreen> createState() => _BuzzDetailsScreenState();
}

class _BuzzDetailsScreenState extends State<BuzzDetailsScreen>
    with SingleTickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────────
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  List<dynamic> _comments = [];
  bool _isSubmitting = false;
  bool _isFocused = false;
  String _localUserId = '@cineuser'; // Loaded from SharedPreferences

  int _likes = 0;
  int _dislikes = 0;
  bool _hasLiked = false;
  bool _hasDisliked = false;
  bool _hasBookmarked = false;

  // ── Init / Dispose ─────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    // Seed UI immediately from cached post data
    _comments = List.from(widget.post['comments'] ?? []);
    _likes = ((widget.post['likes'] ?? 0) as num).toInt();
    _dislikes = ((widget.post['dislikes'] ?? 0) as num).toInt();
    // Initial state — will be corrected by _loadLocalState() after handle loads
    _hasLiked = false;
    _hasDisliked = false;

    _loadLocalState().then((_) {
      final postId = widget.post['_id']?.toString();
      if (postId != null) {
        _refreshPost(postId);
      }
    });
  }

  void _reconcileState(
    String? localStatus,
    int serverLikes,
    int serverDislikes,
    bool serverHasLiked,
    bool serverHasDisliked,
  ) {
    if (localStatus == 'like') {
      _hasLiked = true;
      _hasDisliked = false;
      _likes = serverLikes;
      if (!serverHasLiked) _likes++;
      _dislikes = serverDislikes;
      if (serverHasDisliked) _dislikes = (_dislikes - 1).clamp(0, 999999999);
    } else if (localStatus == 'dislike') {
      _hasLiked = false;
      _hasDisliked = true;
      _likes = serverLikes;
      if (serverHasLiked) _likes = (_likes - 1).clamp(0, 999999999);
      _dislikes = serverDislikes;
      if (!serverHasDisliked) _dislikes++;
    } else if (localStatus == 'none') {
      _hasLiked = false;
      _hasDisliked = false;
      _likes = serverLikes;
      if (serverHasLiked) _likes = (_likes - 1).clamp(0, 999999999);
      _dislikes = serverDislikes;
      if (serverHasDisliked) _dislikes = (_dislikes - 1).clamp(0, 999999999);
    } else {
      _hasLiked = serverHasLiked;
      _hasDisliked = serverHasDisliked;
      _likes = serverLikes;
      _dislikes = serverDislikes;
    }
    
    widget.post['likes'] = _likes;
    widget.post['dislikes'] = _dislikes;
    
    final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
    if (_hasLiked) {
      if (!likedBy.contains(_localUserId)) likedBy.add(_localUserId);
    } else {
      likedBy.remove(_localUserId);
    }
    widget.post['likedBy'] = likedBy;

    final dislikedBy = (widget.post['dislikedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
    if (_hasDisliked) {
      if (!dislikedBy.contains(_localUserId)) dislikedBy.add(_localUserId);
    } else {
      dislikedBy.remove(_localUserId);
    }
    widget.post['dislikedBy'] = dislikedBy;
  }

  Future<void> _loadLocalState() async {
    final postId = widget.post['_id']?.toString();
    if (postId == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      // Load real logged-in user handle
      final handle = prefs.getString('profile_handle') ??
          prefs.getString('userHandle') ??
          prefs.getString('handle') ??
          '@cineuser';

      final int serverLikes = ((widget.post['likes'] ?? 0) as num).toInt();
      final int serverDislikes = ((widget.post['dislikes'] ?? 0) as num).toInt();
      final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final dislikedBy = (widget.post['dislikedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      final cleanHandle = handle.replaceAll('@', '').toLowerCase();
      final bool serverHasLiked = likedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle);
      final bool serverHasDisliked = dislikedBy.any((h) => h.replaceAll('@', '').toLowerCase() == cleanHandle);

      if (mounted) setState(() => _localUserId = handle);

      String? localStatus = prefs.getString('buzz_interact_$postId');
      if (localStatus == null) {
        final likedKeys = prefs.getStringList('local_liked_buzz') ?? [];
        final dislikedKeys = prefs.getStringList('local_disliked_buzz') ?? [];
        if (likedKeys.contains(postId)) {
          localStatus = 'like';
          await prefs.setString('buzz_interact_$postId', 'like');
        } else if (dislikedKeys.contains(postId)) {
          localStatus = 'dislike';
          await prefs.setString('buzz_interact_$postId', 'dislike');
        }
      }

      final bookmarkedKeys = prefs.getStringList('local_bookmarked_buzz') ?? [];
      final bool serverHasBookmarked = (widget.post['bookmarkedBy'] as List?)?.any((h) => h.toString().replaceAll('@', '').toLowerCase() == cleanHandle) ?? false;
      final isBookmarked = bookmarkedKeys.contains(postId) || serverHasBookmarked;

      setState(() {
        _hasBookmarked = isBookmarked;
        _reconcileState(localStatus, serverLikes, serverDislikes, serverHasLiked, serverHasDisliked);

        // Load local comments
        final cachedCommentsRaw = prefs.getString('local_comments_$postId');
        if (cachedCommentsRaw != null) {
          final List<dynamic> localComments = json.decode(cachedCommentsRaw);
          final Set<String> existingCommentsText = _comments.map((c) => (c['text'] ?? '').toString()).toSet();
          for (final lc in localComments) {
            final text = lc['text'] ?? '';
            if (!existingCommentsText.contains(text)) {
              _comments.add(lc);
            }
          }
          _comments.sort((a, b) {
            final ad = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime.now();
            final bd = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime.now();
            return ad.compareTo(bd);
          });
          widget.post['comments'] = _comments;
        }
      });
    } catch (_) {}
  }

  void _onFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _commentController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  String _relativeTime(dynamic rawDate) {
    if (rawDate == null) return '';
    try {
      final dt = DateTime.parse(rawDate.toString()).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${(diff.inDays / 7).floor()}w ago';
    } catch (_) {
      return '';
    }
  }

  String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  // ── Re-fetch from Server ───────────────────────────────────────────────────
  Future<void> _refreshPost(String postId) async {
    try {
      final res = await http
          .get(Uri.parse('${AppConstants.industryBuzz}/$postId'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && mounted) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        
        final int serverLikes = ((data['likes'] ?? 0) as num).toInt();
        final int serverDislikes = ((data['dislikes'] ?? 0) as num).toInt();
        final lb = (data['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
        final db = (data['dislikedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
        final cleanH = _localUserId.replaceAll('@', '').toLowerCase();
        final bool serverHasLiked = lb.any((h) => h.replaceAll('@', '').toLowerCase() == cleanH);
        final bool serverHasDisliked = db.any((h) => h.replaceAll('@', '').toLowerCase() == cleanH);

        final prefs = await SharedPreferences.getInstance();
        final String? localStatus = prefs.getString('buzz_interact_$postId');
        final bKeys = prefs.getStringList('local_bookmarked_buzz') ?? [];
        final bool hasBm = bKeys.contains(postId) || ((data['bookmarkedBy'] as List?)?.any((h) => h.toString().replaceAll('@', '').toLowerCase() == cleanH) ?? false);

        setState(() {
          _hasBookmarked = hasBm;
          _comments = List.from(data['comments'] ?? []);
          _reconcileState(localStatus, serverLikes, serverDislikes, serverHasLiked, serverHasDisliked);

          // Also reload local comments cache merge
          final cachedCommentsRaw = prefs.getString('local_comments_$postId');
          if (cachedCommentsRaw != null) {
            final List<dynamic> localComments = json.decode(cachedCommentsRaw);
            final Set<String> existingCommentsText = _comments.map((c) => (c['text'] ?? '').toString()).toSet();
            bool dirty = false;
            for (final lc in localComments) {
              final text = lc['text'] ?? '';
              if (!existingCommentsText.contains(text)) {
                _comments.add(lc);
                dirty = true;
              }
            }
            if (dirty) {
              _comments.sort((a, b) {
                final ad = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime.now();
                final bd = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime.now();
                return ad.compareTo(bd);
              });
              widget.post['comments'] = _comments;
            }
          }
        });
      }
    } catch (_) {
      /* keep optimistic state */
    }
  }

  // ── Toggle Bookmark ────────────────────────────────────────────────────────
  Future<void> _toggleBookmark() async {
    final postId = widget.post['_id']?.toString();
    if (postId == null) return;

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

    try {
      final prefs = await SharedPreferences.getInstance();
      final bookmarkedKeys = prefs.getStringList('local_bookmarked_buzz') ?? [];
      if (_hasBookmarked) {
        if (!bookmarkedKeys.contains(postId)) bookmarkedKeys.add(postId);
      } else {
        bookmarkedKeys.remove(postId);
      }
      await prefs.setStringList('local_bookmarked_buzz', bookmarkedKeys);
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}

    _showSnack(_hasBookmarked ? 'Saved to bookmarks' : 'Removed from bookmarks');

    try {
      await http
          .post(
            Uri.parse('${AppConstants.industryBuzz}/$postId/bookmark'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userId': _localUserId, 'userHandle': _localUserId}),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  // ── Toggle Like ────────────────────────────────────────────────────────────
  Future<void> _toggleLike() async {
    final postId = widget.post['_id']?.toString();


    setState(() {
      if (_hasLiked) {
        _likes = (_likes - 1).clamp(0, 999999999);
        _hasLiked = false;
      } else {
        if (_hasDisliked) {
          _dislikes = (_dislikes - 1).clamp(0, 999999999);
          _hasDisliked = false;
        }
        _likes++;
        _hasLiked = true;
      }
      widget.post['likes'] = _likes;
      widget.post['dislikes'] = _dislikes;
      
      final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasLiked) {
        if (!likedBy.contains(_localUserId)) likedBy.add(_localUserId);
      } else {
        likedBy.remove(_localUserId);
      }
      widget.post['likedBy'] = likedBy;

      final dislikedBy = (widget.post['dislikedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasDisliked) {
        if (!dislikedBy.contains(_localUserId)) dislikedBy.add(_localUserId);
      } else {
        dislikedBy.remove(_localUserId);
      }
      widget.post['dislikedBy'] = dislikedBy;
    });

    if (postId == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final likedKeys = prefs.getStringList('local_liked_buzz') ?? [];
      final dislikedKeys = prefs.getStringList('local_disliked_buzz') ?? [];
      if (_hasLiked) {
        if (!likedKeys.contains(postId)) likedKeys.add(postId);
        dislikedKeys.remove(postId);
      } else {
        likedKeys.remove(postId);
      }
      await prefs.setStringList('local_liked_buzz', likedKeys);
      await prefs.setStringList('local_disliked_buzz', dislikedKeys);
      // Notify profile screen to update likes tab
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
    } catch (_) {
      _showSnack('Offline mode: saved locally');
    }
  }

  Future<void> _toggleDislike() async {
    final postId = widget.post['_id']?.toString();


    setState(() {
      if (_hasDisliked) {
        _dislikes = (_dislikes - 1).clamp(0, 999999999);
        _hasDisliked = false;
      } else {
        if (_hasLiked) {
          _likes = (_likes - 1).clamp(0, 999999999);
          _hasLiked = false;
        }
        _dislikes++;
        _hasDisliked = true;
      }
      widget.post['likes'] = _likes;
      widget.post['dislikes'] = _dislikes;
      
      final likedBy = (widget.post['likedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasLiked) {
        if (!likedBy.contains(_localUserId)) likedBy.add(_localUserId);
      } else {
        likedBy.remove(_localUserId);
      }
      widget.post['likedBy'] = likedBy;

      final dislikedBy = (widget.post['dislikedBy'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (_hasDisliked) {
        if (!dislikedBy.contains(_localUserId)) dislikedBy.add(_localUserId);
      } else {
        dislikedBy.remove(_localUserId);
      }
      widget.post['dislikedBy'] = dislikedBy;
    });

    if (postId == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final likedKeys = prefs.getStringList('local_liked_buzz') ?? [];
      final dislikedKeys = prefs.getStringList('local_disliked_buzz') ?? [];
      if (_hasDisliked) {
        if (!dislikedKeys.contains(postId)) dislikedKeys.add(postId);
        likedKeys.remove(postId);
      } else {
        dislikedKeys.remove(postId);
      }
      await prefs.setStringList('local_liked_buzz', likedKeys);
      await prefs.setStringList('local_disliked_buzz', dislikedKeys);
      // Notify profile screen to update likes tab
      UserActivityNotifier.instance.notifyChanged();
    } catch (_) {}

    try {
      await http
          .post(
            Uri.parse('${AppConstants.industryBuzz}/$postId/dislike'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userId': _localUserId, 'userHandle': _localUserId}),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      _showSnack('Offline mode: saved locally');
    }
  }

  Future<void> _addComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSubmitting) return;
    final postId = widget.post['_id']?.toString();

    final optimistic = {
      '_id': 'local_${DateTime.now().millisecondsSinceEpoch}',
      'user': _localUserId,
      'text': text,
      'createdAt': DateTime.now().toIso8601String(),
    };

    setState(() {
      _isSubmitting = true;
      _comments.add(optimistic);
      widget.post['comments'] = _comments;
      _commentController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });

    if (postId != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('local_comments_$postId', json.encode(_comments));
      } catch (_) {}
    }

    if (postId != null) {
      try {
        final res = await http
            .post(
              Uri.parse('${AppConstants.industryBuzz}/$postId/comment'),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({'user': _localUserId, 'text': text}),
            )
            .timeout(const Duration(seconds: 5));

        if (res.statusCode == 200) {
          await _refreshPost(postId);
          // Notify profile screen to update comments tab
          UserActivityNotifier.instance.notifyChanged();
        } else {
          _showSnack('Offline mode: comment saved locally');
        }
      } catch (_) {
        _showSnack('Offline mode: comment saved locally');
      }
    }

    if (mounted) setState(() => _isSubmitting = false);
  }

  Future<void> _deleteComment(dynamic comment) async {
    final commentId = comment['_id']?.toString();
    final postId = widget.post['_id']?.toString();
    if (commentId == null || postId == null) return;

    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF12121A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Text('Delete Comment?',
                style: GoogleFonts.outfit(
                    color: Colors.white, fontWeight: FontWeight.bold)),
            content: Text('This action cannot be undone.',
                style: GoogleFonts.outfit(color: Colors.white60)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('Cancel',
                      style: GoogleFonts.outfit(color: Colors.white38))),
              TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text('Delete',
                      style: GoogleFonts.outfit(
                          color: const Color(0xFFFF0055),
                          fontWeight: FontWeight.bold))),
            ]));

    if (confirmed != true || !mounted) return;

    setState(() {
      _comments.remove(comment);
      widget.post['comments'] = _comments;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('local_comments_$postId', json.encode(_comments));
    } catch (_) {}

    try {
      await http
          .delete(
            Uri.parse('${AppConstants.industryBuzz}/$postId/comment/$commentId'),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.outfit(color: Colors.white)),
        backgroundColor: isError ? const Color(0xFFFF0055) : widget.accentColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
    @override
    @override
  Widget build(BuildContext context) {
    final String content = widget.post['content'] ?? 'Trending Update';
    final String author = widget.post['author'] ?? 'CineSocial';
    final List<dynamic> images = widget.post['images'] as List<dynamic>? ?? [];
    final String? imageUrl = images.isNotEmpty ? images.first.toString() : null;
    final String postedAt = _relativeTime(widget.post['createdAt']);
    final Color accent = widget.accentColor;

    return Scaffold(
      backgroundColor: const Color(0xFF07050F),
      body: Stack(
        children: [
          // ── Radial Backdrop Glow ──
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topRight,
                  radius: 1.3,
                  colors: [
                    accent.withValues(alpha: 0.12),
                    const Color(0xFF07050F),
                  ],
                ),
              ),
            ),
          ),

          Column(
            children: [
              // ── Scrollable content ─────────────────────────────────────────
              Expanded(
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    // ── HERO IMAGE SLIVER ──────────────────────────────────
                    SliverToBoxAdapter(
                      child: Stack(
                        children: [
                          // Rounded Image Header
                          ClipRRect(
                            borderRadius: const BorderRadius.only(
                              bottomLeft: Radius.circular(32),
                              bottomRight: Radius.circular(32),
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              height: 320,
                              child: imageUrl != null
                                  ? CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: 320,
                                      placeholder: (context, url) => Container(
                                        height: 320,
                                        color: const Color(0xFF100D20),
                                        child: const Center(
                                          child: CircularProgressIndicator(
                                            color: Colors.white24,
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                      errorWidget: (context, url, error) => Container(
                                        height: 320,
                                        color: const Color(0xFF100D20),
                                        child: const Center(
                                          child: Icon(Icons.broken_image_outlined,
                                              color: Colors.white24, size: 48),
                                        ),
                                      ),
                                    )
                                  : Container(
                                      height: 320,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            const Color(0xFF1A0D2E),
                                            accent.withValues(alpha: 0.35),
                                            const Color(0xFF07050F),
                                          ],
                                        ),
                                      ),
                                      child: Center(
                                        child: Icon(Icons.flash_on_rounded,
                                            color: accent.withValues(alpha: 0.5),
                                            size: 64),
                                      ),
                                    ),
                            ),
                          ),

                          // Sophisticated overlay gradient
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(32),
                                  bottomRight: Radius.circular(32),
                                ),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.45),
                                    Colors.transparent,
                                    const Color(0xFF07050F),
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                              ),
                            ),
                          ),

                          // ── BACK BUTTON (Frosted Glass) ──────────────────
                          Positioned(
                            top: MediaQuery.of(context).padding.top + 10,
                            left: 16,
                            child: GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.15),
                                          width: 1),
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // ── INDUSTRY BUZZ badge (Glow Style) ────────────────
                          Positioned(
                            top: MediaQuery.of(context).padding.top + 14,
                            right: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF0055).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: const Color(0xFFFF0055).withValues(alpha: 0.5),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF0055).withValues(alpha: 0.25),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.bolt_rounded,
                                      color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    'INDUSTRY BUZZ',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // ── Time badge (bottom-left of image) ─────────────
                          if (postedAt.isNotEmpty)
                            Positioned(
                              bottom: 16,
                              left: 20,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.1),
                                      width: 0.8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.access_time_rounded,
                                        color: Colors.white54, size: 12),
                                    const SizedBox(width: 5),
                                    Text(
                                      postedAt,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // ── CONTENT AREA (Glass Card Style) ──────────────────────
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.025),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.05),
                              width: 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Author row
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      if (author.isNotEmpty) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ProfileScreen(userHandle: author),
                                          ),
                                        );
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(2.0),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.5),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: accent.withValues(alpha: 0.2),
                                        child: Text(
                                          author.isNotEmpty
                                              ? author[0].toUpperCase()
                                              : 'C',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        if (author.isNotEmpty) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => ProfileScreen(userHandle: author),
                                            ),
                                          );
                                        }
                                      },
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                author,
                                                style: GoogleFonts.outfit(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Icon(
                                                Icons.verified_rounded,
                                                color: accent,
                                                size: 14,
                                              ),
                                            ],
                                          ),
                                          Text(
                                            'CineSocial Reporter',
                                            style: GoogleFonts.outfit(
                                              color: Colors.white38,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: accent.withValues(alpha: 0.4),
                                          width: 0.8),
                                    ),
                                    child: Text(
                                      'TRENDING',
                                      style: GoogleFonts.outfit(
                                        color: accent,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 18),

                              // Sleek Divider
                              Container(
                                height: 1,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      accent.withValues(alpha: 0.4),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 18),

                              // Main content text
                              Text(
                                content,
                                style: GoogleFonts.outfit(
                                  color: Colors.white.withValues(alpha: 0.95),
                                  fontSize: 16.5,
                                  height: 1.6,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),

                              const SizedBox(height: 24),

                              // ── Like / Dislike / Comment / Bookmark row ──────
                              Row(
                                children: [
                                  _ReactionButton(
                                    active: _hasLiked,
                                    activeColor: const Color(0xFFFF0055),
                                    icon: _hasLiked
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    label: _formatCount(_likes),
                                    onTap: _toggleLike,
                                  ),
                                  const SizedBox(width: 10),
                                  _ReactionButton(
                                    active: _hasDisliked,
                                    activeColor: const Color(0xFF00F0FF),
                                    icon: _hasDisliked
                                        ? Icons.thumb_down_rounded
                                        : Icons.thumb_down_off_alt_rounded,
                                    label: _formatCount(_dislikes),
                                    onTap: _toggleDislike,
                                  ),
                                  const SizedBox(width: 10),
                                  _ReactionButton(
                                    active: false,
                                    activeColor: accent,
                                    icon: Icons.chat_bubble_outline_rounded,
                                    label: '${_comments.length}',
                                    onTap: null,
                                  ),
                                  const SizedBox(width: 10),
                                  _ReactionButton(
                                    active: _hasBookmarked,
                                    activeColor: const Color(0xFFFFB800),
                                    icon: _hasBookmarked
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    label: _hasBookmarked ? 'Saved' : 'Save',
                                    onTap: _toggleBookmark,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ── COMMENTS TITLE BLOCK ─────────────────────────────────────────
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 18,
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.4),
                                    blurRadius: 6,
                                    spreadRadius: 0.5,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'COMMENTS (${_comments.length})',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            const Icon(Icons.sort,
                                color: Colors.white38, size: 18),
                          ],
                        ),
                      ),
                    ),

                    // ── COMMENT LIST SLIVER ──────────────────────────────────────────
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: _comments.isEmpty
                          ? SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 40),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 44,
                                        color: accent.withValues(alpha: 0.25),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'No comments yet.\nBe the first to share your thoughts!',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.outfit(
                                          color: Colors.white38,
                                          fontSize: 13.5,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final comment = _comments[index];
                                  final commentUser =
                                      (comment['user'] ?? 'Anonymous') as String;
                                  final commentText =
                                      (comment['text'] ?? '') as String;
                                  final commentTime =
                                      _relativeTime(comment['createdAt']);
                                  final isOwn = commentUser == _localUserId ||
                                      commentUser.replaceAll('@', '').toLowerCase() ==
                                          _localUserId.replaceAll('@', '').toLowerCase();

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: GestureDetector(
                                      onLongPress: isOwn
                                          ? () => _deleteComment(comment)
                                          : null,
                                      child: Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: isOwn
                                              ? accent.withValues(alpha: 0.08)
                                              : Colors.white.withValues(alpha: 0.02),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                            color: isOwn
                                                ? accent.withValues(alpha: 0.3)
                                                : Colors.white.withValues(alpha: 0.05),
                                            width: 1.0,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            GestureDetector(
                                              onTap: () {
                                                if (commentUser.isNotEmpty && commentUser != 'Anonymous' && commentUser != '?') {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) => ProfileScreen(userHandle: commentUser),
                                                    ),
                                                  );
                                                }
                                              },
                                              child: CircleAvatar(
                                                radius: 15,
                                                backgroundColor:
                                                    isOwn ? accent.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.08),
                                                child: Text(
                                                  commentUser.isNotEmpty
                                                      ? commentUser[0].toUpperCase()
                                                      : '?',
                                                  style: TextStyle(
                                                    color: isOwn ? Colors.white : Colors.white60,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      GestureDetector(
                                                        onTap: () {
                                                          if (commentUser.isNotEmpty && commentUser != 'Anonymous' && commentUser != '?') {
                                                            Navigator.push(
                                                              context,
                                                              MaterialPageRoute(
                                                                builder: (_) => ProfileScreen(userHandle: commentUser),
                                                              ),
                                                            );
                                                          }
                                                        },
                                                        child: Text(
                                                          commentUser,
                                                          style: GoogleFonts.outfit(
                                                            color: isOwn ? Colors.white : Colors.white70,
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                      if (isOwn) ...[
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                                          decoration: BoxDecoration(
                                                            color: accent.withValues(alpha: 0.15),
                                                            borderRadius: BorderRadius.circular(4),
                                                            border: Border.all(color: accent.withValues(alpha: 0.35), width: 0.8),
                                                          ),
                                                          child: Text(
                                                            'YOU',
                                                            style: GoogleFonts.outfit(
                                                              color: Colors.white,
                                                              fontSize: 8,
                                                              fontWeight: FontWeight.w900,
                                                              letterSpacing: 0.5,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                      if (commentTime.isNotEmpty) ...[
                                                        const SizedBox(width: 6),
                                                        Text(
                                                          '· $commentTime',
                                                          style: GoogleFonts.outfit(
                                                            color: Colors.white38,
                                                            fontSize: 11,
                                                          ),
                                                        ),
                                                      ],
                                                      const Spacer(),
                                                      if (isOwn)
                                                        GestureDetector(
                                                          onTap: () =>
                                                              _deleteComment(
                                                                  comment),
                                                          child: const Icon(
                                                            Icons.delete_outline_rounded,
                                                            size: 16,
                                                            color: Colors.white24,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    commentText,
                                                    style: GoogleFonts.outfit(
                                                      color: Colors.white.withValues(alpha: 0.9),
                                                      fontSize: 13.5,
                                                      height: 1.45,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                childCount: _comments.length,
                              ),
                            ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 100),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Pinned comment input (frosted glass bar) ──────────────────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.fromLTRB(
                      16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0812).withValues(alpha: 0.85),
                    border: Border(
                      top: BorderSide(
                        color: _isFocused
                            ? accent.withValues(alpha: 0.4)
                            : Colors.white.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _isFocused 
                            ? accent.withValues(alpha: 0.1)
                            : Colors.black45,
                        offset: const Offset(0, -4),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          focusNode: _focusNode,
                          style: const TextStyle(color: Colors.white, fontSize: 14.5),
                          maxLines: null,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _addComment(),
                          decoration: InputDecoration(
                            hintText: 'Add a comment…',
                            hintStyle: const TextStyle(color: Colors.white30),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.04),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06), width: 0.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(color: accent.withValues(alpha: 0.5), width: 1.0),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _CommentSendButton(
                        isSubmitting: _isSubmitting,
                        accentColor: accent,
                        onTap: _addComment,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Custom Styled Comment Send Button with Bounce ──
class _CommentSendButton extends StatefulWidget {
  final bool isSubmitting;
  final Color accentColor;
  final VoidCallback onTap;

  const _CommentSendButton({
    required this.isSubmitting,
    required this.accentColor,
    required this.onTap,
  });

  @override
  State<_CommentSendButton> createState() => _CommentSendButtonState();
}

class _CommentSendButtonState extends State<_CommentSendButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.isSubmitting ? null : widget.onTap,
      onTapDown: (_) => setState(() => _scale = 0.9),
      onTapUp: (_) => setState(() => _scale = 1.0),
      onTapCancel: () => setState(() => _scale = 1.0),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 100),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: widget.isSubmitting
                ? widget.accentColor.withValues(alpha: 0.3)
                : widget.accentColor,
            shape: BoxShape.circle,
            boxShadow: [
              if (!widget.isSubmitting)
                BoxShadow(
                  color: widget.accentColor.withValues(alpha: 0.4),
                  blurRadius: 10,
                  spreadRadius: 0.5,
                ),
            ],
          ),
          child: widget.isSubmitting
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : const Icon(
                  Icons.send_rounded,
                  color: Colors.black,
                  size: 18,
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reusable animated reaction pill (like / dislike / comment count)
// ─────────────────────────────────────────────────────────────────────────────
class _ReactionButton extends StatefulWidget {
  final bool active;
  final Color activeColor;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ReactionButton({
    required this.active,
    required this.activeColor,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<_ReactionButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _scale = 0.92),
      onTapUp: (_) => setState(() => _scale = 1.0),
      onTapCancel: () => setState(() => _scale = 1.0),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8.5),
          decoration: BoxDecoration(
            color: widget.active
                ? widget.activeColor.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: widget.active 
                  ? widget.activeColor.withValues(alpha: 0.55) 
                  : Colors.white.withValues(alpha: 0.07),
              width: 1.0,
            ),
            boxShadow: [
              if (widget.active)
                BoxShadow(
                  color: widget.activeColor.withValues(alpha: 0.35),
                  blurRadius: 10,
                  spreadRadius: 0.5,
                ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.icon,
                  key: ValueKey(widget.active),
                  color: widget.active ? widget.activeColor : Colors.white60,
                  size: 16.5,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: GoogleFonts.outfit(
                  color: widget.active ? Colors.white : Colors.white60,
                  fontSize: 12.5,
                  fontWeight: widget.active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}