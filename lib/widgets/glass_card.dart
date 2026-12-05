// lib/widgets/glass_card.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — Premium Glassmorphic Card Widget
// Reusable across all screens for a consistent stunning glass UI
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/core/theme_provider.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final double blurAmount;
  final Color? glowColor;
  final double glowIntensity;
  final List<Color>? borderGradientColors;
  final Color? fillColor;
  final VoidCallback? onTap;
  final bool showInnerHighlight;

  const GlassCard({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.borderRadius = 20,
    this.blurAmount = 24,
    this.glowColor,
    this.glowIntensity = 0.25,
    this.borderGradientColors,
    this.fillColor,
    this.onTap,
    this.showInnerHighlight = true,
  });

  @override
  Widget build(BuildContext context) {
    final glow = glowColor ?? CineColors.accentViolet;
    final gradientBorder = borderGradientColors ??
        [CineColors.accentViolet, CineColors.accentCyan];
    final fill = fillColor ?? CineColors.glassFill;

    final cardContent = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurAmount, sigmaY: blurAmount),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: Stack(
            children: [
              // Inner top-left highlight streak
              if (showInnerHighlight)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(borderRadius),
                      ),
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0.04),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              // Content
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );

    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        // Gradient border using gradient paint via gradient decoration
        gradient: LinearGradient(
          colors: gradientBorder
              .map((c) => c.withValues(alpha: 0.35))
              .toList(),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: glowIntensity * 0.6),
            blurRadius: 24,
            spreadRadius: -4,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: CineColors.accentCyan.withValues(alpha: glowIntensity * 0.15),
            blurRadius: 40,
            spreadRadius: -8,
          ),
        ],
      ),
      child: Padding(
        // Simulate border by adding 1px padding before the card content
        padding: const EdgeInsets.all(1),
        child: onTap != null
            ? GestureDetector(
                onTap: onTap,
                child: cardContent,
              )
            : cardContent,
      ),
    );
  }
}

// ─── Specialized Variants ────────────────────────────────────────────────────

/// Gold-accented glass card for featured/premium items
class GoldGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final VoidCallback? onTap;

  const GoldGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.borderRadius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      margin: margin,
      borderRadius: borderRadius,
      glowColor: CineColors.accentGold,
      glowIntensity: 0.3,
      borderGradientColors: [CineColors.accentGold, CineColors.accentViolet],
      onTap: onTap,
      child: child,
    );
  }
}

/// Cyan-accented glass card for info/data items
class CyanGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final VoidCallback? onTap;

  const CyanGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.borderRadius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      margin: margin,
      borderRadius: borderRadius,
      glowColor: CineColors.accentCyan,
      glowIntensity: 0.28,
      borderGradientColors: [CineColors.accentCyan, CineColors.accentViolet],
      onTap: onTap,
      child: child,
    );
  }
}

/// Minimal ghost glass card — very subtle, for secondary content
class GhostGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final VoidCallback? onTap;

  const GhostGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.margin = EdgeInsets.zero,
    this.borderRadius = 16,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      margin: margin,
      borderRadius: borderRadius,
      blurAmount: 16,
      glowIntensity: 0.1,
      fillColor: Colors.white.withValues(alpha: 0.04),
      borderGradientColors: [
        Colors.white.withValues(alpha: 0.15),
        Colors.white.withValues(alpha: 0.05),
      ],
      showInnerHighlight: false,
      onTap: onTap,
      child: child,
    );
  }
}
