import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_application_1/core/constants.dart';
import 'package:flutter_application_1/core/utils.dart';

class MessagingService {
  static final MessagingService _instance = MessagingService._internal();
  factory MessagingService() => _instance;
  MessagingService._internal();

  // ── In-memory profile cache (userId → profile map) ─────────────────────────
  final Map<String, Map<String, dynamic>> _profileCache = {};

  // ── Fetch a single user profile by userId (with cache) ────────────────────
  Future<Map<String, dynamic>> getUserProfile(String userId) async {
    if (_profileCache.containsKey(userId)) return _profileCache[userId]!;
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/users/$userId'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final profile = {
          '_id': data['_id']?.toString() ?? userId,
          'name': data['name'] ?? data['username'] ?? 'CineSocial User',
          'username': data['username'] ?? data['handle'] ?? userId,
          'avatar': data['avatar'] ?? data['profileImage'] ??
              'https://i.pravatar.cc/150?u=$userId',
          'isVerified': data['isVerified'] ?? false,
          'bio': data['bio'] ?? '',
        };
        _profileCache[userId] = profile;
        return profile;
      }
    } catch (e) {
      debugPrint('getUserProfile error for $userId: $e');
    }
    // Fallback placeholder
    final fallback = {
      '_id': userId,
      'name': 'User',
      'username': userId,
      'avatar': 'https://i.pravatar.cc/150?u=$userId',
      'isVerified': false,
      'bio': '',
    };
    _profileCache[userId] = fallback;
    return fallback;
  }

  // ── Batch-fetch profiles for multiple userIds ──────────────────────────────
  Future<Map<String, Map<String, dynamic>>> getBatchProfiles(
    List<String> userIds,
  ) async {
    final result = <String, Map<String, dynamic>>{};
    final toFetch = userIds.where((id) => !_profileCache.containsKey(id)).toList();
    // Fetch all missing profiles in parallel
    await Future.wait(
      toFetch.map((id) async {
        result[id] = await getUserProfile(id);
      }),
    );
    // Add cached ones
    for (final id in userIds) {
      if (_profileCache.containsKey(id)) {
        result[id] = _profileCache[id]!;
      }
    }
    return result;
  }

  // ── Conversations ──────────────────────────────────────────────────────────

  /// Get conversations list for user (type: 'primary' or 'requests').
  Future<List<Map<String, dynamic>>> getConversations(
    String userId, {
    String type = 'primary',
  }) async {
    try {
      final uri = Uri.parse(
        '${AppConstants.messages}/conversations?userId=$userId&type=$type',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('Error getting conversations: $e');
    }
    return [];
  }

  /// Get pending message requests.
  Future<List<Map<String, dynamic>>> getMessageRequests(String userId) async {
    try {
      final uri = Uri.parse(
        '${AppConstants.messages}/requests?userId=$userId',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('Error getting message requests: $e');
    }
    return [];
  }

  // ── Request Management ─────────────────────────────────────────────────────

  /// Accept pending message request.
  Future<bool> acceptRequest({
    required String userId,
    String? conversationId,
    String? recipientId,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/accept');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': userId,
              'conversationId': conversationId,
              'recipientId': recipientId,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Error accepting request: $e');
    }
    return false;
  }

  /// Decline pending message request.
  Future<bool> declineRequest({
    required String userId,
    String? conversationId,
    String? recipientId,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/decline');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': userId,
              'conversationId': conversationId,
              'recipientId': recipientId,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Error declining request: $e');
    }
    return false;
  }

  // ── Thread & Messages ──────────────────────────────────────────────────────

  /// Get message thread history with recipient.
  Future<Map<String, dynamic>> getChatThread(
    String userId,
    String recipientId,
  ) async {
    try {
      final uri = Uri.parse(
        '${AppConstants.messages}/thread?userId=$userId&recipientId=$recipientId',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error getting chat thread: $e');
    }
    return {
      'recipient': {},
      'messages': [],
      'status': 'accepted',
      'recipientIsTyping': false,
    };
  }

  /// Send message or shared item to recipient.
  Future<Map<String, dynamic>?> sendMessage({
    required String senderId,
    required String recipientId,
    String? text,
    Map<String, dynamic>? sharedItem,
    String? replyToMessageId,
    Map<String, dynamic>? replyToMessage,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/send');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'senderId': senderId,
              'recipientId': recipientId,
              'text': text ?? '',
              'sharedItem': sharedItem,
              'replyToMessageId': replyToMessageId,
              'replyToMessage': replyToMessage,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200 || res.statusCode == 201) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
    return null;
  }

  /// Delete / unsend a message by its ID.
  Future<bool> deleteMessage({
    required String userId,
    required String messageId,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/$messageId');
      final res = await http
          .delete(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'userId': userId}),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (e) {
      debugPrint('Error deleting message: $e');
    }
    return false;
  }

  // ── Typing Status ──────────────────────────────────────────────────────────

  Future<void> sendTypingStatus({
    required String userId,
    required String recipientId,
    required bool isTyping,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/typing');
      await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': userId,
              'recipientId': recipientId,
              'isTyping': isTyping,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('sendTypingStatus error (ignored): $e');
    }
  }

  // ── Search ─────────────────────────────────────────────────────────────────

  /// Search real MongoDB users to message.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      // Try the messaging search endpoint first
      final uri = Uri.parse(
        '${AppConstants.messages}/search-users?q=${Uri.encodeComponent(query)}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('searchUsers via messages endpoint error: $e');
    }

    // Fallback: use the users search endpoint
    try {
      final uri = Uri.parse(
        '$baseUrl/api/users/search?q=${Uri.encodeComponent(query)}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> users = data is List ? data : (data['users'] ?? []);
        return users
            .cast<Map<String, dynamic>>()
            .map((u) => {
                  '_id': u['_id']?.toString() ?? u['handle'] ?? '',
                  'name': u['name'] ?? u['username'] ?? 'User',
                  'username': u['username'] ?? u['handle'] ?? '',
                  'avatar': u['avatar'] ?? u['profileImage'] ??
                      'https://i.pravatar.cc/150?u=${u['_id']}',
                  'isVerified': u['isVerified'] ?? false,
                  'bio': u['bio'] ?? '',
                })
            .toList();
      }
    } catch (e) {
      debugPrint('searchUsers via users endpoint error: $e');
    }
    return [];
  }

  // ── Read Receipts ──────────────────────────────────────────────────────────

  Future<void> markAsRead(String userId, String conversationId) async {
    try {
      final uri = Uri.parse('${AppConstants.messages}/read');
      await http
          .put(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': userId,
              'conversationId': conversationId,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Error marking read: $e');
    }
  }

  // ── Follow Requests (for Instagram-style message requests) ─────────────────

  /// Send a follow/message request to a user.
  Future<bool> sendFollowRequest({
    required String fromUserId,
    required String toUserId,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/users/$toUserId/follow');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'userHandle': fromUserId}),
          )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (e) {
      debugPrint('sendFollowRequest error: $e');
    }
    return false;
  }

  /// Check if [currentUser] follows [targetUser].
  Future<bool> isFollowing({
    required String currentUserId,
    required String targetUserId,
  }) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/users/$currentUserId/following'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> following = data is List ? data : (data['following'] ?? []);
        return following.any((f) =>
            f['_id']?.toString() == targetUserId ||
            f['handle']?.toString() == targetUserId);
      }
    } catch (e) {
      debugPrint('isFollowing error: $e');
    }
    return false;
  }
}
