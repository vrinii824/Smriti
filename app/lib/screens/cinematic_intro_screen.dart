import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/theme/tokens.dart';
import '../ui/widgets/smriti_emblem.dart';

class _PremiereAct {
  final String actTag;
  final String headline;
  final String subtext;
  final Color accent;
  const _PremiereAct(this.actTag, this.headline, this.subtext, this.accent);
}

/// Pure 60/120fps Motion-Graphics 4-Act Opening Cinema Story for SMRITI
/// (ZERO static photos — 100% live animated vector storytelling & 3D crystal math):
///   Act I   : Scattered Day — 8 phone signals fracturing from a central timeline
///   Act II  : Living Weave — Comet beams pulling signals into live assembled cards
///   Act III : Radical Honesty — Live prism scan splitting Proof, Dashed Bridge & Skipped Plan
///   Act IV  : Smriti Awakens — True 3D rotating faceted crystal prism + orbital rings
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
  late final AnimationController _movieCtrl;
  late final AnimationController _stageCtrl;
  int _lastAct = 0;
  bool _finished = false;

  static const _totalDuration = Duration(milliseconds: 11600);

  static const _acts = [
    _PremiereAct(
      'ACT I · THE PROBLEM',
      'Your day is scattered across 8 apps.',
      'Photos in Gallery. Plans in Calendar. Voice notes, GPS pins, chats & PDFs — drifting apart with no single story.',
      HelixTokens.accent,
    ),
    _PremiereAct(
      'ACT II · LIVING TIMELINE',
      'Smriti weaves them into one story.',
      'Every photo, voice memo, place & message locks chronologically right on your phone in milliseconds.',
      HelixTokens.accentIndigo,
    ),
    _PremiereAct(
      'ACT III · RADICAL HONESTY',
      'Facts, never mixed with guesses.',
      'Solid Emerald marks verified truth. Dashed Amber marks estimates. Skipped plans cross out automatically.',
      HelixTokens.evidenceGlow,
    ),
    _PremiereAct(
      'ACT IV · SMRITI AWAKENS',
      'Live it once.\nRecall what really happened.',
      'Your 100% Private On-Device Second Memory. Zero Cloud. Works even in Airplane Mode.',
      HelixTokens.inferredGlow,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _stageCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
    _movieCtrl = AnimationController(vsync: this, duration: _totalDuration)
      ..addListener(_onMovieTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && !_finished) {
          _finish();
        }
      })
      ..forward();
  }

  void _onMovieTick() {
    if (!mounted || _finished) return;
    final currentAct = (_movieCtrl.value * _acts.length).floor().clamp(0, _acts.length - 1);
    if (currentAct != _lastAct) {
      _lastAct = currentAct;
      HapticFeedback.selectionClick();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    HapticFeedback.mediumImpact();
    _movieCtrl.stop();
    _stageCtrl.stop();
    widget.onComplete();
  }

  @override
  void dispose() {
    _movieCtrl.removeListener(_onMovieTick);
    _movieCtrl.dispose();
    _stageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: AnimatedBuilder(
        animation: _movieCtrl,
        builder: (context, _) {
          final v = _movieCtrl.value.clamp(0.0, 1.0);
          final actF = v * _acts.length;
          final act = actF.floor().clamp(0, _acts.length - 1);
          final localT = (actF - act).clamp(0.0, 1.0);
          final current = _acts[act];

          // Smooth filmic fade-in / fade-out envelope per act + finale iris zoom-dissolve!
          final textOpacity = localT < 0.14
              ? (localT / 0.14)
              : (localT > 0.88 && act < _acts.length - 1 ? ((1.0 - localT) / 0.12) : 1.0);
          final finaleProgress = v > 0.92 ? ((v - 0.92) / 0.08).clamp(0.0, 1.0) : 0.0;
          final finaleScale = 1.0 + finaleProgress * 0.14;
          final finaleOpacity = (1.0 - finaleProgress).clamp(0.0, 1.0);

          return Opacity(
            opacity: finaleOpacity,
            child: Transform.scale(
              scale: finaleScale,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Deep animated obsidian cinema mood backdrop
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.0, -0.25),
                        radius: 1.15,
                        colors: [
                          current.accent.withValues(alpha: 0.28),
                          const Color(0xFF070E1F),
                          HelixTokens.bgVoid,
                        ],
                      ),
                    ),
                  ),

                  // Twinkling deep-space starfield
                  const RepaintBoundary(
                    child: IgnorePointer(
                      child: CustomPaint(size: Size.infinite, painter: _CinemaStarfieldPainter()),
                    ),
                  ),

                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Minimal discreet header: subtle film tag + translucent Skip pill (ZERO Next/Stepper buttons!)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: current.accent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                  border: Border.all(color: current.accent.withValues(alpha: 0.50)),
                                ),
                                child: Text(
                                  current.actTag,
                                  style: TextStyle(
                                    color: current.accent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              InkWell(
                                borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                onTap: _finish,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                                  ),
                                  child: const Text(
                                    'Skip',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Full-bleed seamless 60/120fps Auto-Playing Motion-Graphics Cinema Stage
                          Expanded(
                            flex: 12,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                color: const Color(0x88070D1D),
                                border: Border.all(color: current.accent.withValues(alpha: 0.30), width: 1.2),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _MotionCinemaPainter(
                                    stageAnim: _stageCtrl,
                                    actProgress: AlwaysStoppedAnimation<double>(localT),
                                    act: act,
                                    accent: current.accent,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // Kinetic Auto-Fading Film Title Narration (ZERO buttons underneath!)
                          Opacity(
                            opacity: textOpacity.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - textOpacity.clamp(0.0, 1.0)) * 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    current.headline,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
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
                                      fontSize: 13.8,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Whisper-thin continuous cinema timeline hairline (pure film aesthetic!)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              height: 3,
                              color: Colors.white.withValues(alpha: 0.12),
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: v,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        HelixTokens.accent,
                                        HelixTokens.accentIndigo,
                                        HelixTokens.evidenceGlow,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CinemaStarfieldPainter extends CustomPainter {
  const _CinemaStarfieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (var i = 0; i < 48; i++) {
      final rx = ((i * 73 + 19) % 100) / 100.0;
      final ry = ((i * 41 + 11) % 100) / 100.0;
      final r = (i % 5 == 0) ? 1.6 : 0.9;
      p.color = Colors.white.withValues(alpha: (i % 3 == 0) ? 0.34 : 0.14);
      canvas.drawCircle(Offset(size.width * rx, size.height * ry), r, p);
    }
  }

  @override
  bool shouldRepaint(covariant _CinemaStarfieldPainter old) => false;
}

/// Pure GPU-accelerated 4-Act Motion-Graphics Cinema Renderer (cached TextPainters,
/// zero widget rebuilds, zero MaskFilter.blur, silky 60/120fps on all devices!).
class _MotionCinemaPainter extends CustomPainter {
  final Animation<double> stageAnim;
  final Animation<double> actProgress;
  final int act;
  final Color accent;

  static final Map<String, TextPainter> _tpCache = {};

  _MotionCinemaPainter({
    required this.stageAnim,
    required this.actProgress,
    required this.act,
    required this.accent,
  }) : super(repaint: Listenable.merge([stageAnim, actProgress]));

  @override
  void paint(Canvas canvas, Size size) {
    final t = actProgress.value.clamp(0.0, 1.0);
    final phase = stageAnim.value * math.pi * 2;
    final c = Offset(size.width / 2, size.height / 2);

    // Subtle cinematic perspective grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1.0;
    for (var x = 26.0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 26.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    switch (act) {
      case 0:
        _paintAct1Scattered(canvas, size, c, t, phase);
      case 1:
        _paintAct2Weave(canvas, size, c, t, phase);
      case 2:
        _paintAct3HonestyPrism(canvas, size, c, t, phase);
      default:
        _paintAct4Crystal3D(canvas, size, c, t, phase);
    }
  }

  /// Act I: 8 real-looking memory signal tiles visibly fracturing & drifting away
  void _paintAct1Scattered(Canvas canvas, Size size, Offset c, double t, double phase) {
    final signals = [
      ('PHOTO', '10:21', HelixTokens.accent),
      ('CALENDAR', '18:30 Gym', HelixTokens.inferred),
      ('VOICE', '10:03', HelixTokens.conflict),
      ('GPS PIN', 'Campus', HelixTokens.evidenceGlow),
      ('CHAT', 'Skipping', const Color(0xFFA78BFA)),
      ('PDF DOC', 'Slides', const Color(0xFF0EA5E9)),
      ('SHOT', '10:35', HelixTokens.accentIndigo),
      ('APPS', 'Notes', const Color(0xFF14B8A6)),
    ];

    // Pulsing lost-memory radar rings at center
    final radarT = (phase / (math.pi * 2)) % 1.0;
    canvas.drawCircle(
      c,
      26 + radarT * math.min(size.width, size.height) * 0.36,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = HelixTokens.conflict.withValues(alpha: (1 - radarT) * 0.45),
    );

    // Drift radius expands smoothly over the act so the viewer SEES the day scattering
    final spread = Curves.easeOutCubic.transform((t * 1.45).clamp(0.0, 1.0));
    final rx = size.width * (0.14 + spread * 0.25);
    final ry = size.height * (0.14 + spread * 0.24);

    for (var i = 0; i < signals.length; i++) {
      final a = phase * 0.38 + i * (math.pi * 2 / signals.length) - math.pi / 2;
      final px = c.dx + math.cos(a) * rx + math.sin(phase + i) * 5;
      final py = c.dy + math.sin(a) * ry + math.cos(phase + i) * 4;
      final pos = Offset(px, py);
      final col = signals[i].$3;

      // Fractured broken dotted tether to center
      _drawDashedLine(
        canvas,
        c,
        pos,
        Paint()
          ..color = col.withValues(alpha: 0.35)
          ..strokeWidth = 1.2,
        5,
        6,
      );

      // Sleek floating mini signal card
      final cardRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: pos, width: 70, height: 38),
        const Radius.circular(11),
      );
      canvas.drawRRect(cardRect, Paint()..color = const Color(0xFF0D172D));
      canvas.drawRRect(
        cardRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = col.withValues(alpha: 0.85),
      );
      _drawText(canvas, signals[i].$1, pos.translate(0, -6.5), 8.2, col, bold: true);
      _drawText(canvas, signals[i].$2, pos.translate(0, 6.5), 8.6, Colors.white70);
    }

    // Center fractured "?" memory orb
    canvas.drawCircle(c, 34, Paint()..color = const Color(0xFF0B1325));
    canvas.drawCircle(
      c,
      34,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Colors.white.withValues(alpha: 0.26),
    );
    _drawText(canvas, '?', c.translate(0, -5), 22, Colors.white70, bold: true);
    _drawText(canvas, '8 APPS', c.translate(0, 14), 7.8, HelixTokens.conflict, bold: true);
  }

  /// Act II: Magnetic comet streams snapping signals into a LIVE animated timeline spine!
  void _paintAct2Weave(Canvas canvas, Size size, Offset c, double t, double phase) {
    final converge = Curves.easeInOutCubic.transform((t * 1.35).clamp(0.0, 1.0));
    final railX = size.width * 0.20;
    final topY = size.height * 0.16;
    final botY = size.height * 0.84;

    // Glowing chronological rail growing smoothly top-to-bottom
    final railEndY = topY + (botY - topY) * converge;
    canvas.drawLine(
      Offset(railX, topY),
      Offset(railX, railEndY),
      Paint()
        ..shader = const LinearGradient(
          colors: [HelixTokens.accent, HelixTokens.evidenceGlow, HelixTokens.accentIndigo],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(railX - 2, topY, railX + 2, botY))
        ..strokeWidth = 2.6,
    );

    final chapters = [
      ('09:12 · VERIFIED', 'College Presentation', 'Photo + Audio + PDF', HelixTokens.evidenceGlow, 0.24),
      ('14:25 · VERIFIED', 'Celebration Coffee', 'GPS + Chat + Receipt', HelixTokens.accent, 0.50),
      ('18:22 · VERIFIED', 'Back at Hostel Block C', 'Location + Message', HelixTokens.accentIndigo, 0.76),
    ];

    for (var i = 0; i < chapters.length; i++) {
      final ch = chapters[i];
      final cardT = Curves.easeOutBack.transform(((t - i * 0.16) * 2.2).clamp(0.0, 1.0)).clamp(0.0, 1.05);
      final targetY = size.height * ch.$5;
      final nodePos = Offset(railX, targetY);

      // Incoming curved magnetic comet stream pulling from the right edge into the node
      final src = Offset(size.width * 0.94, targetY + (i - 1) * 44);
      final ctrl = Offset(size.width * 0.58, targetY - 36);
      final beam = Path()
        ..moveTo(src.dx, src.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, nodePos.dx, nodePos.dy);
      canvas.drawPath(
        beam,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = ch.$4.withValues(alpha: 0.28),
      );
      final cometT = ((phase / (math.pi * 2)) + i * 0.33) % 1.0;
      final inv = 1 - cometT;
      final cometPos = Offset(
        inv * inv * src.dx + 2 * inv * cometT * ctrl.dx + cometT * cometT * nodePos.dx,
        inv * inv * src.dy + 2 * inv * cometT * ctrl.dy + cometT * cometT * nodePos.dy,
      );
      canvas.drawCircle(cometPos, 6.5, Paint()..color = ch.$4.withValues(alpha: 0.32));
      canvas.drawCircle(cometPos, 3.2, Paint()..color = Colors.white);

      // Node glow on timeline rail
      if (cardT > 0.05) {
        canvas.drawCircle(nodePos, 11 * cardT, Paint()..color = ch.$4.withValues(alpha: 0.26));
        canvas.drawCircle(nodePos, 5.2, Paint()..color = ch.$4);
        canvas.drawCircle(nodePos, 2.0, Paint()..color = Colors.white);

        // Animated assembled Story card sliding into place
        final slideX = (1 - cardT.clamp(0.0, 1.0)) * 56;
        final cardW = size.width * 0.64;
        final cardCenter = Offset(railX + 18 + cardW / 2 + slideX, targetY);
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: cardCenter, width: cardW, height: 60),
          const Radius.circular(15),
        );
        canvas.drawRRect(rect, Paint()..color = const Color(0xEE0D172E));
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = ch.$4.withValues(alpha: 0.85),
        );
        _drawTextLeft(canvas, ch.$1, Offset(rect.left + 12, rect.top + 8), 8.8, ch.$4, bold: true);
        _drawTextLeft(canvas, ch.$2, Offset(rect.left + 12, rect.top + 22), 12.2, Colors.white, bold: true);
        _drawTextLeft(canvas, ch.$3, Offset(rect.left + 12, rect.top + 40), 9.4, Colors.white60);
      }
    }
  }

  /// Act III: Live Cyan Prism Laser scanning down & separating Verified, Dashed Bridge & Skipped Plan!
  void _paintAct3HonestyPrism(Canvas canvas, Size size, Offset c, double t, double phase) {
    final scanFrac = (math.sin(phase - math.pi / 2) * 0.5 + 0.5);
    final scanY = size.height * (0.10 + scanFrac * 0.80);
    final cardW = size.width * 0.78;

    // 1. Solid Emerald Verified Card
    final y1 = size.height * 0.23;
    final r1 = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, y1), width: cardW, height: 62), const Radius.circular(16));
    canvas.drawRRect(r1, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.20));
    canvas.drawRRect(r1, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = HelixTokens.evidenceGlow);
    _drawTextLeft(canvas, '✓ VERIFIED PROOF · 100%', Offset(r1.left + 14, r1.top + 10), 9.5, HelixTokens.evidenceGlow, bold: true);
    _drawTextLeft(canvas, '09:12 · College Presentation', Offset(r1.left + 14, r1.top + 26), 13.0, Colors.white, bold: true);
    _drawTextLeft(canvas, 'Solid Emerald — witnessed directly on phone', Offset(r1.left + 14, r1.top + 44), 9.4, Colors.white70);

    // 2. Hollow Dashed Amber Bridge Card (TRUE dashed border!)
    final y2 = size.height * 0.50;
    final r2 = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, y2), width: cardW, height: 62), const Radius.circular(16));
    canvas.drawRRect(r2, Paint()..color = HelixTokens.inferred.withValues(alpha: 0.08));
    _drawDashedRRect(
      canvas,
      r2,
      Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = HelixTokens.inferredGlow,
      8,
      5,
    );
    _drawTextLeft(canvas, '✦ ESTIMATED BRIDGE · ≤60% CAP', Offset(r2.left + 14, r2.top + 10), 9.5, HelixTokens.inferredGlow, bold: true);
    _drawTextLeft(canvas, '08:40 · Hostel → Campus Travel', Offset(r2.left + 14, r2.top + 26), 13.0, Colors.white, bold: true);
    _drawTextLeft(canvas, 'Hollow Dashed Amber — never mixed with facts', Offset(r2.left + 14, r2.top + 44), 9.4, Colors.white70);

    // 3. Crimson Skipped Plan with live strike-through animation!
    final y3 = size.height * 0.77;
    final r3 = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, y3), width: cardW, height: 62), const Radius.circular(16));
    canvas.drawRRect(r3, Paint()..color = HelixTokens.conflict.withValues(alpha: 0.14));
    canvas.drawRRect(r3, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = HelixTokens.conflict);
    _drawTextLeft(canvas, '✕ REALITY CHECK · 18:22 TEXT WON', Offset(r3.left + 14, r3.top + 10), 9.5, HelixTokens.conflict, bold: true);
    _drawTextLeft(canvas, '18:30 · Evening Gym Session', Offset(r3.left + 14, r3.top + 26), 13.0, Colors.white60, bold: true);
    final strikeT = Curves.easeOutCubic.transform((t * 1.8).clamp(0.0, 1.0));
    canvas.drawLine(
      Offset(r3.left + 14, r3.top + 34),
      Offset(r3.left + 14 + (cardW * 0.68) * strikeT, r3.top + 34),
      Paint()..color = HelixTokens.conflict..strokeWidth = 2.5..strokeCap = StrokeCap.round,
    );
    _drawTextLeft(canvas, 'Skipped automatically — real life beats calendar', Offset(r3.left + 14, r3.top + 44), 9.4, Colors.white70);

    // Scanning cyan laser beam sweeping cleanly across all 3 layers
    canvas.drawRect(
      Rect.fromLTRB(12, scanY - 14, size.width - 12, scanY + 14),
      Paint()
        ..shader = LinearGradient(
          colors: [
            HelixTokens.accent.withValues(alpha: 0.0),
            HelixTokens.accent.withValues(alpha: 0.24),
            HelixTokens.accent.withValues(alpha: 0.0),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(0, scanY - 14, size.width, scanY + 14)),
    );
    canvas.drawLine(
      Offset(12, scanY),
      Offset(size.width - 12, scanY),
      Paint()..color = HelixTokens.accent..strokeWidth = 2.0,
    );
  }

  /// Act IV: Genuine 3D-projected rotating faceted crystal octahedron + dual 3D orbital light rings!
  void _paintAct4Crystal3D(Canvas canvas, Size size, Offset c, double t, double phase) {
    final crystalCenter = Offset(c.dx, size.height * 0.44);
    final scale = math.min(size.width, size.height) * 0.29;
    final yaw = phase * 0.9;
    final pitch = 0.28 + math.sin(phase * 0.7) * 0.14;

    // Back ambient radial prism glow
    canvas.drawCircle(
      crystalCenter,
      scale * 1.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            HelixTokens.accent.withValues(alpha: 0.34),
            HelixTokens.evidenceGlow.withValues(alpha: 0.16),
            HelixTokens.accentIndigo.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: crystalCenter, radius: scale * 1.45)),
    );

    // Dual tilted 3D orbital energy rings
    canvas.save();
    canvas.translate(crystalCenter.dx, crystalCenter.dy);
    canvas.rotate(0.45 + math.sin(phase * 0.5) * 0.12);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: scale * 2.55, height: scale * 1.15),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = HelixTokens.accent.withValues(alpha: 0.65),
    );
    canvas.rotate(-1.05);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: scale * 2.48, height: scale * 1.10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = HelixTokens.evidenceGlow.withValues(alpha: 0.55),
    );
    canvas.restore();

    // True 3D octahedron vertices (x, y, z)
    const rawVerts = [
      (0.0, -1.25, 0.0), // 0: Top apex
      (0.0, 1.25, 0.0),  // 1: Bottom apex
      (0.92, 0.0, 0.0),  // 2: +X
      (0.0, 0.0, 0.92),  // 3: +Z
      (-0.92, 0.0, 0.0), // 4: -X
      (0.0, 0.0, -0.92), // 5: -Z
    ];

    final cosY = math.cos(yaw), sinY = math.sin(yaw);
    final cosP = math.cos(pitch), sinP = math.sin(pitch);

    final proj = <({Offset p, double z})>[];
    for (final v in rawVerts) {
      final x1 = v.$1 * cosY - v.$3 * sinY;
      final z1 = v.$1 * sinY + v.$3 * cosY;
      final y2 = v.$2 * cosP - z1 * sinP;
      final z2 = v.$2 * sinP + z1 * cosP;
      final persp = 3.4 / (3.4 - z2 * 0.45);
      proj.add((
        p: Offset(crystalCenter.dx + x1 * scale * persp, crystalCenter.dy + y2 * scale * persp),
        z: z2,
      ));
    }

    const faces = [
      (0, 2, 3, HelixTokens.accent),
      (0, 3, 4, HelixTokens.evidenceGlow),
      (0, 4, 5, HelixTokens.accentIndigo),
      (0, 5, 2, Color(0xFF67E8F9)),
      (1, 3, 2, HelixTokens.accentIndigo),
      (1, 4, 3, HelixTokens.accent),
      (1, 5, 4, HelixTokens.evidenceGlow),
      (1, 2, 5, Color(0xFFA78BFA)),
    ];

    final sortedFaces = [
      for (final f in faces)
        (
          a: proj[f.$1],
          b: proj[f.$2],
          c: proj[f.$3],
          avgZ: (proj[f.$1].z + proj[f.$2].z + proj[f.$3].z) / 3.0,
          col: f.$4,
        ),
    ]..sort((u, v) => u.avgZ.compareTo(v.avgZ));

    for (final f in sortedFaces) {
      final path = Path()
        ..moveTo(f.a.p.dx, f.a.p.dy)
        ..lineTo(f.b.p.dx, f.b.p.dy)
        ..lineTo(f.c.p.dx, f.c.p.dy)
        ..close();
      final light = ((f.avgZ + 1.0) * 0.5).clamp(0.18, 0.92);
      canvas.drawPath(path, Paint()..color = f.col.withValues(alpha: 0.22 + light * 0.42));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.38 + light * 0.48),
      );
    }

    // Inner bright core pulse
    final pulseR = 14 + math.sin(phase * 2) * 3;
    canvas.drawCircle(crystalCenter, pulseR * 1.9, Paint()..color = Colors.white.withValues(alpha: 0.22));
    canvas.drawCircle(crystalCenter, pulseR * 0.7, Paint()..color = Colors.white.withValues(alpha: 0.85));

    // Orbiting light sparks
    for (var i = 0; i < 6; i++) {
      final a = phase * 1.1 + i * (math.pi / 3);
      final sx = crystalCenter.dx + math.cos(a) * scale * 1.24;
      final sy = crystalCenter.dy + math.sin(a) * scale * 0.62;
      canvas.drawCircle(Offset(sx, sy), 3.4, Paint()..color = i.isEven ? Colors.white : HelixTokens.evidenceGlow);
    }

    // Brand kinetic title below the live 3D rotating crystal
    _drawText(canvas, 'S M R I T I', Offset(c.dx, size.height * 0.80), 23.0, Colors.white, bold: true);
    _drawText(
      canvas,
      '100% ON-DEVICE · AIRPLANE MODE READY',
      Offset(c.dx, size.height * 0.90),
      9.6,
      HelixTokens.evidenceGlow,
      bold: true,
    );
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint, double dash, double gap) {
    final total = (p2 - p1).distance;
    if (total <= 1) return;
    final dir = (p2 - p1) / total;
    double d = 0;
    while (d < total) {
      final end = math.min(d + dash, total);
      canvas.drawLine(p1 + dir * d, p1 + dir * end, paint);
      d += dash + gap;
    }
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint, double dash, double gap) {
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final end = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dash + gap;
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset center, double size, Color color, {bool bold = false}) {
    final key = 'c|$text|$size|${color.toARGB32()}|$bold';
    final tp = _tpCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
            letterSpacing: size > 18 ? 4.5 : 0.3,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  void _drawTextLeft(Canvas canvas, String text, Offset topLeft, double size, Color color, {bool bold = false}) {
    final key = 'l|$text|$size|${color.toARGB32()}|$bold';
    final tp = _tpCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(canvas, topLeft);
  }

  @override
  bool shouldRepaint(covariant _MotionCinemaPainter old) =>
      old.act != act || old.accent != accent || old.actProgress.value != actProgress.value;
}

/// 2nd-Launch-Onwards Signature 2.1s Cinematic Crystal Awakening!
/// Plays automatically on EVERY cold app launch after the first launch so the app
/// NEVER opens to a flat dull screen — converging memory light-threads ignite the
/// 3D rotating Smriti crystal prism and iris-dissolve straight into the live app.
class SmritiLaunchCinema extends StatefulWidget {
  final VoidCallback onFinished;
  const SmritiLaunchCinema({super.key, required this.onFinished});

  @override
  State<SmritiLaunchCinema> createState() => _SmritiLaunchCinemaState();
}

class _SmritiLaunchCinemaState extends State<SmritiLaunchCinema>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _done = false;
  bool _hapticFired = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2150))
      ..addListener(() {
        if (!_hapticFired && _ctrl.value >= 0.34) {
          _hapticFired = true;
          HapticFeedback.lightImpact();
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) _finish();
      })
      ..forward();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final v = _ctrl.value.clamp(0.0, 1.0);
          final dissolve = v > 0.80 ? ((v - 0.80) / 0.20).clamp(0.0, 1.0) : 0.0;
          final titleOpacity = v < 0.30
              ? 0.0
              : (v < 0.52 ? ((v - 0.30) / 0.22) : (1.0 - dissolve));
          final scale = 1.0 + Curves.easeInCubic.transform(dissolve) * 0.22;

          return Opacity(
            opacity: (1.0 - dissolve).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              child: Scaffold(
                backgroundColor: HelixTokens.bgVoid,
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Animated converging starlight + 3D iridescent crystal awakening
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _LaunchAwakeningPainter(progress: v),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    // Crisp kinetic title reveal below crystal
                    Align(
                      alignment: const Alignment(0, 0.42),
                      child: Opacity(
                        opacity: titleOpacity.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - titleOpacity.clamp(0.0, 1.0)) * 16),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'S M R I T I',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 8.0,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Your Second Memory · 100% On-Device',
                                style: TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LaunchAwakeningPainter extends CustomPainter {
  final double progress;
  const _LaunchAwakeningPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.43);

    // Breathing obsidian aurora core
    final glowR = size.width * (0.42 + 0.34 * math.sin(progress * math.pi));
    final aura = Paint()
      ..shader = RadialGradient(
        colors: [
          HelixTokens.accent.withValues(alpha: 0.26 * math.sin(progress * math.pi).clamp(0.0, 1.0)),
          HelixTokens.accentIndigo.withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: c, radius: glowR));
    canvas.drawCircle(c, glowR, aura);

    // Phase 1 (0.0 -> 0.45): 24 luminous memory star-threads converging inward
    final convergeT = (progress / 0.42).clamp(0.0, 1.0);
    final easedConv = Curves.easeInOutCubic.transform(convergeT);
    for (var i = 0; i < 24; i++) {
      final angle = (i / 24.0) * math.pi * 2 + progress * 1.1;
      final maxR = size.width * (0.58 + (i % 4) * 0.12);
      final headR = maxR * (1.0 - easedConv);
      final tailR = (headR + 38 * (1.0 - easedConv * 0.7)).clamp(0.0, maxR);
      final col = i % 3 == 0
          ? HelixTokens.accent
          : (i % 3 == 1 ? HelixTokens.evidenceGlow : HelixTokens.accentIndigo);
      final alpha = ((1.0 - convergeT * 0.85) * 0.75).clamp(0.0, 1.0);
      if (alpha > 0.03) {
        final p1 = Offset(c.dx + math.cos(angle) * tailR, c.dy + math.sin(angle) * tailR);
        final p2 = Offset(c.dx + math.cos(angle) * headR, c.dy + math.sin(angle) * headR);
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = col.withValues(alpha: alpha)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Phase 2 (0.28 -> 1.0): Expanding holographic prism shockwave rings
    if (progress > 0.28) {
      final ringT = ((progress - 0.28) / 0.56).clamp(0.0, 1.0);
      final ringR = 28 + Curves.easeOutCubic.transform(ringT) * (size.width * 0.46);
      canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - ringT)
          ..color = HelixTokens.accent.withValues(alpha: (1.0 - ringT) * 0.65),
      );
      final ring2R = 20 + Curves.easeOutCubic.transform((ringT * 1.25).clamp(0.0, 1.0)) * (size.width * 0.34);
      canvas.drawCircle(
        c,
        ring2R,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * (1.0 - ringT)
          ..color = HelixTokens.evidenceGlow.withValues(alpha: (1.0 - ringT) * 0.50),
      );
    }

    // Phase 2 & 3: Genuine 3D rotating faceted iridescent glass crystal octahedron
    final crystalPop = Curves.easeOutBack.transform(((progress - 0.18) / 0.36).clamp(0.0, 1.0));
    if (crystalPop > 0.02) {
      final rotY = progress * math.pi * 2.4;
      final rotX = 0.36 + 0.16 * math.sin(progress * math.pi * 2);
      final scale = 58.0 * crystalPop;

      // Dual tilted orbital rings
      for (var r = 0; r < 2; r++) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate((r == 0 ? 0.42 : -0.42) + progress * (r == 0 ? 0.6 : -0.5));
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 146 * crystalPop, height: 52 * crystalPop),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = (r == 0 ? HelixTokens.accent : HelixTokens.evidenceGlow).withValues(alpha: 0.46),
        );
        canvas.restore();
      }

      final verts = <List<double>>[
        [0, -1.35, 0],
        [0, 1.35, 0],
        [1.0, 0, 0],
        [0, 0, 1.0],
        [-1.0, 0, 0],
        [0, 0, -1.0],
      ];
      final proj = <Offset>[];
      for (final v in verts) {
        final x1 = v[0] * math.cos(rotY) - v[2] * math.sin(rotY);
        final z1 = v[0] * math.sin(rotY) + v[2] * math.cos(rotY);
        final y2 = v[1] * math.cos(rotX) - z1 * math.sin(rotX);
        final z2 = v[1] * math.sin(rotX) + z1 * math.cos(rotX);
        final persp = 3.2 / (3.2 - z2 * 0.42);
        proj.add(Offset(c.dx + x1 * scale * persp, c.dy + y2 * scale * persp));
      }
      const faces = [
        [0, 2, 3], [0, 3, 4], [0, 4, 5], [0, 5, 2],
        [1, 3, 2], [1, 4, 3], [1, 5, 4], [1, 2, 5],
      ];
      const colors = [
        HelixTokens.accent, HelixTokens.accentIndigo, HelixTokens.evidenceGlow, Color(0xFF60A5FA),
        Color(0xFF38BDF8), Color(0xFF818CF8), Color(0xFF34D399), Color(0xFF7DD3FC),
      ];
      for (var i = 0; i < faces.length; i++) {
        final f = faces[i];
        final path = Path()
          ..moveTo(proj[f[0]].dx, proj[f[0]].dy)
          ..lineTo(proj[f[1]].dx, proj[f[1]].dy)
          ..lineTo(proj[f[2]].dx, proj[f[2]].dy)
          ..close();
        canvas.drawPath(path, Paint()..color = colors[i].withValues(alpha: 0.28));
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.72),
        );
      }
      // Radiant white-cyan prism core
      canvas.drawCircle(
        c,
        11 * crystalPop,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white, HelixTokens.accent.withValues(alpha: 0.4), Colors.transparent],
          ).createShader(Rect.fromCircle(center: c, radius: 14 * crystalPop)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LaunchAwakeningPainter old) => old.progress != progress;
}

/// Cinematic Animated "Smriti Locked" Screen (replaces plain black screen!).
/// Live 120fps obsidian nebula starfield, dual rotating orbital prism security rings,
/// breathing crystal aura, exact "Smriti Locked" title & glassmorphic unlock CTA.
class SmritiLockScreen extends StatefulWidget {
  final VoidCallback onUnlock;
  const SmritiLockScreen({super.key, required this.onUnlock});

  @override
  State<SmritiLockScreen> createState() => _SmritiLockScreenState();
}

class _SmritiLockScreenState extends State<SmritiLockScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Deep animated aurora nebula & twinkling starfield
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) => CustomPaint(
                painter: _LockCosmosPainter(phase: _ctrl.value * math.pi * 2),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated orbital security shield around 3D Smriti Emblem
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: AnimatedBuilder(
                        animation: _ctrl,
                        builder: (_, child) => CustomPaint(
                          painter: _LockOrbitalPainter(phase: _ctrl.value * math.pi * 2),
                          child: Center(child: child),
                        ),
                        child: const SmritiEmblem(size: 86),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                      decoration: BoxDecoration(
                        color: HelixTokens.evidence.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                        border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.45)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield_rounded, size: 12, color: HelixTokens.evidenceGlow),
                          SizedBox(width: 5),
                          Text(
                            '100% ON-DEVICE · PRIVATE',
                            style: TextStyle(
                              color: HelixTokens.evidenceGlow,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Smriti Locked',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Use your fingerprint or phone PIN to unlock Smriti.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 13.8,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                        gradient: const LinearGradient(
                          colors: [HelixTokens.accent, HelixTokens.accentIndigo],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: HelixTokens.accent.withValues(alpha: 0.32),
                            blurRadius: 22,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(210, 52),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          widget.onUnlock();
                        },
                        icon: const Icon(Icons.fingerprint_rounded, size: 22),
                        label: const Text(
                          'Unlock Smriti',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 0.2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LockCosmosPainter extends CustomPainter {
  final double phase;
  const _LockCosmosPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final c1 = Offset(size.width * (0.28 + 0.08 * math.sin(phase)), size.height * 0.26);
    final c2 = Offset(size.width * (0.72 + 0.08 * math.cos(phase)), size.height * 0.72);
    canvas.drawCircle(
      c1,
      size.width * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.accent.withValues(alpha: 0.16), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c1, radius: size.width * 0.62)),
    );
    canvas.drawCircle(
      c2,
      size.width * 0.58,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.accentIndigo.withValues(alpha: 0.18), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c2, radius: size.width * 0.58)),
    );

    // Twinkling stars
    final sp = Paint();
    for (var i = 0; i < 42; i++) {
      final rx = ((i * 67 + 23) % 100) / 100.0;
      final ry = ((i * 43 + 17) % 100) / 100.0;
      final tw = 0.14 + 0.28 * (0.5 + 0.5 * math.sin(phase * 1.6 + i * 0.9));
      sp.color = Colors.white.withValues(alpha: tw);
      canvas.drawCircle(Offset(size.width * rx, size.height * ry), (i % 4 == 0) ? 1.5 : 0.9, sp);
    }
  }

  @override
  bool shouldRepaint(covariant _LockCosmosPainter old) => old.phase != phase;
}

class _LockOrbitalPainter extends CustomPainter {
  final double phase;
  const _LockOrbitalPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);

    // Expanding biometric pulse wave
    final pulseT = (phase / (math.pi * 2)) % 1.0;
    final pulseR = 48 + pulseT * 36;
    canvas.drawCircle(
      c,
      pulseR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * (1.0 - pulseT)
        ..color = HelixTokens.accent.withValues(alpha: (1.0 - pulseT) * 0.55),
    );

    // Dual counter-rotating orbital prism rings
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(phase * 0.55);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 146, height: 112),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = HelixTokens.accent.withValues(alpha: 0.42),
    );
    canvas.drawCircle(const Offset(73, 0), 3.4, Paint()..color = HelixTokens.accent);
    canvas.restore();

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-phase * 0.40 + 0.9);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 138, height: 96),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = HelixTokens.evidenceGlow.withValues(alpha: 0.36),
    );
    canvas.drawCircle(const Offset(-69, 0), 3.0, Paint()..color = HelixTokens.evidenceGlow);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LockOrbitalPainter old) => old.phase != phase;
}
