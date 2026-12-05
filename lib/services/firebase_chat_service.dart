// ignore_for_file: avoid_print
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// FirebaseChatService — Instagram-style real-time messaging via Firestore.
///
/// Firestore Schema:
///   /conversations/{convId}
///     participants       : List<String>      — sorted [uid1, uid2]
///     lastMessage        : Map               — {text, senderId, timestamp, isRead}
///     updatedAt          : Timestamp
///     typingUsers        : Map<String, bool> — { userId: true/false }
///     onlineUsers        : Map<String, bool> — { userId: true/false }
///     unreadCounts       : Map<String, int>  — { userId: unreadCount }
///
///   /conversations/{convId}/messages/{msgId}
///     senderId           : String
///     recipientId        : String
///     text               : String
///     sharedItem         : Map?
///     replyToMessage     : Map?
///     reactions          : Map<String, String>  — { userId: emoji }
///     status             : 'sent' | 'delivered' | 'seen'
///     createdAt          : Timestamp
///     isDeleted          : bool
/// ─────────────────────────────────────────────────────────────────────────────
class FirebaseChatService {
  static final FirebaseChatService _instance = FirebaseChatService._internal();
  factory FirebaseChatService() => _instance;
  FirebaseChatService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ── Ensure Firebase Anonymous Auth ────────────────────────────────────────

  /// Signs in anonymously to Firebase if not already signed in.
  /// This satisfies Firestore security rules that require request.auth != null.
  /// Safe to call multiple times — returns immediately if already signed in.
  Future<void> ensureSignedIn() async {
    try {
      if (_auth.currentUser == null) {
        await _auth.signInAnonymously();
        debugPrint('🔥 Firebase: Signed in anonymously (uid: ${_auth.currentUser?.uid})');
      }
    } catch (e) {
      debugPrint('Firebase anonymous sign-in error (ignored): $e');
    }
  }

  // ── Conversation ID helper ──────────────────────────────────────────────────

  /// Deterministic conversation ID — same pair always gets the same doc.
  String conversationId(String uid1, String uid2) {
    final sorted = [uid1, uid2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _db.collection('conversations');

  CollectionReference<Map<String, dynamic>> _messages(String convId) =>
      _conversations.doc(convId).collection('messages');

  // ── Get or Create Conversation ─────────────────────────────────────────────

  /// Ensures a conversation document exists between two users.
  Future<String> getOrCreateConversation(
    String currentUserId,
    String recipientId,
  ) async {
    final convId = conversationId(currentUserId, recipientId);
    final docRef = _conversations.doc(convId);
    final snap = await docRef.get();
    if (!snap.exists) {
      await docRef.set({
        'participants': [currentUserId, recipientId]..sort(),
        'lastMessage': null,
        'updatedAt': FieldValue.serverTimestamp(),
        'typingUsers': {},
        'onlineUsers': {},
        'unreadCounts': {currentUserId: 0, recipientId: 0},
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return convId;
  }

  // ── Streams ─────────────────────────────────────────────────────────────────

  /// Stream of all conversations for a user, sorted by most recent.
  Stream<List<Map<String, dynamic>>> conversationsStream(String userId) {
    return _conversations
        .where('participants', arrayContains: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final data = doc.data();
              data['_id'] = doc.id;
              // Resolve participants to a recipient map for UI
              final participants = (data['participants'] as List? ?? [])
                  .map((e) => e.toString())
                  .toList();
              final recipientId =
                  participants.firstWhere((p) => p != userId, orElse: () => '');
              data['recipientId'] = recipientId;
              return data;
            }).toList())
        .handleError((e) {
      debugPrint('conversationsStream error: $e');
      return <Map<String, dynamic>>[];
    });
  }

  /// Stream of messages in a conversation, ordered chronologically.
  Stream<List<Map<String, dynamic>>> messagesStream(String convId) {
    return _messages(convId)
        .orderBy('createdAt', descending: false)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map((doc) {
              final data = doc.data();
              data['_id'] = doc.id;
              data['_isPending'] = doc.metadata.hasPendingWrites;
              // Convert Timestamp → ISO String for UI compatibility
              // Handle pending writes where createdAt may be null
              if (data['createdAt'] is Timestamp) {
                data['createdAt'] =
                    (data['createdAt'] as Timestamp).toDate().toIso8601String();
              } else if (data['createdAt'] == null) {
                // Server timestamp not yet resolved — use current time so message
                // appears immediately rather than being sorted to the top.
                data['createdAt'] = DateTime.now().toIso8601String();
              }
              return data;
            }).toList())
        .handleError((e) {
      debugPrint('messagesStream error: $e');
      return <Map<String, dynamic>>[];
    });
  }

  /// Stream of typing users in a conversation.
  Stream<Map<String, bool>> typingStream(String convId) {
    return _conversations.doc(convId).snapshots().map((snap) {
      if (!snap.exists) return <String, bool>{};
      final data = snap.data() ?? {};
      final typing = data['typingUsers'] as Map<dynamic, dynamic>? ?? {};
      return typing.map((k, v) => MapEntry(k.toString(), v as bool? ?? false));
    }).handleError((e) {
      debugPrint('typingStream error: $e');
      return <String, bool>{};
    });
  }

  /// Stream of online users in a conversation.
  Stream<Map<String, bool>> onlineStream(String convId) {
    return _conversations.doc(convId).snapshots().map((snap) {
      if (!snap.exists) return <String, bool>{};
      final data = snap.data() ?? {};
      final online = data['onlineUsers'] as Map<dynamic, dynamic>? ?? {};
      return online.map((k, v) => MapEntry(k.toString(), v as bool? ?? false));
    }).handleError((e) {
      debugPrint('onlineStream error: $e');
      return <String, bool>{};
    });
  }

  // ── Send Message ────────────────────────────────────────────────────────────

  /// Sends a message and updates conversation metadata atomically.
  Future<String?> sendMessage({
    required String senderId,
    required String recipientId,
    String text = '',
    Map<String, dynamic>? sharedItem,
    Map<String, dynamic>? replyToMessage,
  }) async {
    try {
      final convId = await getOrCreateConversation(senderId, recipientId);

      // Add message to subcollection
      final msgRef = await _messages(convId).add({
        'senderId': senderId,
        'recipientId': recipientId,
        'text': text,
        'sharedItem': sharedItem,
        'replyToMessage': replyToMessage,
        'reactions': {},
        'status': 'sent',
        'createdAt': FieldValue.serverTimestamp(),
        'isDeleted': false,
      });

      // Update conversation metadata
      await _conversations.doc(convId).update({
        'lastMessage': {
          'text': text.isNotEmpty
              ? text
              : (sharedItem != null ? '📎 Attachment' : ''),
          'senderId': senderId,
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': false,
        },
        'updatedAt': FieldValue.serverTimestamp(),
        'unreadCounts.$recipientId': FieldValue.increment(1),
        'typingUsers.$senderId': false,
      });

      return msgRef.id;
    } catch (e) {
      debugPrint('sendMessage error: $e');
      return null;
    }
  }

  // ── Delete / Unsend Message ─────────────────────────────────────────────────

  /// Soft-deletes a message (sets isDeleted: true, clears text).
  Future<bool> deleteMessage({
    required String convId,
    required String messageId,
  }) async {
    try {
      await _messages(convId).doc(messageId).update({
        'isDeleted': true,
        'text': '',
        'sharedItem': null,
      });
      return true;
    } catch (e) {
      debugPrint('deleteMessage error: $e');
      return false;
    }
  }

  // ── Typing Status ───────────────────────────────────────────────────────────

  /// Sets or clears the typing flag for a user in a conversation.
  Future<void> setTyping({
    required String convId,
    required String userId,
    required bool isTyping,
  }) async {
    try {
      await _conversations.doc(convId).set(
        {'typingUsers': {userId: isTyping}},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('setTyping error (ignored): $e');
    }
  }

  // ── Online Presence ─────────────────────────────────────────────────────────

  /// Marks user as online/offline in all their conversations.
  Future<void> setOnline(String userId, bool isOnline) async {
    try {
      final convSnap = await _conversations
          .where('participants', arrayContains: userId)
          .get();
      final batch = _db.batch();
      for (final doc in convSnap.docs) {
        batch.set(
          doc.reference,
          {'onlineUsers': {userId: isOnline}},
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } catch (e) {
      debugPrint('setOnline error (ignored): $e');
    }
  }

  // ── Seen Receipts ───────────────────────────────────────────────────────────

  /// Marks all unseen messages from the other participant as 'seen'
  /// and resets unread count for currentUser.
  Future<void> markSeen({
    required String convId,
    required String currentUserId,
    required String otherUserId,
  }) async {
    try {
      await _conversations.doc(convId).update({
        'unreadCounts.$currentUserId': 0,
        'lastMessage.isRead': true,
      });

      final unread = await _messages(convId)
          .where('senderId', isEqualTo: otherUserId)
          .where('status', whereIn: ['sent', 'delivered'])
          .get();

      if (unread.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final doc in unread.docs) {
          batch.update(doc.reference, {'status': 'seen'});
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('markSeen error (ignored): $e');
    }
  }

  /// Marks messages as 'delivered' when recipient is in the app.
  Future<void> markDelivered({
    required String convId,
    required String otherUserId,
  }) async {
    try {
      final sent = await _messages(convId)
          .where('senderId', isEqualTo: otherUserId)
          .where('status', isEqualTo: 'sent')
          .get();

      if (sent.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final doc in sent.docs) {
          batch.update(doc.reference, {'status': 'delivered'});
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('markDelivered error (ignored): $e');
    }
  }

  // ── Reactions ───────────────────────────────────────────────────────────────

  /// Toggle a reaction emoji on a message.
  Future<void> toggleReaction({
    required String convId,
    required String messageId,
    required String userId,
    required String emoji,
  }) async {
    try {
      final docRef = _messages(convId).doc(messageId);
      final snap = await docRef.get();
      if (!snap.exists) return;

      final reactions =
          Map<String, dynamic>.from(snap.data()?['reactions'] ?? {});

      if (reactions[userId] == emoji) {
        reactions.remove(userId);
      } else {
        reactions[userId] = emoji;
      }

      await docRef.update({'reactions': reactions});
    } catch (e) {
      debugPrint('toggleReaction error: $e');
    }
  }

  // ── Unread Count ────────────────────────────────────────────────────────────

  /// Returns unread count for a user in a conversation.
  Future<int> getUnreadCount(String convId, String userId) async {
    try {
      final snap = await _conversations.doc(convId).get();
      if (!snap.exists) return 0;
      final counts = snap.data()?['unreadCounts'] as Map? ?? {};
      return (counts[userId] ?? 0) as int;
    } catch (e) {
      return 0;
    }
  }

  // ── Seed CineSocial Official ────────────────────────────────────────────────

  /// Seeds the CineSocial Official welcome conversation in Firestore
  /// if it doesn't exist yet.
  Future<void> seedCineSocialOfficialIfNeeded(String currentUserId) async {
    try {
      const botId = 'cinesocial_official';
      final convId = conversationId(currentUserId, botId);
      final snap = await _conversations.doc(convId).get();
      if (snap.exists) return;

      await _conversations.doc(convId).set({
        'participants': [currentUserId, botId]..sort(),
        'lastMessage': {
          'text': 'Welcome to CineSocial! 🎬',
          'senderId': botId,
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': false,
        },
        'updatedAt': FieldValue.serverTimestamp(),
        'typingUsers': {},
        'onlineUsers': {botId: true},
        'unreadCounts': {currentUserId: 3, botId: 0},
        'createdAt': FieldValue.serverTimestamp(),
      });

      final now = Timestamp.now();
      final batch = _db.batch();

      batch.set(_messages(convId).doc('msg_cs_1'), {
        'senderId': botId,
        'recipientId': currentUserId,
        'text':
            'Welcome to CineSocial! 🎬 Explore movies, share photos/videos, and chat live with fellow fans.',
        'sharedItem': null,
        'replyToMessage': null,
        'reactions': {},
        'status': 'delivered',
        'createdAt': Timestamp.fromDate(
            now.toDate().subtract(const Duration(minutes: 5))),
        'isDeleted': false,
      });

      batch.set(_messages(convId).doc('msg_cs_2'), {
        'senderId': botId,
        'recipientId': currentUserId,
        'text': 'Check out this trending epic blockbuster in theaters now! 👇',
        'sharedItem': {
          'itemType': 'movie',
          'itemId': 'm_kalki',
          'title': 'Kalki 2898 AD',
          'image':
              'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=500',
        },
        'replyToMessage': null,
        'reactions': {},
        'status': 'delivered',
        'createdAt': Timestamp.fromDate(
            now.toDate().subtract(const Duration(minutes: 3))),
        'isDeleted': false,
      });

      batch.set(_messages(convId).doc('msg_cs_3'), {
        'senderId': botId,
        'recipientId': currentUserId,
        'text':
            'Type a message, tap the camera icon to send photos/videos, or share any movie from the home feed!',
        'sharedItem': null,
        'replyToMessage': null,
        'reactions': {},
        'status': 'delivered',
        'createdAt': Timestamp.fromDate(
            now.toDate().subtract(const Duration(minutes: 1))),
        'isDeleted': false,
      });

      await batch.commit();
    } catch (e) {
      debugPrint('seedCineSocialOfficialIfNeeded error: $e');
    }
  }
}
