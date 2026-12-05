import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';
import 'package:flutter_application_1/widgets/feed_video_player.dart';
import 'package:flutter_application_1/core/constants.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_application_1/core/user_activity_notifier.dart';

/// Twitter/X-style social feed card with fully interactive state.
class SocialFeedCard extends StatefulWidget {
  final String postId;
  final String userName;
  final String userHandle;
  final String userAvatar;
  final String timeAgo;
  final String? text;
  final List<String> images;
  final String? videoUrl;
  final String? thumbnailUrl;
  final int likes;
  final int comments;
  final int reposts;
  final bool isVerified;
  final List<dynamic> commentsList;
  final List<String> likedBy;
  final List<String> bookmarkedBy;
  final Function(int newLikeCount, bool isLiked)? onLikeChanged;
  final Function(int newRepostCount, bool isReposted)? onRepostChanged;
  final Function(bool isBookmarked)? onBookmarkChanged;
  final VoidCallback? onDelete;
  final bool isCommentView;
  final String localHandle;
  final bool initialIsFollowing;

  const SocialFeedCard({
    super.key,
    required this.postId,
    required this.userName,
    required this.userHandle,
    required this.userAvatar,
    required this.timeAgo,
    this.text,
    this.images = const [],
    this.videoUrl,
    this.thumbnailUrl,
    this.likes = 0,
    this.comments = 0,
    this.reposts = 0,
    this.isVerified = false,
    this.commentsList = const [],
    this.likedBy = const [],
    this.bookmarkedBy = const [],
    this.onLikeChanged,
    this.onRepostChanged,
    this.onBookmarkChanged,
    this.onDelete,
    this.isCommentView = false,
    this.localHandle = '@cineuser',
    this.initialIsFollowing = false,
  });

  @override
  State<SocialFeedCard> createState() => _SocialFeedCardState();
}

class _SocialFeedCardState extends State<SocialFeedCard>
    with TickerProviderStateMixin {
  late int _likeCount;
  late int _repostCount;
  late int _commentCount;
  bool _isLiked = false;
  bool _isReposted = false;
  bool _isBookmarked = false;
  bool _isPostingComment = false;
  bool _isFollowing = false;
  bool _isLoadingFollow = false;
  late List<dynamic> _localCommentsList;
  String _localHandle = '@cineuser';
  late String _currentTimeAgo;

  // Heart animation
  late AnimationController _heartController;
  late Animation<double> _heartScale;

  @override
  void initState() {
    super.initState();
    // Use the handle passed from the parent — no async read needed
    _localHandle = widget.localHandle;
    _likeCount = widget.likes;
    _repostCount = widget.reposts;
    _commentCount = widget.comments;
    _localCommentsList = List.from(widget.commentsList);
    _isLiked = widget.likedBy.contains(_localHandle);
    _isBookmarked = widget.bookmarkedBy.contains(_localHandle);
    _isFollowing = widget.userHandle != _localHandle
        ? widget.initialIsFollowing
        : false;
    _currentTimeAgo = TimeUtility.getTimeAgo(widget.timeAgo);

    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _heartScale = Tween<double>(begin: 1.0, end: 1.4).animate(
      CurvedAnimation(parent: _heartController, curve: Curves.elasticOut),
    );
    _heartController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _heartController.reverse();
      }
    });
  }

  @override
  void dispose() {
    _heartController.dispose();
    super.dispose();
  }

  Future<void> _onFollow() async {
    if (_isLoadingFollow) return;

    // Optimistic update
    final prevState = _isFollowing;
    setState(() {
      _isLoadingFollow = true;
      _isFollowing = !_isFollowing;
    });

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/users/${widget.userHandle}/follow'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userHandle': _localHandle}),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          // Backend always returns 'isFollowing' (confirmed from API)
          setState(() => _isFollowing = data['isFollowing'] ?? !prevState);
        }
      } else {
        // Revert on non-200
        if (mounted) setState(() => _isFollowing = prevState);
      }
    } catch (e) {
      debugPrint('Follow error: $e');
      if (mounted) {
        setState(() => _isFollowing = prevState);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not update follow. Try again.',
              style: GoogleFonts.outfit(),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingFollow = false);
    }
  }

  @override
  void didUpdateWidget(covariant SocialFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.timeAgo != oldWidget.timeAgo) {
      _currentTimeAgo = TimeUtility.getTimeAgo(widget.timeAgo);
    }
    // Sync state if props change (e.g. parent refreshes or updates list)
    if (widget.likes != oldWidget.likes) {
      _likeCount = widget.likes;
    }
    if (widget.likedBy != oldWidget.likedBy) {
      _isLiked = widget.likedBy.contains(_localHandle);
    }
    if (widget.bookmarkedBy != oldWidget.bookmarkedBy) {
      _isBookmarked = widget.bookmarkedBy.contains(_localHandle);
    }
    if (widget.comments != oldWidget.comments) {
      _commentCount = widget.comments;
    }
    if (widget.commentsList != oldWidget.commentsList) {
      _localCommentsList = List.from(widget.commentsList);
    }
  }

  Future<void> _onLike() async {
    // Optimistic UI update
    setState(() {
      _isLiked = !_isLiked;
      _likeCount += _isLiked ? 1 : -1;
    });
    if (_isLiked) _heartController.forward();

    try {
      final response = await http
          .post(
            Uri.parse('${AppConstants.posts}/${widget.postId}/like'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userHandle': _localHandle}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _likeCount = data['likes'];
            _isLiked = data['isLiked'] ?? _isLiked;
          });
        }

        // Notify parent so state is preserved during scrolling/recycling
        if (widget.onLikeChanged != null) {
          widget.onLikeChanged!(_likeCount, _isLiked);
        }
        // Notify profile screen to refresh liked posts tab
        UserActivityNotifier.instance.notifyChanged();
      }
    } catch (e) {
      debugPrint('Like error: $e');
      if (mounted) {
        setState(() {
          _likeCount -= _isLiked ? 1 : -1;
          _isLiked = !_isLiked;
        });
      }
    }
  }

  Future<void> _onRepost() async {
    // Optimistic UI update
    setState(() {
      _isReposted = !_isReposted;
      _repostCount += _isReposted ? 1 : -1;
    });

    if (_isReposted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reposted to your feed',
            style: GoogleFonts.outfit(color: Colors.white),
          ),
          backgroundColor: const Color(
            0xFF00BA7C,
          ).withValues(alpha: 0.9), // Green color matching the repost icon
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.only(bottom: 70, left: 16, right: 16),
          duration: const Duration(milliseconds: 1500),
        ),
      );
    }

    try {
      final response = await http
          .post(
            Uri.parse('${AppConstants.posts}/${widget.postId}/repost'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userHandle': _localHandle}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _repostCount = data['reposts'];
            _isReposted = data['isReposted'] ?? _isReposted;
          });
        }

        if (widget.onRepostChanged != null) {
          widget.onRepostChanged!(_repostCount, _isReposted);
        }
        // Notify profile screen to refresh reposts tab
        UserActivityNotifier.instance.notifyChanged();
      }
    } catch (e) {
      debugPrint('Repost error: $e');
      if (mounted) {
        setState(() {
          _repostCount -= _isReposted ? 1 : -1;
          _isReposted = !_isReposted;
        });
      }
    }
  }

  Future<void> _onBookmark() async {
    setState(() {
      _isBookmarked = !_isBookmarked;
    });

    if (_isBookmarked) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added to your Bookmarks',
            style: GoogleFonts.outfit(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.8),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.only(bottom: 70, left: 16, right: 16),
          duration: const Duration(milliseconds: 1500),
        ),
      );
    }

    if (widget.onBookmarkChanged != null) {
      widget.onBookmarkChanged!(_isBookmarked);
    }

    try {
      final response = await http
          .post(
            Uri.parse('${AppConstants.posts}/${widget.postId}/bookmark'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'userHandle': _localHandle}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _isBookmarked = data['isBookmarked'] ?? _isBookmarked;
          });
        }
        if (widget.onBookmarkChanged != null) {
          widget.onBookmarkChanged!(_isBookmarked);
        }
        // Notify profile screen to refresh bookmarks tab
        UserActivityNotifier.instance.notifyChanged();
      }
    } catch (e) {
      debugPrint('Bookmark error: $e');
      if (mounted) {
        setState(() {
          _isBookmarked = !_isBookmarked;
        });
        if (widget.onBookmarkChanged != null) {
          widget.onBookmarkChanged!(_isBookmarked);
        }
      }
    }
  }

  void _onComment() {
    final controller = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F121E).withValues(alpha: 0.95),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                      border: Border(
                        top: BorderSide(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                          width: 1.2,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Drag handle
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey[700],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Comments',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Divider(color: Colors.white10),
                        Expanded(
                          child: _localCommentsList.isEmpty
                              ? Center(
                                  child: Text(
                                    'No comments yet. Start the conversation!',
                                    style: GoogleFonts.outfit(
                                      color: Colors.grey,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: _localCommentsList.length,
                                  itemBuilder: (context, index) {
                                    final comment = _localCommentsList[index];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 16,
                                            backgroundImage:
                                                CacheUtility.getAvatarProvider(
                                                  comment['userAvatar'] ??
                                                      widget.userAvatar,
                                                ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  comment['userName'] ?? 'User',
                                                  style: GoogleFonts.outfit(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  comment['text'] ?? '',
                                                  style: GoogleFonts.outfit(
                                                    color: Colors.white70,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                        const Divider(color: Colors.white10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: TextField(
                                  controller: controller,
                                  maxLines: 4,
                                  minLines: 1,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Post your reply',
                                    hintStyle: GoogleFonts.outfit(
                                      color: Colors.grey,
                                      fontSize: 15,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            _isPostingComment
                                ? const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF00F0FF),
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    onPressed: () async {
                                      if (controller.text.trim().isEmpty) {
                                        return;
                                      }

                                      setModalState(() {
                                        _isPostingComment = true;
                                      });

                                      final messenger = ScaffoldMessenger.of(
                                        context,
                                      );
                                      try {
                                        final response = await http
                                            .post(
                                              Uri.parse(
                                                '${AppConstants.posts}/${widget.postId}/comments',
                                              ),
                                              headers: {
                                                'Content-Type':
                                                    'application/json',
                                              },
                                              body: json.encode({
                                                'userHandle': _localHandle,
                                                'userName':
                                                    await CacheUtility.getProfileValue(
                                                      'name',
                                                    ) ??
                                                    _localHandle,
                                                'userAvatar':
                                                    await CacheUtility.getProfileValue(
                                                      'avatar',
                                                    ) ??
                                                    '',
                                                'text': controller.text.trim(),
                                              }),
                                            )
                                            .timeout(
                                              const Duration(seconds: 6),
                                            );
                                        if (response.statusCode == 200) {
                                          final updatedComments = json.decode(
                                            response.body,
                                          );
                                          if (mounted) {
                                            setState(() {
                                              _localCommentsList =
                                                  updatedComments;
                                              _commentCount =
                                                  updatedComments.length;
                                              _isPostingComment = false;
                                            });
                                          }
                                          setModalState(() {
                                            _localCommentsList =
                                                updatedComments;
                                            _isPostingComment = false;
                                          });
                                          controller.clear();
                                          // Notify profile screen to refresh comments tab
                                          UserActivityNotifier.instance.notifyChanged();
                                        } else {
                                          throw Exception(
                                            'Failed to post comment',
                                          );
                                        }
                                      } catch (e) {
                                        setModalState(() {
                                          _isPostingComment = false;
                                        });
                                        if (mounted) {
                                          setState(() {
                                            _isPostingComment = false;
                                          });
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Failed to post reply.',
                                                style: GoogleFonts.outfit(),
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    icon: const Icon(Icons.send),
                                    color: const Color(0xFF00F0FF),
                                  ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: widget.isVerified
              ? const Color(0xFF00F0FF).withValues(alpha: 0.45)
              : const Color(0xFFB06EFF).withValues(alpha: 0.25),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.isVerified
                ? const Color(0xFF00F0FF).withValues(alpha: 0.15)
                : const Color(0xFF7B2FFF).withValues(alpha: 0.10),
            blurRadius: 26,
            spreadRadius: -2,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.60),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF14182E).withValues(alpha: 0.92),
                  const Color(0xFF070914).withValues(alpha: 0.96),
                ],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Glowing Tri-Tone Left Accent Stripe
                Container(
                  width: 5,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(22),
                      bottomLeft: Radius.circular(22),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF00F0FF),
                        Color(0xFFB06EFF),
                        Color(0xFFFF0055),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                // Content Body
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 15, 15, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        _buildHeader(),
                        // Post text
                        if (widget.text != null && widget.text!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _buildRichText(widget.text!),
                        ],
                        // Media
                        if (!widget.isCommentView) ...[
                          if (widget.videoUrl != null &&
                              widget.videoUrl!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: FeedVideoPlayer(
                                  videoUrl: widget.videoUrl!,
                                  thumbnailUrl: widget.thumbnailUrl,
                                ),
                              ),
                            ),
                          ] else if (widget.images.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: _buildImageGrid(),
                              ),
                            ),
                          ],
                        ],
                        // Glass Action bar
                        const SizedBox(height: 14),
                        _buildActionBar(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Avatar with optional neon verified ring
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfileScreen(
                userHandle: widget.userHandle,
                initialName: widget.userName,
                initialAvatar: widget.userAvatar,
              ),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: widget.isVerified
                  ? const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFFFF007F)],
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                    ),
              boxShadow: [
                BoxShadow(
                  color:
                      (widget.isVerified
                              ? const Color(0xFF00F0FF)
                              : const Color(0xFF7B2FFF))
                          .withValues(alpha: 0.4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 20,
              backgroundImage: CacheUtility.getAvatarProvider(
                widget.userAvatar,
              ),
              backgroundColor: Colors.grey[900],
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Name + handle + time
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProfileScreen(
                  userHandle: widget.userHandle,
                  initialName: widget.userName,
                  initialAvatar: widget.userAvatar,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.userName,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                    if (widget.isVerified) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF00F0FF), Color(0xFFB06EFF)],
                          ),
                        ),
                        child: const Icon(
                          Icons.verified,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  '${widget.userHandle}  ·  $_currentTimeAgo',
                  style: GoogleFonts.outfit(
                    color: Colors.white38,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),

        // Follow button (for other users)
        if (widget.userHandle != _localHandle) ...[
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _onFollow,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _isFollowing
                    ? Colors.transparent
                    : const Color(0xFF00F0FF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isFollowing
                      ? Colors.white24
                      : const Color(0xFF00F0FF).withValues(alpha: 0.8),
                  width: 1,
                ),
              ),
              child: _isLoadingFollow
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        color: Color(0xFF00F0FF),
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      _isFollowing ? 'Following' : 'Follow',
                      style: GoogleFonts.outfit(
                        color: _isFollowing
                            ? Colors.white38
                            : const Color(0xFF00F0FF),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
            ),
          ),
        ],

        const SizedBox(width: 4),
        if (widget.userHandle == _localHandle)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, color: Colors.white30, size: 18),
            onSelected: (value) {
              if (value == 'delete' && widget.onDelete != null) {
                widget.onDelete!();
              }
            },
            color: const Color(0xFF16181C),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Delete',
                      style: GoogleFonts.outfit(color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
          )
        else
          const Icon(Icons.more_horiz, color: Colors.white24, size: 18),
      ],
    );
  }

  /// Highlights #hashtags and @mentions in cyan.
  Widget _buildRichText(String text) {
    final spans = <TextSpan>[];
    final regex = RegExp(r'(#\w+|@\w+)');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(color: Color(0xFF00F0FF)),
        ),
      );
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 15,
          height: 1.35,
        ),
        children: spans,
      ),
    );
  }

  Widget _buildImageGrid() {
    if (widget.images.length == 1) {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenImageViewer(imageUrl: widget.images[0]),
            ),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CachedNetworkImage(
            imageUrl: widget.images[0],
            fit: BoxFit.contain,
            width: double.infinity,
            placeholder: (context, url) => Container(
              height: 200,
              color: const Color(0xFF0F1117),
              child: const Center(
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF00F0FF),
                    ),
                  ),
                ),
              ),
            ),
            errorWidget: (c, u, e) => Container(
              height: 200, // Keep an error fallback height
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Icon(
                  Icons.broken_image,
                  color: Colors.white24,
                  size: 36,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
        ),
        itemCount: widget.images.length > 4 ? 4 : widget.images.length,
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      FullScreenImageViewer(imageUrl: widget.images[index]),
                ),
              );
            },
            child: CachedNetworkImage(
              imageUrl: widget.images[index],
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                color: const Color(0xFF0F1117),
                child: const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF00F0FF),
                      ),
                    ),
                  ),
                ),
              ),
              errorWidget: (c, u, e) => Container(
                color: Colors.grey[900],
                child: const Center(
                  child: Icon(
                    Icons.broken_image,
                    color: Colors.white24,
                    size: 24,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1222).withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Comments
          _actionPill(
            icon: Icons.chat_bubble_outline_rounded,
            count: _commentCount,
            activeColor: const Color(0xFF00F0FF),
            isActive: false,
            onTap: _onComment,
          ),

          // Reposts
          _actionPill(
            icon: _isReposted ? Icons.repeat_on_rounded : Icons.repeat_rounded,
            count: _repostCount,
            activeColor: const Color(0xFF00FF9D),
            isActive: _isReposted,
            onTap: _onRepost,
          ),

          // Likes
          ScaleTransition(
            scale: _heartScale,
            child: _actionPill(
              icon: _isLiked
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              count: _likeCount,
              activeColor: const Color(0xFFFF0055),
              isActive: _isLiked,
              onTap: _onLike,
            ),
          ),

          // Bookmark & Share group
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionIconPill(
                icon: _isBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                activeColor: const Color(0xFFFFD700),
                isActive: _isBookmarked,
                onTap: _onBookmark,
              ),
              const SizedBox(width: 4),
              _actionIconPill(
                icon: Icons.ios_share_rounded,
                activeColor: const Color(0xFFB06EFF),
                isActive: false,
                onTap: () {
                  final String shareText =
                      'Check out this post by ${widget.userName} (@${widget.userHandle}) on CineSocial!\n\n${widget.text ?? ''}\n\n$baseUrl/post/${widget.postId}';
                  SharePlus.instance.share(ShareParams(text: shareText));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionPill({
    required IconData icon,
    required int count,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? activeColor.withValues(alpha: 0.20)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isActive
                ? activeColor.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.06),
            width: 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.35),
                    blurRadius: 12,
                    spreadRadius: -2,
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive
                  ? activeColor
                  : Colors.white.withValues(alpha: 0.60),
              size: 15,
            ),
            const SizedBox(width: 5),
            Text(
              _formatCount(count),
              style: GoogleFonts.outfit(
                color: isActive
                    ? activeColor
                    : Colors.white.withValues(alpha: 0.60),
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionIconPill({
    required IconData icon,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive
              ? activeColor.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.04),
          border: Border.all(
            color: isActive
                ? activeColor.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.06),
            width: 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.3),
                    blurRadius: 10,
                  ),
                ]
              : [],
        ),
        child: Icon(
          icon,
          color: isActive ? activeColor : Colors.white.withValues(alpha: 0.6),
          size: 15,
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

class FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;
  const FullScreenImageViewer({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: Center(
        child: InteractiveViewer(
          minScale: 0.1,
          maxScale: 4.0,
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            placeholder: (context, url) => const Center(
              child: SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                ),
              ),
            ),
            errorWidget: (c, u, e) =>
                const Icon(Icons.broken_image, color: Colors.white54, size: 60),
          ),
        ),
      ),
    );
  }
}
