import 'dart:ui';

import 'package:flutter/material.dart';

import '../depth_math.dart';
import '../theme/tokens.dart';

/// DIRECT EVIDENCE crystal frosted-glass card.
///
/// Visual encoding of the honesty constraint:
///  * Solid frosted-glass crystal body with a glowing edge.
///  * Edge glow intensity and stacked 3D shadow thickness scale with [confidence].
///  * Cancelled / low-confidence planned-only events fade toward translucent.
///  * Interactive gyro-free pointer tilt (`Matrix4` rotateX/rotateY) when focused.
///  * Uses `BackdropFilter` ONLY when [isFocused] && ![liteMode] for 60fps on emulator.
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
    if (widget.liteMode || !widget.isFocused || size.width <= 0 || size.height <= 0) return;
    final dx = ((pos.dx / size.width) - 0.5) * 2;
    final dy = ((pos.dy / size.height) - 0.5) * 2;
    setState(() {
      _ry = dx * HelixTokens.maxTiltRad;
      _rx = -dy * HelixTokens.maxTiltRad;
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
    // Low-confidence / cancelled plans fade smoothly toward translucent.
    final cardAlpha = widget.cancelled ? 0.52 : (0.62 + 0.38 * conf);
    // Card thickness (stacked shadow depth) & glow scale with confidence.
    final thickness = (2.0 + conf * 5.0);
    final glowAlpha = widget.cancelled ? 0.08 : (0.12 + conf * 0.24);

    final inner = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HelixTokens.rLg),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  HelixTokens.bgGlass.withValues(alpha: 0.90),
                  HelixTokens.bgSurface.withValues(alpha: 0.84),
                ]
              : [
                  Colors.white.withValues(alpha: 0.94),
                  const Color(0xFFF1F5F9).withValues(alpha: 0.88),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: widget.accentColor.withValues(alpha: widget.cancelled ? 0.22 : (0.28 + conf * 0.45)),
          width: 1.1 + conf * 0.8,
        ),
      ),
      child: Stack(
        children: [
          // Top-left crystal sheen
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
                      Colors.white.withValues(alpha: 0.11),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(15), child: widget.child),
        ],
      ),
    );

    final glass = (widget.isFocused && !lite)
        ? ClipRRect(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: inner,
            ),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            child: inner,
          );

    return Semantics(
      label: widget.semanticsLabel,
      button: widget.onTap != null,
      child: Opacity(
        opacity: cardAlpha,
        child: GestureDetector(
          onTap: widget.onTap,
          onTapDown: (d) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null) _tilt(d.localPosition, box.size);
          },
          onTapUp: (_) => _reset(),
          onTapCancel: _reset,
          child: AnimatedContainer(
            duration: HelixTokens.motionFast,
            curve: HelixTokens.easeOut,
            transform: lite
                ? Matrix4.identity()
                : tiltMatrix(rx: _rx, ry: _ry, scale: _pressed ? 0.985 : 1.0),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(HelixTokens.rLg),
              boxShadow: lite
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : [
                      // Stacked crystal thickness edge
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: glowAlpha * 0.65),
                        blurRadius: 0,
                        spreadRadius: 0,
                        offset: Offset(0, thickness),
                      ),
                      // Soft glowing aura
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: glowAlpha),
                        blurRadius: 22,
                        spreadRadius: -2,
                        offset: Offset(_ry * 30, thickness + 6),
                      ),
                    ],
            ),
            child: glass,
          ),
        ),
      ),
    );
  }
}
