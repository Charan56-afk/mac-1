import 'dart:math' as math;
import 'package:flutter/material.dart';

enum CineShareIconStyle {
  standardShare,   // Classic 3-node connected share icon (Universal & Clean)
  iosBoxArrow,     // Sleek iOS-style arrow popping out of box
  paperPlaneTrail, // 45-degree angled motion paper plane
  sparkleNode,     // Glowing network node with sparkle accent
  forwardArrowGlow, // Forward arrow with gradient background
}

class CineCustomShareIcon extends StatefulWidget {
  final double size;
  final Color color;
  final CineShareIconStyle style;
  final bool enableGlow;
  final VoidCallback? onTap;

  const CineCustomShareIcon({
    super.key,
    this.size = 20,
    this.color = const Color(0xFF00F0FF),
    this.style = CineShareIconStyle.standardShare,
    this.enableGlow = true,
    this.onTap,
  });

  @override
  State<CineCustomShareIcon> createState() => _CineCustomShareIconState();
}

class _CineCustomShareIconState extends State<CineCustomShareIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget iconWidget;

    switch (widget.style) {
      case CineShareIconStyle.standardShare:
        iconWidget = Icon(
          Icons.share_rounded,
          size: widget.size,
          color: widget.color,
        );
        break;

      case CineShareIconStyle.iosBoxArrow:
        iconWidget = Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Icon(
              Icons.ios_share_rounded,
              size: widget.size,
              color: widget.color,
            ),
            if (widget.enableGlow)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: widget.color,
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
        break;

      case CineShareIconStyle.paperPlaneTrail:
        iconWidget = Transform.rotate(
          angle: -math.pi / 12,
          child: Icon(
            Icons.send_rounded,
            size: widget.size * 0.9,
            color: widget.color,
          ),
        );
        break;

      case CineShareIconStyle.sparkleNode:
        iconWidget = Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.hub_rounded,
              size: widget.size,
              color: widget.color,
            ),
            Icon(
              Icons.auto_awesome_rounded,
              size: widget.size * 0.5,
              color: Colors.white,
            ),
          ],
        );
        break;

      case CineShareIconStyle.forwardArrowGlow:
        iconWidget = Container(
          padding: EdgeInsets.all(widget.size * 0.2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                widget.color.withValues(alpha: 0.25),
                widget.color.withValues(alpha: 0.05),
              ],
            ),
            border: Border.all(
              color: widget.color.withValues(alpha: 0.4),
              width: 1,
            ),
          ),
          child: Icon(
            Icons.shortcut_rounded,
            size: widget.size * 0.8,
            color: widget.color,
          ),
        );
        break;
    }

    Widget content = Container(
      decoration: widget.enableGlow
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.25),
                  blurRadius: widget.size * 0.6,
                  spreadRadius: 1,
                ),
              ],
            )
          : null,
      child: iconWidget,
    );

    if (widget.onTap != null) {
      return GestureDetector(
        onTap: widget.onTap,
        child: content,
      );
    }

    return content;
  }
}
