// lib/widgets/cine_profile_avatar.dart
// ─────────────────────────────────────────────────────────────────────────────
// Shared profile avatar widget used by DirectMessagesScreen & ChatThreadScreen.
// Shows a gradient ring (cyan for verified, green for regular), an online dot,
// and a graceful fallback to a UI-Avatars initials image.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class CineProfileAvatar extends StatelessWidget {
  final String avatarUrl;
  final String name;
  final double radius;
  final bool isVerified;
  final bool isOnline;

  const CineProfileAvatar({
    super.key,
    required this.avatarUrl,
    required this.name,
    this.radius = 24,
    this.isVerified = false,
    this.isOnline = true,
  });

  @override
  Widget build(BuildContext context) {
    final String initial =
        (name.trim().isNotEmpty ? name.trim()[0] : 'U').toUpperCase();
    final String fallbackUrl =
        'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}&background=00F0FF&color=000000&bold=true&size=128';
    final String targetUrl =
        (avatarUrl.isNotEmpty && avatarUrl.startsWith('http'))
            ? avatarUrl
            : fallbackUrl;

    return Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isVerified
                  ? [const Color(0xFF00F0FF), const Color(0xFF7000FF)]
                  : [const Color(0xFF00FF88), const Color(0xFF00F0FF)],
            ),
            boxShadow: [
              BoxShadow(
                color: (isVerified
                        ? const Color(0xFF00F0FF)
                        : const Color(0xFF00FF88))
                    .withValues(alpha: 0.35),
                blurRadius: radius * 0.35,
              ),
            ],
          ),
          child: CircleAvatar(
            radius: radius,
            backgroundColor: const Color(0xFF151525),
            child: ClipOval(
              child: CachedNetworkImage(
                imageUrl: targetUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: const Color(0xFF151525),
                  child: Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: const Color(0xFF00F0FF),
                        fontWeight: FontWeight.bold,
                        fontSize: radius * 0.85,
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: const Color(0xFF1A1A2F),
                  child: Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: const Color(0xFF00F0FF),
                        fontWeight: FontWeight.bold,
                        fontSize: radius * 0.85,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (isOnline)
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: radius * 0.45,
              height: radius * 0.45,
              decoration: BoxDecoration(
                color: const Color(0xFF00FF88),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF07070B), width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
