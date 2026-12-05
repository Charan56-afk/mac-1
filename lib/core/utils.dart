import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'; // For PointerDeviceKind
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_application_1/core/app_config.dart';

// --- CACHING UTILITY ---
class CacheUtility {
  static final Map<String, String> _ytUrlCache = {};

  static Future<void> saveToCache(String key, dynamic data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, json.encode(data));
  }

  static Future<dynamic> getFromCache(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final String? cachedData = prefs.getString(key);
    if (cachedData != null) {
      return json.decode(cachedData);
    }
    return null;
  }

  static void cacheYtUrl(String originalUrl, String resolvedUrl) {
    _ytUrlCache[originalUrl] = resolvedUrl;
  }

  static String? getCachedYtUrl(String originalUrl) {
    return _ytUrlCache[originalUrl];
  }

  // --- PROFILE DATA ---
  static Future<void> saveProfileData(Map<String, String> data) async {
    final prefs = await SharedPreferences.getInstance();
    for (final entry in data.entries) {
      await prefs.setString('profile_${entry.key}', entry.value);
    }
  }

  static Future<String?> getProfileValue(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('profile_$key');
  }

  // --- VERIFICATION STATE ---
  static Future<bool> isUserVerified() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('is_verified') ?? false;
  }

  static Future<void> setUserVerified(bool status) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_verified', status);
  }

  // --- AVATAR RESOLVER ---
  static ImageProvider getAvatarProvider(String? url) {
    if (url == null || url.isEmpty) {
      return const NetworkImage('https://i.pravatar.cc/150?img=12');
    }

    final resolved = resolveUrl(url);
    if (resolved.startsWith('http') || (kIsWeb && resolved.startsWith('blob:'))) {
      return NetworkImage(resolved);
    }

    // Support Base64 Data URI
    if (resolved.startsWith('data:image')) {
      try {
        final base64String = resolved.split(',').last;
        return MemoryImage(base64Decode(base64String));
      } catch (e) {
        debugPrint('Error decoding base64 avatar: $e');
      }
    }

    // Handle local file path for Mobile/Desktop
    if (!kIsWeb) {
      try {
        final file = File(url);
        if (file.existsSync()) {
          return FileImage(file);
        }
      } catch (e) {
        debugPrint('Error loading local avatar: $e');
      }
    }

    return const NetworkImage('https://i.pravatar.cc/150?img=12');
  }
}

// --- GLOBAL SERVER URL HELPER ---
String get serverIp {
  return AppConfig.serverHost;
}

String get baseUrl {
  return 'http://$serverIp:5050';
}

String resolveUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  if (url.startsWith('http') || url.startsWith('data:') || url.startsWith('blob:') || url.startsWith('asset:')) {
    return url;
  }
  final cleanUrl = url.startsWith('/') ? url : '/$url';
  return '$baseUrl$cleanUrl';
}

Map<String, dynamic> resolvePostUrls(Map<String, dynamic> post) {
  final resolved = Map<String, dynamic>.from(post);
  
  if (resolved['userAvatar'] != null) {
    resolved['userAvatar'] = resolveUrl(resolved['userAvatar'].toString());
  }
  
  if (resolved['videoUrl'] != null) {
    resolved['videoUrl'] = resolveUrl(resolved['videoUrl'].toString());
  }

  if (resolved['thumbnailUrl'] != null) {
    resolved['thumbnailUrl'] = resolveUrl(resolved['thumbnailUrl'].toString());
  }

  if (resolved['images'] != null) {
    final List<dynamic> imgs = resolved['images'];
    resolved['images'] = imgs.map((img) => resolveUrl(img.toString())).toList();
  }

  if (resolved['commentsList'] != null) {
    final List<dynamic> comments = resolved['commentsList'];
    resolved['commentsList'] = comments.map((c) {
      if (c is Map) {
        final commentMap = Map<String, dynamic>.from(c);
        if (commentMap['userAvatar'] != null) {
          commentMap['userAvatar'] = resolveUrl(commentMap['userAvatar'].toString());
        }
        return commentMap;
      }
      return c;
    }).toList();
  }

  return resolved;
}

// --- TIME UTILITY ---
class TimeUtility {
  static String getTimeAgo(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'unknown';

    try {
      final DateTime date = DateTime.parse(dateString);
      final Duration diff = DateTime.now().difference(date);

      if (diff.inSeconds < 60) {
        return 'just now';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes}m ago';
      } else if (diff.inHours < 24) {
        return '${diff.inHours}h ago';
      } else if (diff.inDays < 7) {
        return '${diff.inDays}d ago';
      } else {
        return '${(diff.inDays / 7).floor()}w ago';
      }
    } catch (e) {
      // Fallback if parsing fails (e.g., if backend sends an old format string)
      return dateString;
    }
  }
}

// --- GLOBAL FRIENDS LIST ---
final List<Map<String, String>> globalFriendsList = [
  {"name": "Mahesh Babu", "avatar": "https://i.pravatar.cc/150?img=1"},
  {"name": "NTR", "avatar": "https://i.pravatar.cc/150?img=2"},
  {"name": "Allu Arjun", "avatar": "https://i.pravatar.cc/150?img=3"},
  {"name": "Ram Charan", "avatar": "https://i.pravatar.cc/150?img=4"},
  {"name": "Prabhas", "avatar": "https://i.pravatar.cc/150?img=5"},
];

// --- CUSTOM SCROLL BEHAVIOR ---
// Ensures mouse drag works on web/desktop (prevents "stuck" carousels)
class AppScrollBehavior extends ScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
  };
}

// --- USER ACTIVITY NOTIFIER ---
/// Global singleton that notifies when the current user's social activity
/// changes (like, bookmark, comment, repost). The ProfileScreen listens
/// to this so it can instantly refresh its Likes / Bookmarks / Comments tabs
/// without the user having to pull-to-refresh.
class UserActivityNotifier extends ChangeNotifier {
  UserActivityNotifier._internal();
  static final UserActivityNotifier instance = UserActivityNotifier._internal();

  /// Call this whenever the user likes, unlikes, bookmarks, unbookmarks,
  /// comments, or reposts any post.
  void notifyChanged() {
    debugPrint('[UserActivityNotifier] activity changed — notifying listeners');
    notifyListeners();
  }
}

