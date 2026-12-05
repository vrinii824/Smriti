import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// CONFLICT fractured card.
///
/// Visibly cracked coral-red/amber fracture seam + glowing beacon, using
/// [InkWell] only when [onTap] is provided so child buttons (like Override
/// Policy) ALWAYS receive taps on the first press with zero interference.
class FracturedCard extends StatelessWidget {
  final Widget child;
  final String semanticsLabel;
  final bool overridden;
  final bool liteMode;
  final Color? accentColor;
  final VoidCallback? onTap;

  const FracturedCard({
    super.key,
    required this.child,
    required this.semanticsLabel,
    this.overridden = false,
    this.liteMode = false,
    this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = overridden ? HelixTokens.accent : (accentColor ?? HelixTokens.conflict);

    final content = Stack(
      children: [
        if (!overridden)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _FractureSeamPainter(color: accent)),
            ),
          ),
        if (!overridden)
          Positioned(
            top: 12,
            right: 12,
            child: IgnorePointer(
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                  boxShadow: [
                    BoxShadow(color: accent.withValues(alpha: 0.75), blurRadius: 10, spreadRadius: 2),
                  ],
                ),
              ),
            ),
          ),
        Padding(padding: const EdgeInsets.all(15), child: child),
      ],
    );

    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HelixTokens.rLg),
          gradient: LinearGradient(
            colors: isDark
                ? [HelixTokens.bgGlass, accent.withValues(alpha: 0.14)]
                : [Colors.white.withValues(alpha: 0.96), accent.withValues(alpha: 0.09)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.4),
          boxShadow: liteMode
              ? null
              : [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.20),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(HelixTokens.rLg),
          clipBehavior: Clip.antiAlias,
          child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
        ),
      ),
    );
  }
}

class _FractureSeamPainter extends CustomPainter {
  final Color color;
  const _FractureSeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = HelixTokens.inferred.withValues(alpha: 0.35)
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final crack = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter;

    final p = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.68, size.height * 0.14)
      ..lineTo(size.width * 0.63, size.height * 0.25)
      ..lineTo(size.width * 0.74, size.height * 0.38)
      ..lineTo(size.width * 0.82, size.height * 0.34)
      ..lineTo(size.width, size.height * 0.46);

    canvas.drawPath(p, glow);
    canvas.drawPath(p, crack);
  }

  @override
  bool shouldRepaint(covariant _FractureSeamPainter old) => old.color != color;
}
