import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Verified Moment glass card — zero offscreen `Opacity` saveLayers, zero
/// scroll-blocking pointer-down `setState`, and crisp specular tint in both
/// Midnight Obsidian (Dark) and Editorial Daylight (Light) modes.
class DepthCard extends StatelessWidget {
  final Widget child;
  final double confidence;
  final bool cancelled;
  final bool isFocused;
  final bool liteMode;
  final Color accentColor;
  final String semanticsLabel;
  final VoidCallback? onTap;

  const DepthCard({
    super.key,
    required this.child,
    required this.confidence,
    required this.semanticsLabel,
    this.cancelled = false,
    this.isFocused = true,
    this.liteMode = false,
    this.accentColor = HelixTokens.evidence,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final conf = confidence.clamp(0.15, 1.0);
    final borderWidth = cancelled ? 1.0 : (1.0 + conf * 0.9);
    final borderAlpha = cancelled ? 0.28 : (isDark ? (0.30 + conf * 0.45) : (0.35 + conf * 0.40));

    final body = Padding(padding: const EdgeInsets.all(15), child: child);

    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      HelixTokens.bgGlass.withValues(alpha: cancelled ? 0.65 : 0.94),
                      HelixTokens.bgSurface.withValues(alpha: cancelled ? 0.60 : 0.88),
                    ]
                  : [
                      Colors.white,
                      cancelled ? const Color(0xFFF8FAFC) : const Color(0xFFF4FBF8),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: (cancelled ? HelixTokens.conflict : accentColor).withValues(alpha: borderAlpha),
              width: borderWidth,
            ),
            boxShadow: liteMode
                ? null
                : [
                    BoxShadow(
                      color: isDark
                          ? accentColor.withValues(alpha: cancelled ? 0.04 : (0.08 + conf * 0.12))
                          : const Color(0xFF0F172A).withValues(alpha: 0.05),
                      blurRadius: isDark ? 16 : 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            clipBehavior: Clip.antiAlias,
            child: onTap != null ? InkWell(onTap: onTap, child: body) : body,
          ),
        ),
      ),
    );
  }
}
