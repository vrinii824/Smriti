import 'package:flutter/material.dart';

import '../depth_math.dart';
import '../theme/tokens.dart';

/// DIRECT EVIDENCE crystal frosted-glass card.
///
/// Uses [Listener] (not [GestureDetector]) for the 3D finger tilt so taps and
/// scroll gestures are NEVER stolen or delayed, and uses fast GPU-native
/// glass gradients + stacked 3D shadows for 60fps smoothness on emulators.
class DepthCard extends StatefulWidget {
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
  State<DepthCard> createState() => _DepthCardState();
}

class _DepthCardState extends State<DepthCard> {
  double _rx = 0;
  double _ry = 0;
  bool _pressed = false;

  void _tilt(Offset pos, Size size) {
    if (widget.liteMode || size.width <= 0 || size.height <= 0) return;
    final dx = ((pos.dx / size.width) - 0.5) * 2;
    final dy = ((pos.dy / size.height) - 0.5) * 2;
    setState(() {
      _ry = dx * HelixTokens.maxTiltRad * 0.7;
      _rx = -dy * HelixTokens.maxTiltRad * 0.7;
      _pressed = true;
    });
  }

  void _reset() {
    if (_rx == 0 && _ry == 0 && !_pressed) return;
    setState(() {
      _rx = 0;
      _ry = 0;
      _pressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduceMotion;
    final conf = widget.confidence.clamp(0.1, 1.0);
    // Visually encode confidence: high conf = strong glow, thick border, full opacity;
    // low/cancelled = thin border, dimmed opacity.
    final cardAlpha = widget.cancelled ? 0.54 : (0.58 + 0.42 * conf);
    final thickness = widget.cancelled ? 1.5 : (1.5 + conf * 6.0);
    final borderWidth = widget.cancelled ? 0.9 : (0.9 + conf * 1.5);
    final glowAlpha = widget.cancelled ? 0.06 : (0.08 + conf * 0.34);

    final body = Stack(
      children: [
        Positioned(
          top: -28,
          left: -20,
          child: IgnorePointer(
            child: Container(
              width: 150,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: isDark ? 0.11 : 0.50),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(15), child: widget.child),
      ],
    );

    return Semantics(
      label: widget.semanticsLabel,
      button: widget.onTap != null,
      child: Opacity(
        opacity: cardAlpha,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null) _tilt(box.globalToLocal(e.position), box.size);
          },
          onPointerUp: (_) => _reset(),
          onPointerCancel: (_) => _reset(),
          child: AnimatedContainer(
            duration: HelixTokens.motionFast,
            curve: HelixTokens.easeOut,
            transform: lite
                ? Matrix4.identity()
                : tiltMatrix(rx: _rx, ry: _ry, scale: _pressed ? 0.99 : 1.0),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(HelixTokens.rLg),
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        HelixTokens.bgGlass.withValues(alpha: 0.92),
                        HelixTokens.bgSurface.withValues(alpha: 0.88),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.96),
                        const Color(0xFFF1F5F9).withValues(alpha: 0.92),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: widget.accentColor.withValues(alpha: widget.cancelled ? 0.22 : (0.30 + conf * 0.50)),
                width: borderWidth,
              ),
              boxShadow: lite
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: glowAlpha * 0.6),
                        blurRadius: 0,
                        offset: Offset(0, thickness),
                      ),
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: glowAlpha),
                        blurRadius: 20,
                        spreadRadius: -2,
                        offset: Offset(_ry * 24, thickness + 5),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(HelixTokens.rLg),
              clipBehavior: Clip.antiAlias,
              child: widget.onTap != null
                  ? InkWell(onTap: widget.onTap, child: body)
                  : body,
            ),
          ),
        ),
      ),
    );
  }
}
