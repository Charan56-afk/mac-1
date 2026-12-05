// lib/widgets/cine_dialog.dart
// ─────────────────────────────────────────────────────────────────────────────
// CineSocial — Reusable iOS-style Action Sheet & Alert Dialogs
// Matches CineColors design system
// Usage:
//   CineDialog.showActionSheet(context, title: ..., actions: [...])
//   CineDialog.showError(context, message: ...)
//   CineDialog.showConfirm(context, title: ..., onConfirm: () {})
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_1/core/theme_provider.dart';

// ── Action model ──────────────────────────────────────────────────────────────
class CineAction {
  final String label;
  final VoidCallback? onTap;
  final CineActionStyle style;

  const CineAction({
    required this.label,
    this.onTap,
    this.style = CineActionStyle.normal,
  });
}

enum CineActionStyle { normal, destructive, highlighted }

// ── Main dialog utility class ─────────────────────────────────────────────────
class CineDialog {

  // ── 1. Action sheet (like the screenshot) ────────────────────────────────
  static Future<void> showActionSheet(
    BuildContext context, {
    required String title,
    String? message,
    required List<CineAction> actions,
    bool showCancel = true,
  }) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 320),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(
          scale: Tween<double>(begin: 0.82, end: 1.0).animate(curved),
          child: FadeTransition(opacity: anim, child: child),
        );
      },
      pageBuilder: (ctx, _, _) => _CineActionSheet(
        title: title,
        message: message,
        actions: actions,
        showCancel: showCancel,
      ),
    );
  }

  // ── 2. Error dialog ───────────────────────────────────────────────────────
  static Future<void> showError(
    BuildContext context, {
    String title = 'Something went wrong',
    required String message,
    String dismissLabel = 'OK',
    VoidCallback? onDismiss,
  }) {
    return showActionSheet(
      context,
      title: title,
      message: message,
      actions: [
        CineAction(
          label: dismissLabel,
          style: CineActionStyle.highlighted,
          onTap: onDismiss,
        ),
      ],
      showCancel: false,
    );
  }

  // ── 3. Confirm / Destructive dialog ──────────────────────────────────────
  static Future<void> showConfirm(
    BuildContext context, {
    required String title,
    String? message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    required VoidCallback onConfirm,
    bool destructive = false,
  }) {
    return showActionSheet(
      context,
      title: title,
      message: message,
      actions: [
        CineAction(
          label: confirmLabel,
          style: destructive ? CineActionStyle.destructive : CineActionStyle.highlighted,
          onTap: onConfirm,
        ),
      ],
      showCancel: true,
    );
  }

  // ── 4. Success / Info dialog ──────────────────────────────────────────────
  static Future<void> showSuccess(
    BuildContext context, {
    String title = 'Success',
    required String message,
    VoidCallback? onDismiss,
  }) {
    return showActionSheet(
      context,
      title: title,
      message: message,
      actions: [
        CineAction(
          label: 'Great!',
          style: CineActionStyle.highlighted,
          onTap: onDismiss,
        ),
      ],
      showCancel: false,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Internal Widget — the actual sheet UI
// ─────────────────────────────────────────────────────────────────────────────
class _CineActionSheet extends StatelessWidget {
  final String title;
  final String? message;
  final List<CineAction> actions;
  final bool showCancel;

  const _CineActionSheet({
    required this.title,
    this.message,
    required this.actions,
    required this.showCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Material(
          color: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                decoration: BoxDecoration(
                  color: CineColors.bgElevated.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: CineColors.glassBorder.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 40,
                      spreadRadius: 0,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: CineColors.accentNebula.withValues(alpha: 0.08),
                      blurRadius: 60,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [

                    // ── Title + Message block ─────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                      child: Column(
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.sora(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                          if (message != null) ...[
                            const SizedBox(height: 7),
                            Text(
                              message!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.sora(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.55),
                                height: 1.45,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ── Divider ───────────────────────────────────────────
                    Container(
                      height: 0.5,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),

                    // ── Action buttons ────────────────────────────────────
                    ...actions.asMap().entries.map((entry) {
                      final i      = entry.key;
                      final action = entry.value;
                      final isLast = i == actions.length - 1;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ActionButton(action: action),
                          if (!isLast)
                            Container(
                              height: 0.5,
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                        ],
                      );
                    }),

                    // ── Cancel button ─────────────────────────────────────
                    if (showCancel) ...[
                      Container(height: 0.5,
                          color: Colors.white.withValues(alpha: 0.10)),
                      _ActionButton(
                        action: CineAction(
                          label: 'Cancel',
                          style: CineActionStyle.normal,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        isCancel: true,
                      ),
                    ],

                  ],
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
// Individual action button row
// ─────────────────────────────────────────────────────────────────────────────
class _ActionButton extends StatefulWidget {
  final CineAction action;
  final bool isCancel;
  const _ActionButton({required this.action, this.isCancel = false});

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  Color get _textColor {
    switch (widget.action.style) {
      case CineActionStyle.destructive:
        return CineColors.accentCoral;
      case CineActionStyle.highlighted:
        return CineColors.accentNebula;
      case CineActionStyle.normal:
        return widget.isCancel
            ? Colors.white.withValues(alpha: 0.5)
            : Colors.white;
    }
  }

  FontWeight get _fontWeight {
    if (widget.isCancel) return FontWeight.w500;
    if (widget.action.style == CineActionStyle.highlighted) return FontWeight.w700;
    if (widget.action.style == CineActionStyle.destructive) return FontWeight.w600;
    return FontWeight.w500;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        Navigator.of(context).pop();
        widget.action.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 52,
        width: double.infinity,
        decoration: BoxDecoration(
          color: _pressed
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.transparent,
        ),
        alignment: Alignment.center,
        child: Text(
          widget.action.label,
          style: GoogleFonts.sora(
            fontSize: 15,
            fontWeight: _fontWeight,
            color: _textColor,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}
