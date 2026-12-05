import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/theme/tokens.dart';
import '../ui/widgets/helix_3d_stage.dart';
import '../widgets/layer_badge.dart';
import 'walkthrough_guide_sheet.dart';

/// Full-screen cinematic 3D launch sequence:
///  * 3D warp-speed starfield zooming toward the viewer
///  * Glowing holographic crest + rotating 3D Memory Helix materialization
///  * Staggered kinetic typography ("EVIDENCE · INFERENCE · TRUTH")
///  * Seamless transition into the 20-Step Interactive Walkthrough or App.
class CinematicIntroScreen extends StatefulWidget {
  final VoidCallback onComplete;
  final bool liteMode;

  const CinematicIntroScreen({
    super.key,
    required this.onComplete,
    this.liteMode = false,
  });

  @override
  State<CinematicIntroScreen> createState() => _CinematicIntroScreenState();
}

class _CinematicIntroScreenState extends State<CinematicIntroScreen>
    with TickerProviderStateMixin {
  late final AnimationController _warpCtrl;
  late final AnimationController _revealCtrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _ctaFade;

  @override
  void initState() {
    super.initState();
    _warpCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _logoScale = CurvedAnimation(
      parent: _revealCtrl,
      curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
    );
    _titleFade = CurvedAnimation(
      parent: _revealCtrl,
      curve: const Interval(0.28, 0.72, curve: Curves.easeOutCubic),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(_titleFade);
    _ctaFade = CurvedAnimation(
      parent: _revealCtrl,
      curve: const Interval(0.62, 1.0, curve: Curves.easeOutCubic),
    );

    if (!widget.liteMode) {
      _warpCtrl.repeat();
    }
    _revealCtrl.forward();
  }

  @override
  void dispose() {
    _warpCtrl.dispose();
    _revealCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduce;

    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live 3D Warp-Speed Starfield + Cosmic Nebula
          if (!lite)
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _warpCtrl,
                builder: (_, _) => CustomPaint(
                  painter: _WarpFieldPainter(progress: _warpCtrl.value),
                ),
              ),
            ),

          // 2. Main Cinematic Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: LayerBadge(
                          label: 'ZERO INTERNET · ON-DEVICE',
                          color: HelixTokens.evidenceGlow,
                          background: Color(0x2210B981),
                          icon: Icons.verified_user_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF94A3B8)),
                        onPressed: widget.onComplete,
                        child: const Text('Skip →', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const Spacer(),

                  // Holographic 3D Double-Helix Centerpiece
                  ScaleTransition(
                    scale: _logoScale,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.42), width: 1.4),
                        boxShadow: [
                          BoxShadow(
                            color: HelixTokens.accent.withValues(alpha: 0.28),
                            blurRadius: 36,
                            spreadRadius: -4,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Helix3DStage(height: 220, liteMode: lite),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Kinetic Brand Reveal
                  FadeTransition(
                    opacity: _titleFade,
                    child: SlideTransition(
                      position: _titleSlide,
                      child: Column(
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              colors: [Color(0xFFFFFFFF), Color(0xFF38BDF8), Color(0xFF34D399)],
                            ).createShader(bounds),
                            child: const Text(
                              'LifeCache',
                              style: TextStyle(
                                fontSize: 42,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.4,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'EVIDENCE  ·  INFERENCE  ·  TRUTH',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.8,
                              color: Color(0xFF7DD3FC),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Your entire life reconstructed in interactive 3D—with strict mathematical separation between what happened and what was inferred.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.48,
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),

                  // Cinematic CTAs: 20-Step Walkthrough OR Enter App
                  FadeTransition(
                    opacity: _ctaFade,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0284C7), Color(0xFF10B981)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: HelixTokens.accent.withValues(alpha: 0.42),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            onPressed: () async {
                              await WalkthroughGuideSheet.show(context, liteMode: lite);
                              if (mounted) widget.onComplete();
                            },
                            icon: const Icon(Icons.play_circle_filled_rounded, size: 22),
                            label: const Text(
                              'Start 20-Step Interactive Tour',
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: HelixTokens.accent.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: widget.onComplete,
                          icon: const Icon(Icons.rocket_launch_rounded, size: 19),
                          label: const Text(
                            'Enter Memory Helix Directly',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WarpFieldPainter extends CustomPainter {
  final double progress;
  const _WarpFieldPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.42);
    // Deep cosmic radial aura
    final nebula = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.15),
        radius: 1.15,
        colors: [
          HelixTokens.accent.withValues(alpha: 0.20),
          const Color(0xFF0A142E),
          HelixTokens.bgVoid,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, nebula);

    // 48 3D warp-speed stars flying out from center
    for (var i = 0; i < 48; i++) {
      final angle = i * 2.39996;
      final speed = 0.6 + (i % 5) * 0.25;
      final z = ((progress * speed + (i / 48.0)) % 1.0);
      final r = math.pow(z, 2.2) * size.height * 0.72;
      final rPrev = math.pow((z - 0.045).clamp(0.0, 1.0), 2.2) * size.height * 0.72;

      final p1 = Offset(center.dx + math.cos(angle) * rPrev, center.dy + math.sin(angle) * rPrev);
      final p2 = Offset(center.dx + math.cos(angle) * r, center.dy + math.sin(angle) * r);
      final alpha = (z * 0.85).clamp(0.0, 0.85);
      final col = i % 3 == 0
          ? HelixTokens.accent
          : (i % 3 == 1 ? HelixTokens.evidenceGlow : Colors.white);

      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = col.withValues(alpha: alpha)
          ..strokeWidth = (0.8 + z * 1.8)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WarpFieldPainter old) => old.progress != progress;
}
