// lib/services/notification_service.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — FCM Push Notification Service
// Handles: token registration · foreground banner · background system notif
//          in-app notification feed (fetch / mark-read / clear)
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/core/utils.dart';
import 'package:flutter_application_1/widgets/cine_notification_banner.dart';
import 'package:flutter_application_1/features/social/chat_thread_screen.dart';

// ── In-app Notification Data Model ───────────────────────────────────────────
class AppNotification {
  final String  id;
  final String  title;
  final String  body;
  final String  type;
  final String? imageUrl;
  final bool    isRead;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.imageUrl,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id:        j['_id']?.toString() ?? j['id']?.toString() ?? '',
    title:     j['title']    ?? '',
    body:      j['body']     ?? '',
    type:      j['type']     ?? 'system',
    imageUrl:  j['imageUrl'] as String?,
    isRead:    j['isRead']   ?? false,
    createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
  );
}

// ── Background handler (must be top-level function) ──────────────────────────
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  // If FCM already has a notification payload, Android automatically displays it.
  // Only display locally for data-only messages to prevent duplicate alerts.
  if (message.notification == null) {
    await NotificationService._showLocalNotification(message);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
class NotificationService {
  NotificationService._();

  static final _fcm   = FirebaseMessaging.instance;
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _localInitialized = false;

  // NavigatorKey — set this in main.dart for tap navigation
  static GlobalKey<NavigatorState>? navigatorKey;

  // ── Android notification channel ─────────────────────────────────────────
  static const _channel = AndroidNotificationChannel(
    'cinesocial_high',            // id
    'CineSocial Notifications',   // name
    description: 'Likes, follows, comments, trailers & more',
    importance: Importance.high,
    playSound: true,
  );

  // ── Initialize ────────────────────────────────────────────────────────────
  static Future<void> initialize() async {
    if (kIsWeb) {
      try {
        await _fcm.requestPermission(
          alert: true, badge: true, sound: true,
          provisional: false,
        );
        await registerToken();
        _fcm.onTokenRefresh.listen(_saveTokenToBackend);
        FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      } catch (e) {
        debugPrint('NotificationService web init warning: $e');
      }
      return;
    }

    try {
      // 1. Request permission
      await _fcm.requestPermission(
        alert: true, badge: true, sound: true,
        provisional: false,
      );

      // 2. Init local notifications
      await _initLocalNotifications();

      // 3. Register background handler
      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

      // 4. Foreground handler → show in-app banner
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // 5. Notification tap when app in background (not killed)
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      // 6. App opened from terminated state via notification
      final initial = await _fcm.getInitialMessage();
      if (initial != null) _handleNotificationTap(initial);

      // 7. Save FCM token to backend
      await registerToken();
      _fcm.onTokenRefresh.listen(_saveTokenToBackend);
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  static Future<void> _initLocalNotifications() async {
    if (_localInitialized || kIsWeb) return;
    try {
      final androidPlugin = _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);
      await androidPlugin?.requestNotificationsPermission();

      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        ),
      );
      await _local.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onLocalNotificationTap,
      );
      _localInitialized = true;
    } catch (e) {
      debugPrint('_initLocalNotifications error: $e');
    }
  }

  // ── Foreground: show custom in-app banner ─────────────────────────────────
  static void _onForegroundMessage(RemoteMessage message) {
    final ctx = navigatorKey?.currentContext;
    if (ctx == null) return;

    final data    = message.data;
    final notif   = message.notification;
    final title   = notif?.title ?? data['title'] ?? 'CineSocial';
    final body    = notif?.body  ?? data['body']  ?? '';
    final type    = data['type'] as String?;
    final imgUrl  = data['imageUrl'] as String?;

    CineNotificationBanner.show(
      ctx,
      CineNotificationData(
        title:    title,
        message:  body,
        imageUrl: imgUrl,
        type:     type,
        onTap:    () => _handleNotificationTap(message),
      ),
    );
  }

  // ── Background/terminated: show system notification ───────────────────────
  static Future<void> _showLocalNotification(RemoteMessage message) async {
    await _initLocalNotifications();
    final notif  = message.notification;
    final data   = message.data;
    final title  = notif?.title ?? data['title'] ?? 'CineSocial';
    final body   = notif?.body  ?? data['body']  ?? '';
    final payload = jsonEncode(data);

    await _local.show(
      message.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  // ── Handle notification tap → navigate (Bug #8 fix) ─────────────────────
  static void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final String? type = data['type'] as String?;
    debugPrint('Notification tapped: type=$type data=$data');

    if (type == 'message' || type == 'dm') {
      _navigateToChatThread(data);
    }
    // Future: add navigation for type == 'like', 'follow', etc.
  }

  /// Navigate to the chat thread for the sender of an FCM message notification.
  /// Expects FCM data payload keys: senderId, senderName, senderAvatar, (optional) isVerified.
  static void _navigateToChatThread(Map<String, dynamic> data) {
    final nav = navigatorKey?.currentState;
    if (nav == null) {
      debugPrint('navigatorKey not set — cannot navigate from notification');
      return;
    }
    final String senderId   = (data['senderId']   ?? '').toString();
    final String senderName = (data['senderName'] ?? 'User').toString();
    final String senderAvatar = (data['senderAvatar'] ?? '').toString();
    final bool isVerified   = data['isVerified'] == true || data['isVerified'] == 'true';

    if (senderId.isEmpty) return;

    nav.push(
      MaterialPageRoute(
        builder: (_) => ChatThreadScreen(
          currentUserId: data['recipientId']?.toString() ?? '',
          recipientId: senderId,
          recipientName: senderName,
          recipientAvatar: senderAvatar,
          isVerified: isVerified,
        ),
      ),
    );
  }

  static void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      final String? type = data['type'] as String?;
      debugPrint('Local notif tapped: type=$type');
      if (type == 'message' || type == 'dm') {
        _navigateToChatThread(data);
      }
    } catch (_) {}
  }

  // ── FCM Token registration ────────────────────────────────────────────────
  static Future<void> registerToken([String? handleOverride]) async {
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        debugPrint('FCM device token: $token');
        await _saveTokenToBackend(token, handleOverride);
      }
    } catch (e) {
      debugPrint('FCM registerToken error: $e');
    }
  }

  static Future<void> _saveTokenToBackend(String token, [String? handleOverride]) async {
    try {
      final prefs  = await SharedPreferences.getInstance();
      final handle = handleOverride ??
                     prefs.getString('userHandle') ??
                     prefs.getString('userName') ??
                     prefs.getString('userId') ??
                     'charan_official';

      final response = await http.post(
        Uri.parse('$baseUrl/api/users/fcm-token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'userHandle': handle, 'fcmToken': token}),
      );
      debugPrint('FCM token saved for $handle (status ${response.statusCode})');
    } catch (e) {
      debugPrint('FCM token save error: $e');
    }
  }

  // ── In-App Notification Feed ──────────────────────────────────────────────

  /// Fetch paginated in-app notifications for [userHandle].
  /// Returns a map with keys: notifications (List), unreadCount (int), page (int).
  static Future<Map<String, dynamic>> fetchNotifications(
    String userHandle, {
    int page  = 1,
    int limit = 30,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/notifications/$userHandle?page=$page&limit=$limit',
      );
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = data['notifications'] as List? ?? [];
        return {
          'notifications': rawList
              .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
              .toList(),
          'unreadCount': data['unreadCount'] ?? 0,
          'page':        data['page'] ?? page,
        };
      }
      debugPrint('fetchNotifications: status ${response.statusCode}');
      return {'notifications': <AppNotification>[], 'unreadCount': 0, 'page': page};
    } catch (e) {
      debugPrint('fetchNotifications error: $e');
      return {'notifications': <AppNotification>[], 'unreadCount': 0, 'page': page};
    }
  }

  /// Mark a single notification as read by its [notificationId].
  static Future<void> markAsRead(String notificationId) async {
    try {
      await http.patch(
        Uri.parse('$baseUrl/api/notifications/$notificationId/read'),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      debugPrint('markAsRead error: $e');
    }
  }

  /// Mark ALL notifications as read for [userHandle].
  static Future<void> markAllAsRead(String userHandle) async {
    try {
      await http.patch(
        Uri.parse('$baseUrl/api/notifications/$userHandle/read-all'),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      debugPrint('markAllAsRead error: $e');
    }
  }

  /// Delete all notifications for [userHandle].
  static Future<void> clearAll(String userHandle) async {
    try {
      await http.delete(
        Uri.parse('$baseUrl/api/notifications/$userHandle'),
      );
    } catch (e) {
      debugPrint('clearAll error: $e');
    }
  }

  // ── Helper: send a test notification locally (for testing only) ───────────
  static void testBanner(BuildContext context) {
    CineNotificationBanner.show(
      context,
      CineNotificationData(
        title: 'Ravi liked your post',
        message: 'Check out what Ravi thought about your review!',
        type: 'like',
        onTap: () {},
      ),
    );
  }
}
