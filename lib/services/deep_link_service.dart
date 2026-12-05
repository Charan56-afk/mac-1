// lib/services/deep_link_service.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — Universal Deep Linking & Smart App Link Router
// Handles: cinesocial:// and https://cinesocial.app deep links
// Routes to: Movies, Live Events, Direct Messages, Profiles, and Auth Callbacks
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/features/movies/movie_details_screen.dart';
import 'package:flutter_application_1/features/social/chat_thread_screen.dart';

class DeepLinkService {
  DeepLinkService._();

  static final AppLinks _appLinks = AppLinks();
  static StreamSubscription<Uri>? _linkSub;
  static GlobalKey<NavigatorState>? navigatorKey;

  // Track debounce to prevent duplicate launches on rapid fires
  static String? _lastHandledUri;
  static DateTime? _lastHandledTime;

  /// Initialize deep linking listeners
  static Future<void> initialize({required GlobalKey<NavigatorState> navKey}) async {
    navigatorKey = navKey;

    try {
      // 1. Cold start deep link (app was opened by tapping a link while closed)
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        debugPrint('[DeepLink] Cold start link: $initialUri');
        _handleUri(initialUri);
      }

      // 2. Warm start / foreground stream (app is already running)
      _linkSub = _appLinks.uriLinkStream.listen(
        (uri) {
          debugPrint('[DeepLink] In-app stream link: $uri');
          _handleUri(uri);
        },
        onError: (err) {
          debugPrint('[DeepLink] Stream error: $err');
        },
      );
      debugPrint('[DeepLink] Service initialized successfully');
    } catch (e) {
      debugPrint('[DeepLink] Initialization error: $e');
    }
  }

  /// Parse and route the URI
  static void _handleUri(Uri uri) async {
    final now = DateTime.now();
    final uriString = uri.toString();
    if (_lastHandledUri == uriString &&
        _lastHandledTime != null &&
        now.difference(_lastHandledTime!).inMilliseconds < 1200) {
      debugPrint('[DeepLink] Dropping duplicate rapid link: $uriString');
      return;
    }
    _lastHandledUri = uriString;
    _lastHandledTime = now;

    final scheme = uri.scheme.toLowerCase();
    final host   = uri.host.toLowerCase();
    final pathSegments = uri.pathSegments;

    debugPrint('[DeepLink] Routing URI: scheme=$scheme host=$host path=${uri.path} query=${uri.queryParameters}');

    // Handle cinesocial:// or https://cinesocial.app
    if (scheme != 'cinesocial' && !host.contains('cinesocial.app')) {
      return;
    }

    // Determine target resource
    String resource = '';
    String idOrHandle = '';

    if (scheme == 'cinesocial') {
      // e.g. cinesocial://movie/avatar3 OR cinesocial://movie?id=avatar3
      resource = host;
      if (pathSegments.isNotEmpty) {
        idOrHandle = pathSegments.first;
      } else {
        idOrHandle = uri.queryParameters['id'] ?? uri.queryParameters['handle'] ?? uri.queryParameters['userId'] ?? '';
      }
    } else {
      // e.g. https://cinesocial.app/movie/avatar3
      if (pathSegments.isNotEmpty) {
        resource = pathSegments.first;
        if (pathSegments.length > 1) {
          idOrHandle = pathSegments[1];
        } else {
          idOrHandle = uri.queryParameters['id'] ?? '';
        }
      }
    }

    final context = navigatorKey?.currentContext;
    final navState = navigatorKey?.currentState;

    if (navState == null || context == null) {
      // If UI is not ready yet, retry after short delay
      Future.delayed(const Duration(milliseconds: 600), () => _handleUri(uri));
      return;
    }

    // ── Route by resource ──
    switch (resource.toLowerCase()) {
      case 'movie':
      case 'movies':
        _openMovie(navState, idOrHandle, uri.queryParameters);
        break;

      case 'chat':
      case 'dm':
      case 'message':
        _openChat(navState, idOrHandle, uri.queryParameters);
        break;

      case 'login-success':
        _handleLoginCallback(context, uri);
        break;

      default:
        debugPrint('[DeepLink] Unhandled resource: $resource');
    }
  }

  static void _openMovie(NavigatorState nav, String movieId, Map<String, String> query) {
    final title = query['title'] ?? 'Movie Details';
    final poster = query['poster'] ?? 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=800';

    final ratingVal = double.tryParse(query['rating'] ?? '') ?? 8.8;

    final movieMap = {
      'id': movieId,
      'title': title,
      'poster': poster,
      'posterUrl': poster,
      'backdrop': poster,
      'rating': ratingVal,
      'synopsis': query['synopsis'] ?? 'Explore this feature presentation on CineSocial.',
      'genre': query['genre'] ?? 'Cinema',
    };

    nav.push(
      MaterialPageRoute(
        builder: (_) => MovieDetailsScreen(
          movie: movieMap,
          heroTag: 'deeplink_${movieId}_${DateTime.now().millisecondsSinceEpoch}',
        ),
      ),
    );
  }

  static void _openChat(NavigatorState nav, String recipientId, Map<String, String> query) async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getString('userId') ?? prefs.getString('userHandle') ?? 'current_user';
    final name = query['name'] ?? 'CineSocial Member';
    final avatar = query['avatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150';

    nav.push(
      MaterialPageRoute(
        builder: (_) => ChatThreadScreen(
          currentUserId: currentUserId,
          recipientId: recipientId,
          recipientName: name,
          recipientAvatar: avatar,
        ),
      ),
    );
  }

  static void _handleLoginCallback(BuildContext context, Uri uri) async {
    final name = uri.queryParameters['name'] ?? 'CineSocial Fan';
    final email = uri.queryParameters['email'] ?? '';
    final phone = uri.queryParameters['phone'] ?? '';

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('userName', name);
    await prefs.setString('userEmail', email);
    await prefs.setString('userPhone', phone);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Welcome back, $name! 🎬'),
          backgroundColor: const Color(0xFF00F0FF),
        ),
      );
    }
  }

  /// Helper to generate a sharable deep link for any movie or profile
  static String buildMovieShareLink({required String movieId, required String title}) {
    return 'https://cinesocial.app/movie/$movieId?title=${Uri.encodeComponent(title)}';
  }

  /// Dispose subscription
  static void dispose() {
    _linkSub?.cancel();
  }
}
