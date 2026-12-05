// lib/widgets/cine_notification_banner.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — iOS-style sliding notification banner
// Slides in from top, auto-dismisses after 4 s, tap-navigable
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_application_1/core/theme_provider.dart';

// ── Public model ──────────────────────────────────────────────────────────────
class CineNotificationData {
  final String title;
  final String message;
  final String? imageUrl;        // sender avatar / movie poster
  final String? type;            // 'like' | 'follow' | 'comment' | 'trailer' | 'dm'
  final VoidCallback? onTap;

  const CineNotificationData({
    required this.title,
    required this.message,
    this.imageUrl,
    this.type,
    this.onTap,
  });
}

// ── Static helper to show the banner ─────────────────────────────────────────
class CineNotificationBanner {
  static OverlayEntry? _current;

  static void show(BuildContext context, CineNotificationData data) {
    _current?.remove();
    _current = null;

    final entry = OverlayEntry(
      builder: (_) => _BannerWidget(
        data: data,
        onDismiss: () {
          _current?.remove();
          _current = null;
        },
      ),
    );

    _current = entry;
    Overlay.of(context).insert(entry);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Internal banner widget
// ─────────────────────────────────────────────────────────────────────────────
class _BannerWidget extends StatefulWidget {
  final CineNotificationData data;
  final VoidCallback onDismiss;
  const _BannerWidget({required this.data, required this.onDismiss});

  @override
  State<_BannerWidget> createState() => _BannerWidgetState();
}

class _BannerWidgetState extends State<_BannerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset>   _slide;
  late Animation<double>   _fade;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));

    _slide = Tween<Offset>(
            begin: const Offset(0, -1.5), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));

    _fade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(
            parent: _ctrl,
            curve: const Interval(0.0, 0.5, curve: Curves.easeOut)));

    _ctrl.forward();

    // Auto-dismiss after 4 seconds
    Future.delayed(const Duration(seconds: 4), _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted || _ctrl.status == AnimationStatus.reverse) return;
    await _ctrl.reverse();
    widget.onDismiss();
  }

  IconData _typeIcon() {
    switch (widget.data.type) {
      case 'like':    return Icons.favorite_rounded;
      case 'follow':  return Icons.person_add_rounded;
      case 'comment': return Icons.chat_bubble_rounded;
      case 'mention': return Icons.alternate_email_rounded;
      case 'dm':      return Icons.mail_rounded;
      case 'trailer': return Icons.movie_rounded;
      default:        return Icons.notifications_rounded;
    }
  }

  Color _typeColor() {
    switch (widget.data.type) {
      case 'like':    return CineColors.accentCoral;
      case 'follow':  return CineColors.accentNebula;
      case 'comment': return CineColors.accentIce;
      case 'mention': return CineColors.accentStar;
      case 'dm':      return CineColors.accentNebula;
      case 'trailer': return CineColors.accentEmber;
      default:        return CineColors.accentIce;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final timeStr = DateFormat('h:mm a').format(DateTime.now());
    final iconColor = _typeColor();

    return Positioned(
      top: topPad + 12,
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: GestureDetector(
            onTap: () {
              _dismiss();
              widget.data.onTap?.call();
            },
            onVerticalDragEnd: (d) {
              if (d.primaryVelocity != null && d.primaryVelocity! < 0) _dismiss();
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1A2E).withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: iconColor.withValues(alpha: 0.25),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: iconColor.withValues(alpha: 0.12),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [

                      // ── App icon / avatar ─────────────────────────────
                      _AvatarOrIcon(
                        imageUrl: widget.data.imageUrl,
                        icon: _typeIcon(),
                        iconColor: iconColor,
                      ),

                      const SizedBox(width: 12),

                      // ── Title + Message ───────────────────────────────
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.data.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.sora(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.data.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.sora(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.60),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 10),

                      // ── Time ──────────────────────────────────────────
                      Text(
                        timeStr,
                        style: GoogleFonts.sora(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.35),
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Left icon: avatar image if available, otherwise typed icon badge
// ─────────────────────────────────────────────────────────────────────────────
class _AvatarOrIcon extends StatelessWidget {
  final String? imageUrl;
  final IconData icon;
  final Color iconColor;

  const _AvatarOrIcon({
    this.imageUrl,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        children: [
          // Main avatar or app-icon placeholder
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: imageUrl != null && imageUrl!.isNotEmpty
                ? Image.network(
                    imageUrl!,
                    width: 44, height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallbackBox(iconColor),
                  )
                : _fallbackBox(iconColor),
          ),
          // Small type badge bottom-right
          Positioned(
            bottom: 0, right: 0,
            child: Container(
              width: 18, height: 18,
              decoration: BoxDecoration(
                color: iconColor,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1C1A2E), width: 1.5),
              ),
              child: Icon(icon, size: 10, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackBox(Color color) {
    return Container(
      width: 44, height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
