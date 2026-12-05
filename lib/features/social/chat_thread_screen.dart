import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_application_1/services/messaging_service.dart';
import 'package:flutter_application_1/services/firebase_chat_service.dart';
import 'package:flutter_application_1/features/movies/movie_details_screen.dart';
import 'package:flutter_application_1/features/social/buzz_details_screen.dart';
import 'package:flutter_application_1/widgets/paper_plane_motion_icon.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/widgets/full_screen_media_viewer.dart';
import 'package:flutter_application_1/widgets/cine_profile_avatar.dart';


class ChatThreadScreen extends StatefulWidget {
  final String currentUserId;
  final String recipientId;
  final String recipientName;
  final String recipientAvatar;
  final bool isVerified;

  const ChatThreadScreen({
    super.key,
    required this.currentUserId,
    required this.recipientId,
    required this.recipientName,
    required this.recipientAvatar,
    this.isVerified = false,
  });

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> with TickerProviderStateMixin {
  final MessagingService _messagingService = MessagingService();
  final FirebaseChatService _fbChat = FirebaseChatService();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isRecipientTyping = false;
  bool _isRecipientOnline = false;
  String _conversationStatus = 'accepted'; // 'accepted', 'pending', 'declined'
  XFile? _attachedMedia;
  String? _attachedMediaType; // 'image' or 'video'

  // Firestore conversation ID (set after getOrCreate)
  String? _convId;

  // Firestore stream subscriptions
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSub;
  StreamSubscription<Map<String, bool>>? _typingSub;
  StreamSubscription<Map<String, bool>>? _onlineSub;

  Timer? _typingTimer;       // CineSocial bot auto-reply timer
  Timer? _typingEmitTimer;   // Debounce timer for emitting our own typing status
  bool _isEmittingTyping = false; // Tracks whether we're currently "typing" on server

  // Swipe-to-reply context
  Map<String, dynamic>? _replyToMessage;

  // Quick reply chips — hide after first message is sent
  bool _quickRepliesVisible = true;
  final List<String> _quickReplyChips = [
    'Recommend a Movie',
    'Rate Kalki 2898 AD',
    'Trending Now',
    'Say Hello!',
  ];

  // Local map to track emoji reactions per message ID (synced from Firestore)
  final Map<String, List<String>> _reactions = {};

  // AnimationController for the 3-dot typing indicator
  late AnimationController _dotAnimController;

  @override
  void initState() {
    super.initState();
    _dotAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    _textController.addListener(_onTextChanged);
    _initFirestoreChat();
  }

  @override
  void dispose() {
    _messagesSub?.cancel();
    _typingSub?.cancel();
    _onlineSub?.cancel();
    _typingTimer?.cancel();
    _typingEmitTimer?.cancel();
    _dotAnimController.dispose();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    // Clear typing on Firestore when leaving
    if (_isEmittingTyping && _convId != null) {
      _fbChat.setTyping(
        convId: _convId!,
        userId: widget.currentUserId,
        isTyping: false,
      );
    }
    // Mark user offline
    _fbChat.setOnline(widget.currentUserId, false);
    super.dispose();
  }

  // ── Firestore Initialiser ────────────────────────────────────────────────
  Future<void> _initFirestoreChat() async {
    // Ensure Firebase Anonymous Auth first — required by Firestore security rules
    await _fbChat.ensureSignedIn();

    // Seed CineSocial Official if needed
    if (widget.recipientId == 'cinesocial_official' ||
        widget.recipientName.contains('CineSocial')) {
      await _fbChat.seedCineSocialOfficialIfNeeded(widget.currentUserId);
    }

    // Ensure conversation doc exists
    final convId = await _fbChat.getOrCreateConversation(
      widget.currentUserId,
      widget.recipientId,
    );
    _convId = convId;

    // Mark user as online
    await _fbChat.setOnline(widget.currentUserId, true);
    // Mark incoming messages delivered
    await _fbChat.markDelivered(convId: convId, otherUserId: widget.recipientId);

    if (!mounted) return;

    // ── Messages stream ──
    _messagesSub = _fbChat.messagesStream(convId).listen((msgs) {
      if (!mounted) return;
      final int oldLen = _messages.length;
      // Build reactions map from Firestore message data
      for (final m in msgs) {
        final reacts = m['reactions'] as Map? ?? {};
        _reactions[m['_id'] ?? ''] = reacts.values.cast<String>().toList();
      }
      // Filter deleted messages for display
      final visible = msgs
          .where((m) => m['isDeleted'] != true)
          .toList();
      setState(() {
        _messages = visible;
        _isLoading = false;
      });
      if (visible.length > oldLen && oldLen > 0) {
        _scrollToBottom();
        HapticFeedback.selectionClick();
      }
      if (oldLen == 0 && visible.isNotEmpty) {
        _scrollToBottom();
      }
      // Auto mark seen
      _fbChat.markSeen(
        convId: convId,
        currentUserId: widget.currentUserId,
        otherUserId: widget.recipientId,
      );
    });

    // ── Typing stream ──
    _typingSub = _fbChat.typingStream(convId).listen((typingMap) {
      if (!mounted) return;
      final bool recipientTyping =
          typingMap[widget.recipientId] == true;
      // Only override if NOT in a local bot-reply window
      if (!(_typingTimer?.isActive ?? false)) {
        setState(() => _isRecipientTyping = recipientTyping);
      }
    });

    // ── Online/Presence stream ──
    _onlineSub = _fbChat.onlineStream(convId).listen((onlineMap) {
      if (!mounted) return;
      setState(() {
        _isRecipientOnline = onlineMap[widget.recipientId] == true;
      });
    });
  }

  // ── Typing emit via Firestore ─────────────────────────────────────────────
  void _onTextChanged() {
    if (_convId == null) return;
    final hasText = _textController.text.trim().isNotEmpty;
    if (hasText && !_isEmittingTyping) {
      _isEmittingTyping = true;
      _fbChat.setTyping(
        convId: _convId!,
        userId: widget.currentUserId,
        isTyping: true,
      );
    }
    // Debounce: stop typing signal 2s after user stops typing
    _typingEmitTimer?.cancel();
    _typingEmitTimer = Timer(const Duration(seconds: 2), () {
      if (_isEmittingTyping && mounted && _convId != null) {
        _isEmittingTyping = false;
        _fbChat.setTyping(
          convId: _convId!,
          userId: widget.currentUserId,
          isTyping: false,
        );
      }
    });
  }

  // ── Delete message (Firestore soft-delete) ───────────────────────────────
  Future<void> _deleteMessage(String msgId) async {
    if (_convId == null) return;
    // Optimistic removal from UI
    setState(() {
      _messages.removeWhere((m) => (m['_id'] ?? '') == msgId);
    });
    await _fbChat.deleteMessage(convId: _convId!, messageId: msgId);
  }

  // ── Swipe-to-reply helpers ────────────────────────────────────────────────
  void _setReplyTo(Map<String, dynamic> msg) {
    setState(() => _replyToMessage = msg);
    HapticFeedback.mediumImpact();
  }

  void _clearReply() {
    setState(() => _replyToMessage = null);
  }

  // _loadMessages is now handled entirely by Firestore stream in _initFirestoreChat.

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// WhatsApp-style Media Picker Options (Gallery Photo, Camera Photo, Video, Movie Card)
  void _showAttachmentOptions() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF151522),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.7),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'SHARE MEDIA & CARDS',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _attachmentItem(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    color: const Color(0xFF00F0FF),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final img = await _imagePicker.pickImage(source: ImageSource.gallery);
                      if (img != null && mounted) {
                        setState(() {
                          _attachedMedia = img;
                          _attachedMediaType = 'image';
                        });
                      }
                    },
                  ),
                  _attachmentItem(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    color: const Color(0xFF00FF88),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final img = await _imagePicker.pickImage(source: ImageSource.camera);
                      if (img != null && mounted) {
                        setState(() {
                          _attachedMedia = img;
                          _attachedMediaType = 'image';
                        });
                      }
                    },
                  ),
                  _attachmentItem(
                    icon: Icons.videocam_rounded,
                    label: 'Video',
                    color: const Color(0xFFFF0055),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final vid = await _imagePicker.pickVideo(source: ImageSource.gallery);
                      if (vid != null && mounted) {
                        setState(() {
                          _attachedMedia = vid;
                          _attachedMediaType = 'video';
                        });
                      }
                    },
                  ),
                  _attachmentItem(
                    icon: Icons.movie_filter_rounded,
                    label: 'Movie Card',
                    color: const Color(0xFFFFB800),
                    onTap: () {
                      Navigator.pop(ctx);
                      CineShareSheet.show(context);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _attachmentItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.4), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.25),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendMessage([String? customText]) async {
    final text = (customText ?? _textController.text).trim();
    if (text.isEmpty && _attachedMedia == null) return;

    HapticFeedback.lightImpact();
    if (customText == null) _textController.clear();

    // Stop typing emit immediately on send
    _typingEmitTimer?.cancel();
    if (_isEmittingTyping && _convId != null) {
      _isEmittingTyping = false;
      _fbChat.setTyping(
        convId: _convId!,
        userId: widget.currentUserId,
        isTyping: false,
      );
    }

    Map<String, dynamic>? sharedItemData;
    if (_attachedMedia != null) {
      sharedItemData = {
        'itemType': _attachedMediaType ?? 'image',
        'title': _attachedMediaType == 'video' ? 'Video Attachment' : 'Photo Attachment',
        'image': _attachedMedia!.path,
        'isLocalFile': true,
      };
    }

    final Map<String, dynamic>? replyContext = _replyToMessage;

    setState(() {
      _attachedMedia = null;
      _attachedMediaType = null;
      _replyToMessage = null;
      if (_quickRepliesVisible) _quickRepliesVisible = false;
      // Show bot typing indicator immediately for CineSocial Official
      if (widget.recipientId == 'cinesocial_official' ||
          widget.recipientName.contains('CineSocial')) {
        _isRecipientTyping = true;
      }
    });

    // ── Write to Firestore (real-time delivery to all subscribers) ──
    await _fbChat.sendMessage(
      senderId: widget.currentUserId,
      recipientId: widget.recipientId,
      text: text,
      sharedItem: sharedItemData,
      replyToMessage: replyContext,
    );

    _scrollToBottom();

    // CineSocial Official bot auto-reply via Firestore
    if (widget.recipientId == 'cinesocial_official' ||
        widget.recipientName.contains('CineSocial')) {
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(milliseconds: 1400), () async {
        if (!mounted || _convId == null) return;

        final lowerText = text.toLowerCase();
        String replyText =
            'Thanks for reaching out! CineSocial Direct Messaging & Media Sharing are live. 🎬';
        if (lowerText.contains('hi') ||
            lowerText.contains('hello') ||
            lowerText.contains('hey')) {
          replyText =
              'Hello there! 🎬 Excited to chat with you on CineSocial. What movies are you watching today?';
        } else if (lowerText.contains('movie') ||
            lowerText.contains('recommend') ||
            lowerText.contains('watch')) {
          replyText =
              'Check out "Kalki 2898 AD" and "Devara" trending in theaters right now! 🍿';
        } else if (lowerText.contains('rate') ||
            lowerText.contains('review') ||
            lowerText.contains('verdict')) {
          replyText =
              'You can leave reviews & check audience verdicts directly from the Theatre Responses section! ⭐';
        } else if (sharedItemData != null) {
          replyText =
              'Awesome media share! Received your photo/video in HD quality. 📷🎬';
        }

        setState(() => _isRecipientTyping = false);
        // Write bot reply to Firestore so it appears via the stream
        await _fbChat.sendMessage(
          senderId: 'cinesocial_official',
          recipientId: widget.currentUserId,
          text: replyText,
        );
        HapticFeedback.selectionClick();
      });
    }
  }

  void _toggleHeartReaction(String msgId) {
    HapticFeedback.mediumImpact();
    if (_convId != null) {
      _fbChat.toggleReaction(
        convId: _convId!,
        messageId: msgId,
        userId: widget.currentUserId,
        emoji: '❤️',
      );
    }
    // Optimistic local update
    setState(() {
      final current = List<String>.from(_reactions[msgId] ?? []);
      if (current.contains('❤️')) {
        current.remove('❤️');
      } else {
        current.add('❤️');
      }
      _reactions[msgId] = current;
    });
  }

  void _showReactionSheet(String msgId) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final emojis = [String.fromCharCode(0x2764), String.fromCharCode(0x1F525), String.fromCharCode(0x1F3AC), String.fromCharCode(0x1F602), String.fromCharCode(0x1F44F), String.fromCharCode(0x1F37F)];
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF151522),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.4), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 20,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: emojis.map((emoji) {
              return GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  if (_convId != null) {
                    _fbChat.toggleReaction(
                      convId: _convId!,
                      messageId: msgId,
                      userId: widget.currentUserId,
                      emoji: emoji,
                    );
                  }
                  // Optimistic local update
                  setState(() {
                    final list = List<String>.from(_reactions[msgId] ?? []);
                    if (!list.contains(emoji)) list.add(emoji);
                    _reactions[msgId] = list;
                  });
                  Navigator.pop(ctx);
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _onSharedItemTap(Map<String, dynamic> sharedItem) {
    final String type = (sharedItem['itemType'] ?? 'movie').toString().toLowerCase();
    final String itemId = (sharedItem['itemId'] ?? 'm_kalki').toString();
    final String? imagePath = sharedItem['image'];
    final bool isLocal = sharedItem['isLocalFile'] == true;

    if (type == 'image' || type == 'video' || type == 'photo' || isLocal) {
      if (imagePath != null && imagePath.isNotEmpty) {
        FullScreenMediaViewer.show(
          context,
          mediaUrl: imagePath,
          isLocalFile: isLocal,
          isVideo: type == 'video' ? 'video' : 'image',
          title: sharedItem['title'] ?? (type == 'video' ? 'Video Attachment' : 'Photo Attachment'),
        );
      }
      return;
    }

    if (type == 'buzz' || type == 'industry_buzz') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BuzzDetailsScreen(
            post: {
              '_id': itemId,
              'content': sharedItem['title'] ?? 'Industry Update',
              'images': sharedItem['image'] != null ? [sharedItem['image']] : [],
            },
            accentColor: const Color(0xFF00F0FF),
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MovieDetailsScreen(
            movie: {
              '_id': itemId,
              'id': itemId,
              'title': sharedItem['title'] ?? 'Movie',
              'poster': sharedItem['image'],
            },
            heroTag: 'chat_share_${itemId}_${DateTime.now().millisecondsSinceEpoch}',
          ),
        ),
      );
    }
  }

  String _formatMsgTime(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso);
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return '';
    }
  }

  void _showUserProfileModal(BuildContext context) {
    HapticFeedback.mediumImpact();
    final bool isOfficial = widget.isVerified || widget.recipientId == 'cinesocial_official';
    final String username = widget.recipientId == 'cinesocial_official'
        ? 'cinesocial'
        : 'user_${widget.recipientId.substring(widget.recipientId.length > 4 ? widget.recipientId.length - 4 : 0)}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: const Color(0xFF0E0E18),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.35), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.9),
                blurRadius: 36,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            child: Column(
              children: [
                // Top Cover Banner with Drag Bar
                Stack(
                  children: [
                    Container(
                      height: 120,
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF00F0FF), Color(0xFF7000FF), Color(0xFF151525)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.3),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: Colors.white60,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ),
                  ],
                ),

                // Avatar & Profile Details Content
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Transform.translate(
                          offset: const Offset(0, -42),
                          child: Column(
                            children: [
                              CineProfileAvatar(
                                avatarUrl: widget.recipientAvatar,
                                name: widget.recipientName,
                                radius: 46,
                                isVerified: isOfficial,
                                isOnline: true,
                              ),
                              const SizedBox(height: 12),

                              // Name & Verified Badge
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      widget.recipientName,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (isOfficial) ...[
                                    const SizedBox(width: 6),
                                    const Icon(Icons.verified_rounded, color: Color(0xFF00F0FF), size: 20),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),

                              // Handle
                              Text(
                                '@$username',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF00F0FF),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Dynamic Persona Badges
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _personaBadge('🍿 MOVIE CRITIC', const Color(0xFF00F0FF)),
                                  const SizedBox(width: 8),
                                  _personaBadge('🔥 TOLLYWOOD FAN', const Color(0xFFFF0055)),
                                  const SizedBox(width: 8),
                                  _personaBadge('⭐ TOP REVIEWER', const Color(0xFFFFB800)),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Bio Text
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.white12),
                                ),
                                child: Text(
                                  isOfficial
                                      ? 'Official CineSocial Assistant & Bot. 🍿 Delivering live 2-way cinema chats, movie recommendations, trailer updates & community news!'
                                      : 'Passionate Cinephile & Movie Critic 🎬. Sharing authentic theater reviews, fan theories, and cinema updates on CineSocial.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),

                              // User Stats Grid (4 metrics)
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF151525),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.25)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _userStatColumn('1.4k', 'FOLLOWERS'),
                                    Container(height: 26, width: 1, color: Colors.white12),
                                    _userStatColumn('320', 'FOLLOWING'),
                                    Container(height: 26, width: 1, color: Colors.white12),
                                    _userStatColumn('48', 'REVIEWS'),
                                    Container(height: 26, width: 1, color: Colors.white12),
                                    _userStatColumn('96%', 'RATING'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Favorite Cinema Picks Reel Header
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'FAVORITE CINEMA PICKS 🍿',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF00F0FF),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Favorite Movie Cards Reel
                              SizedBox(
                                height: 110,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    _favMovieCard('Kalki 2898 AD', 'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=300'),
                                    _favMovieCard('Devara Part 1', 'https://images.unsplash.com/photo-1518676599602-f17053b4c03b?w=300'),
                                    _favMovieCard('Pushpa 2 The Rule', 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=300'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Action Buttons Row (Follow, Share Profile, Message)
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('You are now following ${widget.recipientName}! 🔥'),
                                            backgroundColor: const Color(0xFF00FF88),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.person_add_rounded, color: Colors.black, size: 18),
                                      label: Text(
                                        'FOLLOW',
                                        style: GoogleFonts.outfit(
                                          color: Colors.black,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF00FF88),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Profile link for ${widget.recipientName} copied!'),
                                          backgroundColor: const Color(0xFF00F0FF),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.share_rounded, color: Color(0xFF00F0FF), size: 18),
                                    label: Text(
                                      'SHARE',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF00F0FF),
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Color(0xFF00F0FF), width: 1.2),
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _personaBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _favMovieCard(String title, String imgUrl) {
    return Container(
      width: 130,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: imgUrl,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Container(color: const Color(0xFF151525)),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Colors.black87],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _userStatColumn(String val, String label) {
    return Column(
      children: [
        Text(
          val,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: Colors.white38,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildInvitationBanner() {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151525),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00F0FF).withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mark_email_unread_rounded,
                  color: Color(0xFF00F0FF),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.recipientName} wants to send you a message',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Do you want to accept this invitation? They won\'t know you\'ve seen this message until you accept.',
                      style: GoogleFonts.outfit(
                        color: Colors.white70,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await _messagingService.acceptRequest(
                      userId: widget.currentUserId,
                      recipientId: widget.recipientId,
                    );
                    if (mounted) {
                      setState(() {
                        _conversationStatus = 'accepted';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Message request accepted! You can now reply.'),
                          backgroundColor: Color(0xFF00FF88),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_rounded, color: Colors.black, size: 18),
                  label: Text(
                    'ACCEPT',
                    style: GoogleFonts.outfit(
                      color: Colors.black,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00FF88),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await _messagingService.declineRequest(
                      userId: widget.currentUserId,
                      recipientId: widget.recipientId,
                    );
                    if (mounted) {
                      setState(() {
                        _conversationStatus = 'declined';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Message request declined.'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.block_rounded, color: Colors.redAccent, size: 18),
                  label: Text(
                    'DECLINE',
                    style: GoogleFonts.outfit(
                      color: Colors.redAccent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isOfficial = widget.isVerified || widget.recipientId == 'cinesocial_official';
    final bool isPendingForMe = _conversationStatus == 'pending' && !isOfficial;

    return Scaffold(
      backgroundColor: const Color(0xFF07070B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0F18),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () => _showUserProfileModal(context),
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              CineProfileAvatar(
                avatarUrl: widget.recipientAvatar,
                name: widget.recipientName,
                radius: 17,
                isVerified: isOfficial,
                isOnline: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.recipientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (isOfficial) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            color: Color(0xFF00F0FF),
                            size: 15,
                          ),
                        ],
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white38,
                          size: 16,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _isRecipientTyping
                                ? const Color(0xFF00F0FF)
                                : _isRecipientOnline
                                    ? const Color(0xFF00FF88)
                                    : Colors.white24,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isRecipientTyping
                              ? 'Typing...'
                              : _isRecipientOnline
                                  ? 'Active Now'
                                  : 'Offline',
                          style: GoogleFonts.outfit(
                            color: _isRecipientTyping
                                ? const Color(0xFF00F0FF)
                                : _isRecipientOnline
                                    ? const Color(0xFF00FF88)
                                    : Colors.white38,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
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
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_rounded, color: Color(0xFF00F0FF)),
            onPressed: () => _showUserProfileModal(context),
            tooltip: 'View Profile',
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_rounded, color: Colors.white70),
            onPressed: _showAttachmentOptions,
            tooltip: 'Attach Photo/Video',
          ),
        ],
      ),
      body: Column(
        children: [
          // Invitation Banner for Pending Request
          if (isPendingForMe) _buildInvitationBanner(),
          // Chat Stream
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF)))
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    itemCount: _messages.length + (_isRecipientTyping ? 1 : 0),
                    itemBuilder: (context, index) {
                      // ── Animated 3-dot Typing Indicator (Bug #4 improvement) ──
                      if (index == _messages.length && _isRecipientTyping) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(18),
                                topRight: Radius.circular(18),
                                bottomRight: Radius.circular(18),
                                bottomLeft: Radius.circular(4),
                              ),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(3, (dotIndex) {
                                return AnimatedBuilder(
                                  animation: _dotAnimController,
                                  builder: (context, child) {
                                    // Each dot animates at a different phase
                                    final double phase = (_dotAnimController.value - dotIndex * 0.2).clamp(0.0, 1.0);
                                    final double offset = phase < 0.5
                                        ? -6 * (phase / 0.5)
                                        : -6 * (1 - (phase - 0.5) / 0.5);
                                    return Transform.translate(
                                      offset: Offset(0, offset),
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        margin: EdgeInsets.only(
                                          right: dotIndex < 2 ? 5 : 0,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF00F0FF),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    );
                                  },
                                );
                              }),
                            ),
                          ),
                        );
                      }

                      final msg = _messages[index];
                      final String msgId = msg['_id'] ?? 'msg_$index';
                      final bool isMe = msg['senderId'] == widget.currentUserId;
                      final sharedItem = msg['sharedItem'] as Map<String, dynamic>?;
                      final replyTo = msg['replyToMessage'] as Map<String, dynamic>?;
                      final String timeStr = _formatMsgTime(msg['createdAt']);
                      final msgReactions = _reactions[msgId] ?? [];
                      // Firestore status: 'sent' | 'delivered' | 'seen'
                      final String msgStatus = (msg['status'] ?? 'sent').toString();
                      final bool isDelivered = msgStatus == 'delivered' || msgStatus == 'seen';
                      final bool isRead = msgStatus == 'seen';

                      return Dismissible(
                        key: ValueKey('swipe_$msgId'),
                        direction: DismissDirection.startToEnd,
                        confirmDismiss: (_) async {
                          _setReplyTo(msg);
                          return false; // don't actually dismiss, just trigger reply
                        },
                        background: Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 16),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.reply_rounded,
                              color: Color(0xFF00F0FF),
                              size: 20,
                            ),
                          ),
                        ),
                        child: GestureDetector(
                          onDoubleTap: () => _toggleHeartReaction(msgId),
                          onLongPress: () => _showMessageActionSheet(msgId, msg, isMe),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  constraints: BoxConstraints(
                                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                                  ),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    gradient: isMe
                                        ? const LinearGradient(
                                            colors: [Color(0xFF00C8FF), Color(0xFF0072FF)],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color: isMe ? null : Colors.white.withValues(alpha: 0.07),
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(18),
                                      topRight: const Radius.circular(18),
                                      bottomLeft: Radius.circular(isMe ? 18 : 4),
                                      bottomRight: Radius.circular(isMe ? 4 : 18),
                                    ),
                                    border: Border.all(
                                      color: isMe
                                          ? const Color(0xFF00F0FF).withValues(alpha: 0.5)
                                          : Colors.white.withValues(alpha: 0.12),
                                      width: 1,
                                    ),
                                    boxShadow: isMe
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // ── Reply-to Context Snippet ──
                                      if (replyTo != null) ...[
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          margin: const EdgeInsets.only(bottom: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.25),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border(
                                              left: BorderSide(
                                                color: const Color(0xFF00F0FF),
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            (replyTo['text'] ?? replyTo['title'] ?? 'Media').toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.outfit(
                                              color: Colors.white60,
                                              fontSize: 11,
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (sharedItem != null) GestureDetector(
                                        onTap: () => _onSharedItemTap(sharedItem),
                                        child: Builder(
                                          builder: (context) {
                                            final String itemType = (sharedItem['itemType'] ?? 'item').toString().toLowerCase();
                                            final bool isMedia = itemType == 'image' || itemType == 'video' || itemType == 'photo' || sharedItem['isLocalFile'] == true;
                                            final String? imgUrl = sharedItem['image'];
                                            final bool isLocal = sharedItem['isLocalFile'] == true;

                                            if (isMedia && imgUrl != null && imgUrl.isNotEmpty) {
                                              return Container(
                                                margin: const EdgeInsets.only(bottom: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.black45,
                                                  borderRadius: BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: const Color(0xFF00F0FF).withValues(alpha: 0.6),
                                                    width: 1.2,
                                                  ),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius: BorderRadius.circular(13),
                                                  child: Stack(
                                                    children: [
                                                      SizedBox(
                                                        height: 160,
                                                        width: double.infinity,
                                                        child: isLocal
                                                            ? Image.file(
                                                                File(imgUrl),
                                                                fit: BoxFit.cover,
                                                                errorBuilder: (ctx, err, stack) => const Center(
                                                                  child: Icon(Icons.broken_image_rounded, color: Colors.white38),
                                                                ),
                                                              )
                                                            : CachedNetworkImage(
                                                                imageUrl: imgUrl,
                                                                fit: BoxFit.cover,
                                                                placeholder: (ctx, url) => const Center(
                                                                  child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                                                                ),
                                                                errorWidget: (ctx, url, err) => const Center(
                                                                  child: Icon(Icons.broken_image_rounded, color: Colors.white38),
                                                                ),
                                                              ),
                                                      ),
                                                      if (itemType == 'video')
                                                        Positioned.fill(
                                                          child: Container(
                                                            color: Colors.black26,
                                                            child: Center(
                                                              child: Container(
                                                                padding: const EdgeInsets.all(12),
                                                                decoration: BoxDecoration(
                                                                  color: Colors.black.withValues(alpha: 0.6),
                                                                  shape: BoxShape.circle,
                                                                  border: Border.all(color: const Color(0xFF00F0FF), width: 1.5),
                                                                ),
                                                                child: const Icon(
                                                                  Icons.play_arrow_rounded,
                                                                  color: Color(0xFF00F0FF),
                                                                  size: 32,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      Positioned(
                                                        bottom: 8,
                                                        right: 8,
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                          decoration: BoxDecoration(
                                                            color: Colors.black.withValues(alpha: 0.75),
                                                            borderRadius: BorderRadius.circular(10),
                                                            border: Border.all(color: Colors.white24),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              const Icon(Icons.fullscreen_rounded, color: Color(0xFF00F0FF), size: 14),
                                                              const SizedBox(width: 4),
                                                              Text(
                                                                'Expand HD',
                                                                style: GoogleFonts.outfit(
                                                                  color: Colors.white,
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.bold,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }

                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 8),
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(alpha: 0.45),
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.6),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  if (imgUrl != null && imgUrl.isNotEmpty)
                                                    ClipRRect(
                                                      borderRadius: BorderRadius.circular(8),
                                                      child: isLocal
                                                          ? Image.file(
                                                              File(imgUrl),
                                                              width: 50,
                                                              height: 60,
                                                              fit: BoxFit.cover,
                                                            )
                                                          : CachedNetworkImage(
                                                              imageUrl: imgUrl,
                                                              width: 44,
                                                              height: 56,
                                                              fit: BoxFit.cover,
                                                            ),
                                                    ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                                                            borderRadius: BorderRadius.circular(4),
                                                          ),
                                                          child: Text(
                                                            (sharedItem['itemType'] ?? 'SHARED MEDIA')
                                                                .toString()
                                                                .toUpperCase(),
                                                            style: GoogleFonts.outfit(
                                                              color: const Color(0xFF00F0FF),
                                                              fontSize: 8.5,
                                                              fontWeight: FontWeight.w900,
                                                              letterSpacing: 0.5,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          sharedItem['title'] ?? 'Media Attachment',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: GoogleFonts.outfit(
                                                            color: Colors.white,
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          'Tap to view ➔',
                                                          style: GoogleFonts.outfit(
                                                            color: const Color(0xFF00FF88),
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w600,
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

                                    // Text content
                                    if ((msg['text'] ?? '').toString().isNotEmpty)
                                      Text(
                                        msg['text'],
                                        style: GoogleFonts.outfit(
                                          color: isMe ? Colors.black : Colors.white,
                                          fontSize: 14,
                                          fontWeight: isMe ? FontWeight.w600 : FontWeight.normal,
                                          height: 1.35,
                                        ),
                                      ),

                                    // Time stamp & Checkmarks (Bug #3 + #7 fix)
                                    if (timeStr.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            timeStr,
                                            style: GoogleFonts.outfit(
                                              color: isMe ? Colors.black45 : Colors.white38,
                                              fontSize: 9.5,
                                            ),
                                          ),
                                          if (isMe) ...[
                                            const SizedBox(width: 4),
                                            // 1 tick = sent, 2 grey = delivered, 2 cyan = read
                                            Icon(
                                              isRead
                                                  ? Icons.done_all_rounded
                                                  : isDelivered
                                                      ? Icons.done_all_rounded
                                                      : Icons.check_rounded,
                                              size: 13,
                                              color: isRead
                                                  ? const Color(0xFF00F0FF) // Bug #7 fix: cyan for read
                                                  : isDelivered
                                                      ? Colors.black38
                                                      : Colors.black45,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              // Emoji Reactions overlay badge
                              if (msgReactions.isNotEmpty)
                                Positioned(
                                  bottom: -10,
                                  right: isMe ? null : -6,
                                  left: isMe ? -6 : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF151522),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.5), width: 1),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.5),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      msgReactions.join(),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),

          // Attached Media Draft Preview Pill (WhatsApp style)
          if (_attachedMedia != null) _buildAttachedMediaPreview(),

          // Quick Reply Chips (hidden after first send)
          if (_quickRepliesVisible) _buildQuickReplyChips(),

          // Reply-to Context Bar (shown when user swipes to reply)
          if (_replyToMessage != null) _buildReplyToBar(),

          // Glassmorphic Message Input Bar
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildAttachedMediaPreview() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: const Color(0xFF10101A),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(_attachedMedia!.path),
              width: 40,
              height: 40,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _attachedMediaType == 'video' ? 'Video attached' : 'Photo attached',
                  style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  _attachedMedia!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(color: Colors.white38, fontSize: 10.5),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.cancel_rounded, color: Colors.white54, size: 20),
            onPressed: () {
              setState(() {
                _attachedMedia = null;
                _attachedMediaType = null;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickReplyChips() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(vertical: 4),
      color: const Color(0xFF0B0B12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _quickReplyChips.length,
        itemBuilder: (context, i) {
          final chip = _quickReplyChips[i];
          return GestureDetector(
            onTap: () => _sendMessage(chip),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00F0FF).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.25), width: 1),
              ),
              child: Center(
                child: Text(
                  chip,
                  style: GoogleFonts.outfit(color: const Color(0xFF00F0FF), fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReplyToBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF10101A),
        border: Border(top: BorderSide(color: const Color(0xFF00F0FF).withValues(alpha: 0.3), width: 1)),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(color: const Color(0xFF00F0FF), borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.reply_rounded, color: Color(0xFF00F0FF), size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Replying to', style: GoogleFonts.outfit(color: const Color(0xFF00F0FF), fontSize: 10, fontWeight: FontWeight.w700)),
                Text(
                  (_replyToMessage!['text'] ?? _replyToMessage!['title'] ?? 'Media').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(color: Colors.white54, fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 18),
            onPressed: _clearReply,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F18),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF00F0FF), size: 24),
            onPressed: _showAttachmentOptions,
            tooltip: 'Share Photos, Videos or Movie Cards',
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
              ),
              child: TextField(
                controller: _textController,
                style: GoogleFonts.outfit(color: Colors.white, fontSize: 14),
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Message ${widget.recipientName}...',
                  hintStyle: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () => _sendMessage(),
            icon: const PaperPlaneMotionIcon(size: 17, color: Colors.black, isActive: true),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF00F0FF),
              minimumSize: const Size(40, 40),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  // ── Message Long-press Action Sheet ───────────────────────────────────────
  void _showMessageActionSheet(String msgId, Map<String, dynamic> msg, bool isMe) {
    HapticFeedback.mediumImpact();
    final String msgText = (msg['text'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF151522),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.35), width: 1),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 24),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (msgText.isNotEmpty)
                _actionTile(
                  icon: Icons.copy_rounded,
                  label: 'Copy Text',
                  onTap: () {
                    Navigator.pop(ctx);
                    Clipboard.setData(ClipboardData(text: msgText));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Copied!', style: GoogleFonts.outfit(color: Colors.white)),
                        backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.85),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              _actionTile(
                icon: Icons.reply_rounded,
                label: 'Reply',
                onTap: () {
                  Navigator.pop(ctx);
                  _setReplyTo(msg);
                },
              ),
              _actionTile(
                icon: Icons.add_reaction_outlined,
                label: 'React',
                onTap: () {
                  Navigator.pop(ctx);
                  _showReactionSheet(msgId);
                },
              ),
              if (isMe)
                _actionTile(
                  icon: Icons.delete_outline_rounded,
                  label: 'Unsend',
                  color: Colors.redAccent,
                  onTap: () {
                    Navigator.pop(ctx);
                    _deleteMessage(msgId);
                  },
                ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 14),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: color,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
