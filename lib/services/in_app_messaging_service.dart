// lib/services/in_app_messaging_service.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — Firebase In-App Messaging Service
// Manages contextual promotional popups, banners & campaigns from Firebase Console
// ─────────────────────────────────────────────────────────────────────────────

import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:flutter/foundation.dart';

class InAppMessagingService {
  InAppMessagingService._();
  static final FirebaseInAppMessaging _fiam = FirebaseInAppMessaging.instance;

  static Future<void> initialize() async {
    if (kIsWeb) return; // In-app messaging is native mobile only
    try {
      await _fiam.setAutomaticDataCollectionEnabled(true);
      await _fiam.setMessagesSuppressed(false);
      debugPrint('[FIAM] Firebase In-App Messaging initialized successfully');
    } catch (e) {
      debugPrint('[FIAM] Error initializing In-App Messaging: $e');
    }
  }

  /// Trigger custom event for contextual in-app campaigns
  /// e.g. 'view_trailer', 'live_event_joined', 'ticket_booking_opened'
  static Future<void> triggerEvent(String eventName) async {
    if (kIsWeb) return;
    try {
      await _fiam.triggerEvent(eventName);
      debugPrint('[FIAM] Event triggered: $eventName');
    } catch (e) {
      debugPrint('[FIAM] Trigger event error: $e');
    }
  }

  /// Temporarily suppress popups during sensitive screens (e.g. video playback or checkout)
  static Future<void> setSuppressed(bool suppressed) async {
    if (kIsWeb) return;
    try {
      await _fiam.setMessagesSuppressed(suppressed);
    } catch (e) {
      debugPrint('[FIAM] Set suppressed error: $e');
    }
  }
}
