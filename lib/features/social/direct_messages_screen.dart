import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/services/messaging_service.dart';
import 'package:flutter_application_1/services/firebase_chat_service.dart';
import 'package:flutter_application_1/features/social/chat_thread_screen.dart';
import 'package:flutter_application_1/widgets/cine_share_sheet.dart';
import 'package:flutter_application_1/widgets/cine_profile_avatar.dart';

class DirectMessagesScreen extends StatefulWidget {
  final String currentUserId;

  const DirectMessagesScreen({
    super.key,
    this.currentUserId = 'current_user',
  });

  @override
  State<DirectMessagesScreen> createState() => _DirectMessagesScreenState();
}

class _DirectMessagesScreenState extends State<DirectMessagesScreen> {
  final MessagingService _messagingService = MessagingService();
  final FirebaseChatService _fbChat = FirebaseChatService();
  final TextEditingController _searchController = TextEditingController();

  late String _activeUserId;
  Map<String, dynamic> _currentUserProfile = {};

  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _filteredConversations = [];
  List<Map<String, dynamic>> _messageRequests = [];
  String _selectedTab = 'primary'; // 'primary' or 'requests'
  bool _isLoading = true;
  StreamSubscription<List<Map<String, dynamic>>>? _convsSub;

  // Active online contacts reel — loaded from real Firestore conversations
  List<Map<String, dynamic>> _activeContacts = [
    {
      '_id': 'cinesocial_official',
      'name': 'CineSocial',
      'full_name': 'CineSocial Official',
      'avatar': 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=150',
      'isVerified': true,
    },
  ];

  List<Map<String, dynamic>> _searchedProfiles = [];
  bool _isSearchingProfiles = false;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    // Start with widget userId, then override from SharedPreferences
    _activeUserId = (widget.currentUserId.isNotEmpty && widget.currentUserId != 'current_user')
        ? widget.currentUserId
        : '';
    _searchController.addListener(_onSearchChanged);
    _initCurrentUser();
  }

  Future<void> _initCurrentUser() async {
    // Step 1: Ensure Firebase Anonymous Auth so Firestore rules pass
    await _fbChat.ensureSignedIn();

    // Step 2: Read the real logged-in user — profile_handle is set by profile_setup_screen
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('profile_handle') ??
        prefs.getString('userHandle') ??
        prefs.getString('handle') ??
        prefs.getString('userId') ??
        prefs.getString('user_id') ??
        _activeUserId;

    if (userId.isNotEmpty) {
      _activeUserId = userId;
      // Load current user profile for header (non-blocking)
      _messagingService.getUserProfile(userId).then((profile) {
        if (mounted) setState(() => _currentUserProfile = profile);
      });
    }

    if (mounted) {
      await _fbChat.seedCineSocialOfficialIfNeeded(_activeUserId);
      _subscribeToConversations();
      _fbChat.setOnline(_activeUserId, true);
      _loadConversations();
    }

    // Safety: stop spinner after 5s even if Firestore returns nothing
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _convsSub?.cancel();
    _searchController.dispose();
    _fbChat.setOnline(_activeUserId, false);
    super.dispose();
  }

  void _subscribeToConversations() {
    if (_activeUserId.isEmpty) return;
    _convsSub?.cancel();
    _convsSub = _fbChat.conversationsStream(_activeUserId).listen((firestoreConvs) async {
      if (!mounted) return;

      // Collect all unique recipient IDs that need profile resolution
      final recipientIds = firestoreConvs
          .map((c) => (c['recipientId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      // Batch-fetch real profiles from MongoDB
      final profiles = await _messagingService.getBatchProfiles(recipientIds);

      if (!mounted) return;

      // Map Firestore conversation docs to the shape the UI expects
      final mapped = firestoreConvs.map((conv) {
        final lastMsg = conv['lastMessage'] as Map? ?? {};
        final unreadCounts = conv['unreadCounts'] as Map? ?? {};
        final recipientId = (conv['recipientId'] ?? '').toString();
        final profile = profiles[recipientId] ?? {};

        // Merge with local read overrides
        final int unread = _readConversationIds.contains(recipientId)
            ? 0
            : (unreadCounts[_activeUserId] ?? 0) as int;

        // Build active contacts reel from real conversation partners
        return {
          '_id': conv['_id'],
          'recipient': {
            '_id': recipientId,
            'name': profile['name'] ?? conv['recipientName'] ?? recipientId,
            'username': profile['username'] ?? recipientId,
            'avatar': profile['avatar'] ?? conv['recipientAvatar'] ??
                'https://i.pravatar.cc/150?u=$recipientId',
            'isVerified': profile['isVerified'] ?? conv['recipientIsVerified'] ?? false,
          },
          'lastMessage': {
            'text': lastMsg['text'] ?? '',
            'senderId': lastMsg['senderId'] ?? '',
          },
          'updatedAt': conv['updatedAt']?.toString() ?? DateTime.now().toIso8601String(),
          'unreadCount': unread,
          'onlineUsers': conv['onlineUsers'] as Map? ?? {},
        };
      }).toList();

      // Update active contacts reel from real conversations
      final newContacts = <Map<String, dynamic>>[
        {
          '_id': 'cinesocial_official',
          'name': 'CineSocial',
          'full_name': 'CineSocial Official',
          'avatar': 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=150',
          'isVerified': true,
        },
        ...mapped.map((conv) {
          final r = conv['recipient'] as Map<String, dynamic>;
          return {
            '_id': r['_id'],
            'name': (r['name'] as String? ?? '').split(' ').first,
            'full_name': r['name'],
            'avatar': r['avatar'],
            'isVerified': r['isVerified'] ?? false,
          };
        }),
      ];

      setState(() {
        _conversations = mapped;
        _activeContacts = newContacts;
        _isLoading = false;
        if (_searchController.text.isEmpty) {
          _filteredConversations = List.from(mapped);
        } else {
          _onSearchChanged();
        }
      });
    });
  }

  // Instance (not static) so it resets when account switches
  final Set<String> _readConversationIds = {};



  void _onSearchChanged() {
    final query = _searchController.text.trim();
    final lowerQuery = query.toLowerCase();

    setState(() {
      if (lowerQuery.isEmpty) {
        _filteredConversations = List.from(_conversations);
        _searchedProfiles = [];
        _isSearchingProfiles = false;
      } else {
        _filteredConversations = _conversations.where((conv) {
          final recipient = conv['recipient'] as Map<String, dynamic>? ?? {};
          final name = (recipient['name'] ?? '').toString().toLowerCase();
          final username = (recipient['username'] ?? '').toString().toLowerCase();
          final lastMsg = ((conv['lastMessage'] as Map?)?['text'] ?? '').toString().toLowerCase();
          return name.contains(lowerQuery) || username.contains(lowerQuery) || lastMsg.contains(lowerQuery);
        }).toList();
      }
    });

    if (query.isNotEmpty) {
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
        if (!mounted) return;
        setState(() => _isSearchingProfiles = true);
        final results = await _messagingService.searchUsers(query);
        if (mounted && _searchController.text.trim() == query) {
          setState(() {
            _searchedProfiles = results;
            _isSearchingProfiles = false;
          });
        }
      });
    }
  }

  Future<void> _loadConversations() async {
    // Re-subscribe to Firestore stream on pull-to-refresh to force a reload
    _subscribeToConversations();

    // Also fetch message requests (HTTP-based, separate from Firestore convs)
    if (mounted) {
      final reqs = await _messagingService.getMessageRequests(_activeUserId);
      if (mounted) {
        setState(() {
          _messageRequests = reqs;
        });
      }
    }
  }

  String _formatTime(String? isoDate) {
    if (isoDate == null) return '';
    try {
      final dt = DateTime.parse(isoDate);
      final diff = DateTime.now().difference(dt);
      if (diff.inDays > 0) return '${diff.inDays}d';
      if (diff.inHours > 0) return '${diff.inHours}h';
      if (diff.inMinutes > 0) return '${diff.inMinutes}m';
      return 'Just now';
    } catch (_) {
      return '';
    }
  }

  void _openChatThread({
    required String recipientId,
    required String name,
    required String avatar,
    bool isVerified = false,
  }) {
    // Record as read permanently in current session
    _readConversationIds.add(recipientId);

    // Instantly reset unread count badge locally
    setState(() {
      for (var conv in _conversations) {
        final r = conv['recipient'] as Map<String, dynamic>? ?? {};
        if (r['_id'] == recipientId) {
          conv['unreadCount'] = 0;
        }
      }
      for (var conv in _filteredConversations) {
        final r = conv['recipient'] as Map<String, dynamic>? ?? {};
        if (r['_id'] == recipientId) {
          conv['unreadCount'] = 0;
        }
      }
    });

    // Mark seen in Firestore using the deterministic conversationId
    final convId = _fbChat.conversationId(_activeUserId, recipientId);
    _fbChat.markSeen(
      convId: convId,
      currentUserId: _activeUserId,
      otherUserId: recipientId,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatThreadScreen(
          currentUserId: _activeUserId,
          recipientId: recipientId,
          recipientName: name,
          recipientAvatar: avatar,
          isVerified: isVerified,
        ),
      ),
    ).then((_) => _loadConversations());
  }

  Future<void> _acceptRequest(String recipientId) async {
    final success = await _messagingService.acceptRequest(
      userId: _activeUserId,
      recipientId: recipientId,
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message request accepted! Chat moved to Primary.'),
          backgroundColor: Color(0xFF00FF88),
        ),
      );
      _loadConversations();
    }
  }

  Future<void> _declineRequest(String recipientId) async {
    final success = await _messagingService.declineRequest(
      userId: _activeUserId,
      recipientId: recipientId,
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message request declined.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      _loadConversations();
    }
  }

  void _showAccountSwitcherModal() {
    // For a real app, this would show a list of linked accounts.
    // For now, shows current user profile info.
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final String name = (_currentUserProfile['name'] ?? 'CineSocial User').toString();
        final String handle = ('@${_currentUserProfile['username'] ?? _activeUserId}');
        final String avatar = (_currentUserProfile['avatar'] ?? 'https://i.pravatar.cc/150?u=$_activeUserId').toString();
        final bool isVerified = (_currentUserProfile['isVerified'] ?? false) as bool;

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0F1A),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.35), width: 1.2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Current user card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFF00F0FF).withValues(alpha: 0.12), const Color(0xFF00F0FF).withValues(alpha: 0.04)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          backgroundImage: NetworkImage(avatar),
                          radius: 28,
                        ),
                        if (isVerified)
                          Positioned(
                            right: 0, bottom: 0,
                            child: Container(
                              decoration: const BoxDecoration(color: Color(0xFF00F0FF), shape: BoxShape.circle),
                              padding: const EdgeInsets.all(2),
                              child: const Icon(Icons.verified, color: Colors.black, size: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.outfit(
                              color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            handle,
                            style: GoogleFonts.outfit(color: const Color(0xFF00F0FF), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF00F0FF), size: 26),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Messaging as your account. Switch accounts from the main profile settings.',
                style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String currentAvatar = (_currentUserProfile['avatar'] ?? 'https://i.pravatar.cc/150?u=$_activeUserId').toString();
    final String currentHandle = '@${(_currentUserProfile['username'] ?? _activeUserId)}';
    return Scaffold(
      backgroundColor: const Color(0xFF07070B),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadConversations,
          color: const Color(0xFF00F0FF),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // --- Glassmorphic Top App Header ---
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'DIRECT MESSAGES',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF00F0FF), Color(0xFF00A8FF)],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'LIVE',
                                  style: GoogleFonts.outfit(
                                    color: Colors.black,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // ACCOUNT SWITCHER PILL BUTTON
                          GestureDetector(
                            onTap: _showAccountSwitcherModal,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.45),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    backgroundImage: NetworkImage(currentAvatar),
                                    radius: 8,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    currentHandle,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF00F0FF),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF00F0FF), size: 16),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      // New Chat / Share Action
                      GestureDetector(
                        onTap: () => CineShareSheet.show(context),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF00F0FF).withValues(alpha: 0.25),
                                const Color(0xFF7000FF).withValues(alpha: 0.25),
                              ],
                            ),
                            border: Border.all(
                              color: const Color(0xFF00F0FF).withValues(alpha: 0.4),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.edit_square,
                              size: 19,
                              color: Color(0xFF00F0FF),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- Search Bar ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 1,
                      ),
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Search chats, cinephiles or CineSocial...',
                        hintStyle: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF00F0FF), size: 20),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, color: Colors.white38, size: 18),
                                onPressed: () => _searchController.clear(),
                              )
                            : null,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ),

              // --- Primary / Requests Tab Selector Bar ---
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedTab = 'primary');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _selectedTab == 'primary'
                                  ? const Color(0xFF00F0FF).withValues(alpha: 0.2)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: _selectedTab == 'primary'
                                  ? Border.all(color: const Color(0xFF00F0FF), width: 1)
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                'PRIMARY CHATS',
                                style: GoogleFonts.outfit(
                                  color: _selectedTab == 'primary' ? const Color(0xFF00F0FF) : Colors.white54,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedTab = 'requests');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _selectedTab == 'requests'
                                  ? const Color(0xFF00F0FF).withValues(alpha: 0.2)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: _selectedTab == 'requests'
                                  ? Border.all(color: const Color(0xFF00F0FF), width: 1)
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'REQUESTS',
                                  style: GoogleFonts.outfit(
                                    color: _selectedTab == 'requests' ? const Color(0xFF00F0FF) : Colors.white54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                if (_messageRequests.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF0055),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${_messageRequests.length}',
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- Active Online Contacts Reel (Only on Primary tab) ---
              if (_selectedTab == 'primary')
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Text(
                          'ACTIVE NOW',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF00FF88),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 85,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _activeContacts.length,
                          itemBuilder: (context, index) {
                            final contact = _activeContacts[index];
                            final bool isOfficial = contact['isVerified'] == true;

                            return GestureDetector(
                              onTap: () => _openChatThread(
                                recipientId: contact['_id'],
                                name: contact['full_name'],
                                avatar: contact['avatar'],
                                isVerified: isOfficial,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(right: 16),
                                child: Column(
                                  children: [
                                    CineProfileAvatar(
                                      avatarUrl: contact['avatar'] ?? '',
                                      name: contact['name'] ?? 'User',
                                      radius: 26,
                                      isVerified: isOfficial,
                                      isOnline: true,
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          contact['name'],
                                          style: GoogleFonts.outfit(
                                            color: Colors.white70,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (isOfficial) ...[
                                          const SizedBox(width: 2),
                                          const Icon(
                                            Icons.verified_rounded,
                                            color: Color(0xFF00F0FF),
                                            size: 11,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const Divider(color: Colors.white10, height: 24, indent: 16, endIndent: 16),
                    ],
                  ),
                ),

              // --- Global User Profile Search Results Section ---
              if (_searchController.text.trim().isNotEmpty)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Row(
                          children: [
                            Text(
                              'PROFILES FOUND',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF00F0FF),
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_isSearchingProfiles)
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Color(0xFF00F0FF),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_searchedProfiles.isNotEmpty)
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _searchedProfiles.length,
                          itemBuilder: (context, index) {
                            final user = _searchedProfiles[index];
                            final uId = (user['_id'] ?? user['id'] ?? '').toString();
                            final uName = user['name'] ?? 'CineSocial Fan';
                            final uUsername = user['username'] ?? user['handle'] ?? 'user';
                            final uAvatar = user['avatar'] ?? 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150';
                            final bool isVerified = user['isVerified'] == true || uId == 'cinesocial_official';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                                  width: 1,
                                ),
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: const Color(0xFF151520),
                                  backgroundImage: CachedNetworkImageProvider(uAvatar),
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        uName,
                                        style: GoogleFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (isVerified) ...[
                                      const SizedBox(width: 4),
                                      const Icon(Icons.verified_rounded, color: Color(0xFF00F0FF), size: 14),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  '@$uUsername',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: ElevatedButton.icon(
                                  onPressed: () => _openChatThread(
                                    recipientId: uId,
                                    name: uName,
                                    avatar: uAvatar,
                                    isVerified: isVerified,
                                  ),
                                  icon: const Icon(Icons.forum_rounded, size: 14, color: Colors.black),
                                  label: Text(
                                    'CHAT',
                                    style: GoogleFonts.outfit(
                                      color: Colors.black,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF00F0FF),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      else if (!_isSearchingProfiles)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          child: Text(
                            'No user profiles found matching "${_searchController.text.trim()}"',
                            style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                          ),
                        ),
                      const Divider(color: Colors.white10, height: 24, indent: 16, endIndent: 16),
                    ],
                  ),
                ),

              // --- Requests Tab List View ---
              if (_selectedTab == 'requests')
                _messageRequests.isEmpty
                    ? SliverFillRemaining(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.mark_email_read_rounded, size: 48, color: Colors.white24),
                              const SizedBox(height: 16),
                              Text(
                                'No message requests',
                                style: GoogleFonts.outfit(
                                  color: Colors.white70,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                child: Text(
                                  'Invitations from users you don\'t follow will appear here. You can accept or decline them before chatting.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white38,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final req = _messageRequests[index];
                            final recipient = req['recipient'] as Map<String, dynamic>? ?? {};
                            final lastMsg = req['lastMessage'] as Map<String, dynamic>? ?? {};

                            final rId = (recipient['_id'] ?? 'user').toString();
                            final name = recipient['name'] ?? 'CineSocial User';
                            final avatar = recipient['avatar'] ?? 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150';
                            final bool isOfficial = rId == 'cinesocial_official' || recipient['isVerified'] == true;
                            final lastText = lastMsg['text'] ?? 'Sent you an invitation message';

                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                                  width: 1,
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                leading: CineProfileAvatar(
                                  avatarUrl: avatar,
                                  name: name,
                                  radius: 25,
                                  isVerified: isOfficial,
                                  isOnline: true,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        name,
                                        style: GoogleFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (isOfficial) ...[
                                      const SizedBox(width: 4),
                                      const Icon(Icons.verified_rounded, color: Color(0xFF00F0FF), size: 14),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  lastText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF00FF88), size: 28),
                                      onPressed: () => _acceptRequest(rId),
                                      tooltip: 'Accept Request',
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 28),
                                      onPressed: () => _declineRequest(rId),
                                      tooltip: 'Decline Request',
                                    ),
                                  ],
                                ),
                                onTap: () => _openChatThread(
                                  recipientId: rId,
                                  name: name,
                                  avatar: avatar,
                                  isVerified: isOfficial,
                                ),
                              ),
                            );
                          },
                          childCount: _messageRequests.length,
                        ),
                      ),

              // --- Primary Conversations List ---
              if (_selectedTab == 'primary')
                _isLoading
                    ? const SliverFillRemaining(
                        child: Center(
                          child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                        ),
                      )
                    : _filteredConversations.isEmpty
                        ? SliverFillRemaining(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.forum_outlined,
                                    size: 54,
                                    color: Colors.white24,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No conversations found',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white70,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap the button below to start a chat!',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white38,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  ElevatedButton.icon(
                                    onPressed: () => CineShareSheet.show(context),
                                    icon: const Icon(Icons.add_comment_rounded, size: 18, color: Colors.black),
                                    label: Text(
                                      'Start New Chat',
                                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF00F0FF),
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final conv = _filteredConversations[index];
                                final recipient = conv['recipient'] as Map<String, dynamic>? ?? {};
                                final lastMsg = conv['lastMessage'] as Map<String, dynamic>? ?? {};

                                final recipientId = recipient['_id'] ?? 'user';
                                final name = recipient['name'] ?? 'CineSocial User';
                                final avatar = recipient['avatar'] ??
                                    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150';
                                final bool isOfficial = recipientId == 'cinesocial_official' || recipient['isVerified'] == true;

                                final lastText = lastMsg['text'] ?? 'Tap to chat';
                                final time = _formatTime(conv['updatedAt']);
                                final int unread = (conv['unreadCount'] ?? 0) as int;

                                return Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: unread > 0
                                        ? const Color(0xFF00F0FF).withValues(alpha: 0.08)
                                        : Colors.white.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: unread > 0
                                          ? const Color(0xFF00F0FF).withValues(alpha: 0.3)
                                          : Colors.white.withValues(alpha: 0.06),
                                      width: 1,
                                    ),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    leading: CineProfileAvatar(
                                      avatarUrl: avatar,
                                      name: name,
                                      radius: 24,
                                      isVerified: isOfficial,
                                      isOnline: true,
                                    ),
                                    title: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: GoogleFonts.outfit(
                                                    color: Colors.white,
                                                    fontSize: 14.5,
                                                    fontWeight: isOfficial || unread > 0 ? FontWeight.bold : FontWeight.w600,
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
                                            ],
                                          ),
                                        ),
                                        Text(
                                          time,
                                          style: GoogleFonts.outfit(
                                            color: unread > 0 ? const Color(0xFF00F0FF) : Colors.white38,
                                            fontSize: 11,
                                            fontWeight: unread > 0 ? FontWeight.bold : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              lastText,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.outfit(
                                                color: unread > 0 ? Colors.white : Colors.white54,
                                                fontSize: 12.5,
                                                fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
                                              ),
                                            ),
                                          ),
                                          if (unread > 0)
                                            Container(
                                              margin: const EdgeInsets.only(left: 8),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [Color(0xFF00F0FF), Color(0xFF0088FF)],
                                                ),
                                                borderRadius: BorderRadius.circular(10),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: const Color(0xFF00F0FF).withValues(alpha: 0.4),
                                                    blurRadius: 6,
                                                  ),
                                                ],
                                              ),
                                              child: Text(
                                                '$unread',
                                                style: GoogleFonts.outfit(
                                                  color: Colors.black,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    onTap: () => _openChatThread(
                                      recipientId: recipientId,
                                      name: name,
                                      avatar: avatar,
                                      isVerified: isOfficial,
                                    ),
                                  ),
                                );
                              },
                              childCount: _filteredConversations.length,
                            ),
                          ),
            ],
          ),
        ),
      ),
    );
  }
}

