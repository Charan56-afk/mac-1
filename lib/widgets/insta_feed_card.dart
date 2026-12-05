import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/features/profile/profile_screen.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/widgets/feed_video_player.dart';
import 'package:flutter_application_1/widgets/social_feed_card.dart' show FullScreenImageViewer;
import 'package:flutter_application_1/core/constants.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/core/user_activity_notifier.dart';

/// Instagram-style social feed card with fully interactive state.
class InstaFeedCard extends StatefulWidget {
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
  final VoidCallback? onDelete;
  final bool isCommentView;
  final String localHandle;
  final bool initialIsFollowing;

  const InstaFeedCard({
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
    this.onDelete,
    this.isCommentView = false,
    this.localHandle = '@cineuser',
    this.initialIsFollowing = false,
  });

  @override
  State<InstaFeedCard> createState() => _InstaFeedCardState();
}

class _InstaFeedCardState extends State<InstaFeedCard>
    with TickerProviderStateMixin {
  late int _likeCount;
  late int _commentCount;
  bool _isLiked = false;
  bool _isReposted = false;
  bool _isBookmarked = false;
  bool _isPostingComment = false;
  bool _isFollowing = false;
  bool _isLoadingFollow = false;
  late int _repostCount;
  late List<dynamic> _localCommentsList;
  String _localHandle = '@cineuser';
  late String _currentTimeAgo;

  // Heart animation
  late AnimationController _heartController;
  late Animation<double> _heartScale;

  @override
  void initState() {
    super.initState();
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

  @override
  void didUpdateWidget(covariant InstaFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.timeAgo != oldWidget.timeAgo) {
      _currentTimeAgo = TimeUtility.getTimeAgo(widget.timeAgo);
    }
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

  Future<void> _onFollow() async {
    if (_isLoadingFollow) return;
    setState(() => _isLoadingFollow = true);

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
          setState(() {
            _isFollowing = data['isFollowing'] ?? !_isFollowing;
            _isLoadingFollow = false;
          });
        }
      } else {
        throw Exception('Failed to follow');
      }
    } catch (e) {
      debugPrint('Follow error: $e');
      if (mounted) setState(() => _isLoadingFollow = false);
    }
  }

  Future<void> _onRepost() async {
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
          backgroundColor: const Color(0xFF00BA7C).withValues(alpha: 0.9),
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
    setState(() => _isBookmarked = !_isBookmarked);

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
        if (mounted) setState(() => _isBookmarked = data['isBookmarked'] ?? _isBookmarked);
        // Notify profile screen to refresh bookmarks tab
        UserActivityNotifier.instance.notifyChanged();
      }
    } catch (e) {
      debugPrint('Bookmark error: $e');
      if (mounted) setState(() => _isBookmarked = !_isBookmarked);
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
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Comments',
                      style: GoogleFonts.inter(
                        color: Theme.of(context).textTheme.titleLarge?.color,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Divider(color: Theme.of(context).dividerTheme.color),
                    Expanded(
                      child: _localCommentsList.isEmpty
                          ? Center(
                              child: Text(
                                'No comments yet.',
                                style: GoogleFonts.inter(color: Colors.grey),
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
                                            RichText(
                                              text: TextSpan(
                                                children: [
                                                  TextSpan(
                                                    text:
                                                        comment['userName'] ??
                                                        'User',
                                                    style: GoogleFonts.inter(
                                                      color: Theme.of(context)
                                                          .textTheme
                                                          .bodyLarge
                                                          ?.color,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  TextSpan(
                                                    text:
                                                        '  ${comment['text'] ?? ''}',
                                                    style: GoogleFonts.inter(
                                                      color: Theme.of(context)
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.color,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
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
                    Divider(color: Theme.of(context).dividerTheme.color),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[800]
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: TextField(
                              controller: controller,
                              maxLines: 4,
                              minLines: 1,
                              style: GoogleFonts.inter(
                                color: Theme.of(
                                  context,
                                ).textTheme.bodyLarge?.color,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Add a comment...',
                                hintStyle: GoogleFonts.inter(
                                  color: Colors.grey,
                                  fontSize: 14,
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
                                    color: Colors.blue,
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : IconButton(
                                onPressed: () async {
                                  if (controller.text.trim().isEmpty) return;
                                  setModalState(() => _isPostingComment = true);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    final name =
                                        await CacheUtility.getProfileValue(
                                          'name',
                                        );
                                    final handle =
                                        await CacheUtility.getProfileValue(
                                          'handle',
                                        );
                                    final avatar =
                                        await CacheUtility.getProfileValue(
                                          'avatar',
                                        );

                                    final response = await http
                                        .post(
                                          Uri.parse(
                                            '${AppConstants.posts}/${widget.postId}/comments',
                                          ),
                                          headers: {
                                            'Content-Type': 'application/json',
                                          },
                                          body: json.encode({
                                            'userName':
                                                (name != null &&
                                                    name.isNotEmpty)
                                                ? name
                                                : 'CineUser',
                                            'userHandle':
                                                (handle != null &&
                                                    handle.isNotEmpty)
                                                ? handle
                                                : '@cineuser',
                                            'userAvatar':
                                                (avatar != null &&
                                                    avatar.isNotEmpty)
                                                ? avatar
                                                : 'https://i.pravatar.cc/150?img=12',
                                            'text': controller.text.trim(),
                                          }),
                                        )
                                        .timeout(const Duration(seconds: 6));

                                    if (response.statusCode == 200) {
                                      final updatedComments = json.decode(
                                        response.body,
                                      );
                                      if (mounted) {
                                        setState(() {
                                          _localCommentsList = updatedComments;
                                          _commentCount =
                                              updatedComments.length;
                                          _isPostingComment = false;
                                        });
                                      }
                                      setModalState(() {
                                        _localCommentsList = updatedComments;
                                        _isPostingComment = false;
                                      });
                                      controller.clear();
                                      // Notify profile screen to refresh comments tab
                                      UserActivityNotifier.instance.notifyChanged();
                                    } else {
                                      throw Exception(
                                        'Failed: ${response.statusCode}',
                                      );
                                    }
                                  } catch (e) {
                                    debugPrint('Comment error: $e');
                                    setModalState(
                                      () => _isPostingComment = false,
                                    );
                                    if (mounted) {
                                      setState(() => _isPostingComment = false);
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Failed to post comment.',
                                            style: GoogleFonts.outfit(),
                                          ),
                                          backgroundColor: Colors.redAccent,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.send),
                                color: Colors.blue,
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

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
          style: const TextStyle(
            color: Color(0xFF00F0FF),
            fontWeight: FontWeight.w600,
          ),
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
          color: Colors.white.withValues(alpha: 0.95),
          fontSize: 15,
          height: 1.4,
        ),
        children: spans,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ── CINEMATIC GRADIENT PALETTE ──
    const List<Color> avatarRing = [
      Color(0xFF7B2FFF),
      Color(0xFF00C3FF),
      Color(0xFFFF3CAC),
    ];
    const Color accentBlue = Color(0xFF4FC3F7);
    const Color accentPurple = Color(0xFF9D4EDD);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentPurple.withValues(alpha: 0.15),
            blurRadius: 28,
            spreadRadius: -4,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF141726).withValues(alpha: 0.88),
                  const Color(0xFF0A0C16).withValues(alpha: 0.94),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── HEADER ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
            child: Row(
              children: [
                // Avatar with rainbow sweep gradient ring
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
                      gradient: const SweepGradient(colors: avatarRing),
                      boxShadow: [
                        BoxShadow(
                          color: accentBlue.withValues(alpha: 0.35),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Color(0xFF0D0D1A),
                        shape: BoxShape.circle,
                      ),
                      child: CircleAvatar(
                        radius: 21,
                        backgroundImage: CacheUtility.getAvatarProvider(
                          widget.userAvatar,
                        ),
                        backgroundColor: const Color(0xFF1A1A2E),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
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
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      widget.userName,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        letterSpacing: 0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (widget.isVerified)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(
                                        Icons.verified_rounded,
                                        color: Color(0xFF4FC3F7),
                                        size: 15,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.userHandle}  ·  $_currentTimeAgo',
                                style: GoogleFonts.outfit(
                                  color: Colors.white38,
                                  fontSize: 12,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.userHandle != _localHandle) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _isLoadingFollow ? null : _onFollow,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: _isFollowing
                                  ? null
                                  : const LinearGradient(
                                      colors: [
                                        Color(0xFF7B2FFF),
                                        Color(0xFF00C3FF),
                                      ],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                              border: _isFollowing
                                  ? Border.all(color: Colors.white24, width: 1)
                                  : null,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: _isLoadingFollow
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _isFollowing ? 'Following' : 'Follow',
                                    style: GoogleFonts.outfit(
                                      color: _isFollowing
                                          ? Colors.white38
                                          : Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.userHandle == _localHandle)
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_horiz,
                      color: Colors.white30,
                      size: 22,
                    ),
                    onSelected: (value) {
                      if (value == 'delete' && widget.onDelete != null) {
                        widget.onDelete!();
                      }
                    },
                    color: const Color(0xFF111228),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFFF4757),
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Delete Post',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFFF4757),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  const Icon(Icons.more_horiz, color: Colors.white24, size: 22),
              ],
            ),
          ),

          // ── CAPTION ──
          if (widget.text != null && widget.text!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _buildRichText(widget.text!),
            ),

          // ── MEDIA ──
          if (!widget.isCommentView) ...[
            if (widget.videoUrl != null && widget.videoUrl!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: FeedVideoPlayer(
                    videoUrl: widget.videoUrl!,
                    thumbnailUrl: widget.thumbnailUrl,
                  ),
                ),
              )
            else if (widget.images.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _buildImageGrid(),
                ),
              ),
          ],

          if (!widget.isCommentView &&
              (widget.videoUrl != null || widget.images.isNotEmpty))
            const SizedBox(height: 10),

          // ── DIVIDER ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Divider(
              color: Colors.white.withValues(alpha: 0.05),
              height: 1,
            ),
          ),

          // ── ACTIONS BAR ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _ActionButton(
                      icon: _isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _isLiked
                          ? const Color(0xFFFF4757)
                          : Colors.white54,
                      count: _likeCount,
                      glowColor: _isLiked ? const Color(0xFFFF4757) : null,
                      scaleAnimation: _heartScale,
                      onTap: _onLike,
                    ),
                    const SizedBox(width: 4),
                    _ActionButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      color: Colors.white54,
                      count: _commentCount,
                      onTap: _onComment,
                    ),
                    const SizedBox(width: 4),
                    _ActionButton(
                      icon: Icons.near_me_outlined,
                      color: Colors.white54,
                      onTap: () {
                        CineShareSheet.show(
                          context,
                          sharedItem: {
                            'itemType': 'post',
                            'itemId': widget.postId,
                            'title': widget.text ?? 'Post by ${widget.userName}',
                            'image': widget.images.isNotEmpty ? widget.images[0] : null,
                            'subtitle': 'Shared by ${widget.userName}',
                          },
                        );
                      },
                    ),
                  ],
                ),
                Row(
                  children: [
                    _ActionButton(
                      icon: _isReposted
                          ? Icons.repeat_on_rounded
                          : Icons.repeat_rounded,
                      color: _isReposted
                          ? const Color(0xFF00E676)
                          : Colors.white54,
                      count: _repostCount > 0 ? _repostCount : null,
                      glowColor: _isReposted ? const Color(0xFF00E676) : null,
                      onTap: _onRepost,
                    ),
                    const SizedBox(width: 4),
                    _ActionButton(
                      icon: _isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: _isBookmarked
                          ? const Color(0xFF9D4EDD)
                          : Colors.white54,
                      glowColor: _isBookmarked ? const Color(0xFF9D4EDD) : null,
                      onTap: _onBookmark,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
                ],
              ),
            ),
          ),
        ),
      );
  }

  Widget _buildImageGrid() {
    if (widget.images.length == 1) {
      return GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FullScreenImageViewer(imageUrl: widget.images[0]),
          ),
        ),
        child: CachedNetworkImage(
          imageUrl: widget.images[0],
          fit: BoxFit.cover,
          width: double.infinity,
          placeholder: (context, url) => Container(
            height: 300,
            color: const Color(0xFF0D0D1A),
            child: const Center(
              child: SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00C3FF)),
                ),
              ),
            ),
          ),
          errorWidget: (c, u, e) => Container(
            height: 300,
            color: const Color(0xFF111228),
            child: const Center(
              child: Icon(Icons.broken_image, color: Colors.white24, size: 36),
            ),
          ),
        ),
      );
    }

    return GridView.builder(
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
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  FullScreenImageViewer(imageUrl: widget.images[index]),
            ),
          ),
          child: CachedNetworkImage(
            imageUrl: widget.images[index],
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(
              color: const Color(0xFF0D0D1A),
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF00C3FF),
                    ),
                  ),
                ),
              ),
            ),
            errorWidget: (c, u, e) => Container(
              color: const Color(0xFF111228),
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
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
/// Compact action button: icon + optional inline count + optional neon glow.
// ─────────────────────────────────────────────────────────────────────────────
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int? count;
  final Color? glowColor;
  final Animation<double>? scaleAnimation;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.count,
    this.glowColor,
    this.scaleAnimation,
  });

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }

  @override
  Widget build(BuildContext context) {
    Widget iconWidget = Icon(icon, color: color, size: 23);

    if (scaleAnimation != null) {
      iconWidget = ScaleTransition(scale: scaleAnimation!, child: iconWidget);
    }

    if (glowColor != null) {
      iconWidget = DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: glowColor!.withValues(alpha: 0.45),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: iconWidget,
      );
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            if (count != null && count! > 0) ...[
              const SizedBox(width: 5),
              Text(
                _fmt(count!),
                style: GoogleFonts.outfit(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
