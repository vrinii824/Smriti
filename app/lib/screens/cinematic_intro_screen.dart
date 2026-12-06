import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/theme/tokens.dart';
import '../ui/widgets/smriti_emblem.dart';

class _PremiereAct {
  final String actTag;
  final String headline;
  final String subtext;
  final Color accent;
  const _PremiereAct(this.actTag, this.headline, this.subtext, this.accent);
}

/// 18-Second 4-Act First-Time Cinematic Launch Story for SMRITI:
/// Act I: 8 Real Floating App Icon Shards · Act II: Temporal Helix Convergence ·
/// Act III: Radical Honesty Split · Act IV: S M R I T I Brand Reveal.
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
  late final AnimationController _phaseCtrl;
  late final AnimationController _textCtrl;
  int _act = 0;
  Timer? _actTimer;
  bool _finished = false;
  bool _reduceMotion = false;

  static const _acts = [
    _PremiereAct(
      'ACT I · THE PROBLEM',
      'Your life is scattered across 8 apps.',
      'Photos in Gallery. Plans in Calendar. Voice memos, PDFs, screenshots & chats — never talking to each other.',
      HelixTokens.accent,
    ),
    _PremiereAct(
      'ACT II · LIVING TIMELINE',
      'Smriti weaves them into one story.',
      'Every place, photo, voice note, and plan snaps together chronologically right on your phone — in milliseconds.',
      HelixTokens.accentIndigo,
    ),
    _PremiereAct(
      'ACT III · RADICAL HONESTY',
      'Facts, never mixed with guesses.',
      'Solid Emerald shows what your phone witnessed. Dashed Amber marks estimated bridges — strictly separate forever.',
      HelixTokens.evidenceGlow,
    ),
    _PremiereAct(
      'ACT IV · YOUR SECOND MEMORY',
      'Live it once.\nRecall what really happened.',
      '100% Private On-Device Memory Vault. Works even in Airplane Mode.',
      HelixTokens.inferredGlow,
    ),
  ];

  static const _appShards = [
    (Icons.photo_camera_rounded, 'Photos', HelixTokens.accent),
    (Icons.calendar_month_rounded, 'Calendar', HelixTokens.inferred),
    (Icons.mic_rounded, 'Voice', HelixTokens.conflict),
    (Icons.place_rounded, 'Places', HelixTokens.evidenceGlow),
    (Icons.description_rounded, 'Docs', Color(0xFF0EA5E9)),
    (Icons.chat_bubble_rounded, 'Chats', Color(0xFFA78BFA)),
    (Icons.screenshot_rounded, 'Shots', HelixTokens.accentIndigo),
    (Icons.apps_rounded, 'Apps', Color(0xFF14B8A6)),
  ];

  @override
  void initState() {
    super.initState();
    _phaseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 16));
    _textCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 480))..forward();
    _scheduleNextAct();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncPhase();
  }

  @override
  void didUpdateWidget(covariant CinematicIntroScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPhase();
  }

  void _syncPhase() {
    final shouldRun = !widget.liteMode && !_reduceMotion;
    if (shouldRun && !_phaseCtrl.isAnimating) {
      _phaseCtrl.repeat();
    } else if (!shouldRun && _phaseCtrl.isAnimating) {
      _phaseCtrl.stop();
    }
  }

  void _scheduleNextAct() {
    _actTimer?.cancel();
    _actTimer = Timer(const Duration(milliseconds: 4400), () {
      if (!mounted || _finished) return;
      if (_act + 1 < _acts.length) {
        setState(() => _act++);
        _textCtrl
          ..reset()
          ..forward();
        _scheduleNextAct();
      } else {
        _finish();
      }
    });
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _actTimer?.cancel();
    widget.onComplete();
  }

  @override
  void dispose() {
    _actTimer?.cancel();
    _phaseCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final simplified = _reduceMotion || widget.liteMode;
    final current = _acts[_act];

    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Static radial glow (zero per-frame full-screen redraws!)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.35),
                radius: 1.0,
                colors: [current.accent.withValues(alpha: 0.22), const Color(0xFF080E1E), HelixTokens.bgVoid],
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            for (var i = 0; i < _acts.length; i++) ...[
                              Expanded(
                                child: Container(
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: i <= _act ? current.accent : Colors.white.withValues(alpha: 0.16),
                                  ),
                                ),
                              ),
                              if (i + 1 < _acts.length) const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: _finish,
                        child: const Text(
                          'Skip',
                          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Dedicated 220px Visual Stage (cleanly above the text — never overlaps badges!)
                  SizedBox(
                    height: 220,
                    child: Center(
                      child: _act == 0
                          ? _buildScatteredAppsStage(simplified)
                          : _act == 3
                              ? const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SmritiEmblem(size: 94),
                                    SizedBox(height: 16),
                                    Text(
                                      'S M R I T I',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 6.0,
                                      ),
                                    ),
                                  ],
                                )
                              : RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _phaseCtrl,
                                    builder: (_, _) => CustomPaint(
                                      size: const Size(280, 200),
                                      painter: _ActCenterpiecePainter(
                                        phase: (simplified ? 0.25 : _phaseCtrl.value) * math.pi * 2,
                                        act: _act,
                                        accent: current.accent,
                                      ),
                                    ),
                                  ),
                                ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  FadeTransition(
                    opacity: CurvedAnimation(parent: _textCtrl, curve: Curves.easeOutCubic),
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
                          .animate(CurvedAnimation(parent: _textCtrl, curve: Curves.easeOutCubic)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                            decoration: BoxDecoration(
                              color: current.accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(HelixTokens.rPill),
                              border: Border.all(color: current.accent.withValues(alpha: 0.55)),
                            ),
                            child: Text(
                              current.actTag,
                              style: TextStyle(
                                color: current.accent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            current.headline,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            current.subtext,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      backgroundColor: current.accent,
                      foregroundColor: HelixTokens.bgVoid,
                    ),
                    onPressed: () {
                      if (_act + 1 < _acts.length) {
                        setState(() => _act++);
                        _textCtrl
                          ..reset()
                          ..forward();
                        _scheduleNextAct();
                      } else {
                        _finish();
                      }
                    },
                    icon: Icon(_act == 3 ? Icons.arrow_forward_rounded : Icons.fast_forward_rounded, size: 19),
                    label: Text(
                      _act == 3 ? 'Enter My Memory Vault' : 'Next Act (${_act + 1}/4)',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  late final List<Widget> _staticShardChildren = [
    Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: HelixTokens.accent.withValues(alpha: 0.10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: const Icon(Icons.question_mark_rounded, color: Colors.white54, size: 28),
    ),
    for (final shard in _appShards)
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF0E172C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: shard.$3.withValues(alpha: 0.65), width: 1.3),
        ),
        child: Icon(shard.$1, size: 20, color: shard.$3),
      ),
  ];

  /// Act I: 8 distinct floating app icon shards animated via GPU-only FlowDelegate (0 rebuilds/sec!).
  Widget _buildScatteredAppsStage(bool simplified) {
    return RepaintBoundary(
      child: SizedBox(
        width: 260,
        height: 220,
        child: Flow(
          delegate: _ScatteredOrbitFlowDelegate(
            animation: _phaseCtrl,
            simplified: simplified,
          ),
          children: _staticShardChildren,
        ),
      ),
    );
  }
}

class _ScatteredOrbitFlowDelegate extends FlowDelegate {
  final Animation<double> animation;
  final bool simplified;

  _ScatteredOrbitFlowDelegate({required this.animation, required this.simplified})
      : super(repaint: simplified ? null : animation);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final cx = context.size.width / 2;
    final cy = context.size.height / 2;
    final phase = (simplified ? 0.1 : animation.value) * math.pi * 2;
    final count = context.childCount - 1;
    // Child 0: center '?' orb
    final c0 = context.getChildSize(0) ?? const Size(68, 68);
    context.paintChild(0, transform: Matrix4.translationValues(cx - c0.width / 2, cy - c0.height / 2, 0));
    // Children 1..8: orbiting app icon shards
    for (var i = 0; i < count; i++) {
      final sz = context.getChildSize(i + 1) ?? const Size(44, 44);
      final a = phase * 0.45 + i * (math.pi * 2 / count);
      final rx = 98.0 + math.sin(phase + i) * 7.0;
      final ry = 76.0 + math.cos(phase + i) * 6.0;
      final tx = cx + math.cos(a) * rx - sz.width / 2;
      final ty = cy + math.sin(a) * ry - sz.height / 2;
      context.paintChild(i + 1, transform: Matrix4.translationValues(tx, ty, 0));
    }
  }

  @override
  bool shouldRepaint(covariant _ScatteredOrbitFlowDelegate old) => old.simplified != simplified;
}

class _ActCenterpiecePainter extends CustomPainter {
  final double phase;
  final int act;
  final Color accent;
  const _ActCenterpiecePainter({required this.phase, required this.act, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);

    if (act == 1) {
      for (var i = 0; i < 14; i++) {
        final f = i / 13.0;
        final x = size.width * (0.08 + f * 0.84);
        final a = phase * 1.3 + f * math.pi * 2.8;
        final p1 = Offset(x, c.dy + math.sin(a) * 44);
        final p2 = Offset(x, c.dy + math.sin(a + math.pi) * 44);
        canvas.drawLine(p1, p2, Paint()..color = Colors.white24..strokeWidth = 1.2);
        canvas.drawCircle(p1, 5.2, Paint()..color = HelixTokens.evidenceGlow);
        canvas.drawCircle(p2, 4.6, Paint()..color = HelixTokens.accent);
      }
    } else {
      // Act III: Crystal Emerald Verified Card vs Hollow Dashed Amber Estimated Card
      final r1 = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(size.width * 0.28, c.dy), width: 108, height: 120), const Radius.circular(18));
      final r2 = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(size.width * 0.72, c.dy), width: 108, height: 120), const Radius.circular(18));
      canvas.drawRRect(r1, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.22));
      canvas.drawRRect(r1, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = HelixTokens.evidenceGlow);
      canvas.drawLine(Offset(c.dx, 24), Offset(c.dx, size.height - 24), Paint()..color = Colors.white24..strokeWidth = 1.5);
      canvas.drawRRect(r2, Paint()..color = HelixTokens.inferred.withValues(alpha: 0.12));
      canvas.drawRRect(r2, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.7..color = HelixTokens.inferredGlow);
    }
  }

  @override
  bool shouldRepaint(covariant _ActCenterpiecePainter old) =>
      (old.phase - phase).abs() > 0.03 || old.act != act;
}
