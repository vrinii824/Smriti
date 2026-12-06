import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/media_thumb.dart';
import '../ui/widgets/smriti_emblem.dart';
import 'share_card_sheet.dart';

/// Full-Screen Ultra-Cinema Living Memory Reel ("Play Day Film").
/// Features Instagram/Apple-Story animated filling progress bars, bespoke
/// animated scene art (dashed travel route comet, mirrored stereo voice wave,
/// skipped-plan diverge paths, 3D orbital constellation), instant ★ bookmarking,
/// mood pills, haptic feedback, and zero BLASTBufferQueue frame pressure.
class DayFilmScreen extends StatefulWidget {
  final String dayTitle;
  final List<TimelineItem> items;

  const DayFilmScreen({
    super.key,
    required this.dayTitle,
    required this.items,
  });

  @override
  State<DayFilmScreen> createState() => _DayFilmScreenState();
}

class _DayFilmScreenState extends State<DayFilmScreen> with TickerProviderStateMixin {
  late final AnimationController _slideCtrl;
  late final AnimationController _artCtrl;
  late final AnimationController _storyFillCtrl;
  int _index = 0;
  bool _playing = true;
  bool _reduceMotion = false;

  static const _slideDuration = Duration(milliseconds: 4400);

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))..forward();
    _artCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _storyFillCtrl = AnimationController(vsync: this, duration: _slideDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && _playing) {
          if (_index + 1 < widget.items.length) {
            _goTo(_index + 1, haptic: false);
          } else {
            setState(() => _playing = false);
          }
        }
      });
    if (widget.items.length > 1) {
      _storyFillCtrl.forward();
    } else {
      _storyFillCtrl.value = 1.0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LifeCacheProvider>().markJourneyStep('film');
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final lite = context.read<LifeCacheProvider>().liteVisuals;
    if (!lite && !_reduceMotion && !_artCtrl.isAnimating) {
      _artCtrl.repeat();
    } else if ((lite || _reduceMotion) && _artCtrl.isAnimating) {
      _artCtrl.stop();
    }
  }

  void _goTo(int next, {bool haptic = true}) {
    if (widget.items.isEmpty) return;
    final clamped = next.clamp(0, widget.items.length - 1);
    if (clamped == _index) return;
    if (haptic) HapticFeedback.selectionClick();
    setState(() => _index = clamped);
    _slideCtrl
      ..reset()
      ..forward();
    _storyFillCtrl.reset();
    if (_playing && widget.items.length > 1) {
      _storyFillCtrl.forward();
    }
  }

  String _format12h(DateTime local) {
    final h24 = local.hour;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final m = local.minute.toString().padLeft(2, '0');
    final suffix = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:$m $suffix';
  }

  String? _moodLabel(String? key) => switch (key) {
        'peak' => '✨ Peak',
        'grateful' => '🔥 Grateful',
        'chill' => '☕ Chill',
        'idea' => '💡 Idea',
        _ => null,
      };

  @override
  void dispose() {
    _storyFillCtrl.dispose();
    _slideCtrl.dispose();
    _artCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final items = widget.items;
    if (items.isEmpty) {
      return Scaffold(
        backgroundColor: HelixTokens.bgVoid,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: const Center(
          child: Text('Add a moment to replay your Day Film.', style: TextStyle(color: Colors.white70)),
        ),
      );
    }

    final current = items[_index.clamp(0, items.length - 1)];
    final isInferred = current.layer == Layer.inferred;
    final ev = state.result?.events.where((e) => e.id == current.id).firstOrNull;
    final offset = state.config.utcOffset;
    final localStart = current.start.add(offset);
    final localEnd = current.end.add(offset);
    final timeStr = hhmm(localStart) == hhmm(localEnd)
        ? _format12h(localStart)
        : '${_format12h(localStart)} – ${_format12h(localEnd)}';
    final pct = (current.confidence * 100).round();
    final isFav = state.isFavorite(current.id);
    final moodText = _moodLabel(state.moodFor(current.id));

    // Honest confidence tier (never call 51% "VERIFIED"!)
    final String badgeText;
    final Color accent;
    if (current.cancelled) {
      badgeText = 'SKIPPED PLAN';
      accent = HelixTokens.conflict;
    } else if (isInferred) {
      badgeText = 'ESTIMATED BRIDGE · $pct%';
      accent = HelixTokens.inferred;
    } else if (pct >= 75) {
      badgeText = 'VERIFIED MOMENT · $pct%';
      accent = HelixTokens.evidenceGlow;
    } else {
      badgeText = 'SINGLE-SIGNAL MOMENT · $pct%';
      accent = HelixTokens.accent;
    }

    final titleLow = current.title.toLowerCase();
    final uniqueSteps = (ev?.observed ?? const <Evidence>[])
        .where((s) => s.text.trim().isNotEmpty && !s.text.toLowerCase().startsWith(titleLow))
        .take(4)
        .toList();

    final progressCount = math.min(items.length, 10);
    final activeBar = items.length <= 10 ? _index : ((_index / (items.length - 1)) * (progressCount - 1)).round();

    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Smoothly animated cosmic mood wash across chapters
          AnimatedContainer(
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.35),
                radius: 1.15,
                colors: [
                  accent.withValues(alpha: 0.28),
                  const Color(0xFF0A1122),
                  HelixTokens.bgVoid,
                ],
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Instagram/Apple-Story live animated filling progress bars
                  Row(
                    children: [
                      for (var i = 0; i < progressCount; i++) ...[
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              height: 3.6,
                              color: Colors.white.withValues(alpha: 0.18),
                              child: i < activeBar
                                  ? ColoredBox(color: accent)
                                  : i == activeBar
                                      ? AnimatedBuilder(
                                          animation: _storyFillCtrl,
                                          builder: (_, _) => FractionallySizedBox(
                                            alignment: Alignment.centerLeft,
                                            widthFactor: _storyFillCtrl.value.clamp(0.0, 1.0),
                                            child: ColoredBox(color: accent),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        if (i + 1 < progressCount) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Header with instant ★ Highlight bookmark
                  Row(
                    children: [
                      const SmritiEmblem(size: 32, showGlow: false),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.dayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Chapter ${_index + 1} of ${items.length} · Living Story Reel',
                              style: const TextStyle(color: Colors.white60, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      if (!isInferred)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: isFav ? 'Remove Highlight' : 'Save as Highlight',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            state.toggleFavorite(current.id);
                          },
                          icon: Icon(
                            isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: isFav ? const Color(0xFFFBBF24) : Colors.white70,
                          ),
                        ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          if (!_playing && _index == items.length - 1) {
                            setState(() => _playing = true);
                            _goTo(0, haptic: false);
                          } else {
                            setState(() => _playing = !_playing);
                            if (_playing) {
                              _storyFillCtrl.forward();
                            } else {
                              _storyFillCtrl.stop();
                            }
                          }
                        },
                        icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                      ),
                    ],
                  ),

                  // Tap-left/right cinematic stage
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final w = MediaQuery.sizeOf(context).width;
                        if (d.localPosition.dx < w * 0.35) {
                          _goTo(_index - 1);
                        } else {
                          _goTo(_index + 1);
                        }
                      },
                      child: FadeTransition(
                        opacity: CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic),
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
                              .animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic)),
                          child: Center(
                            child: SingleChildScrollView(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(28),
                                  color: const Color(0xE80B1325),
                                  border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Kinetic Scene Banner (Dashed Route Comet / Stereo Voice Wave / Diverge / 3D Orbit)
                                    SizedBox(
                                      height: 192,
                                      child: RepaintBoundary(
                                        child: AnimatedBuilder(
                                          animation: _artCtrl,
                                          builder: (_, _) => CustomPaint(
                                            painter: _FilmSceneArtPainter(
                                              phase: (state.liteVisuals || _reduceMotion ? 0.3 : _artCtrl.value) * math.pi * 2,
                                              accent: accent,
                                              isTravel: isInferred,
                                              hasVoice: ev?.observed.any((e) => e.type == SourceType.voiceNote) ?? false,
                                              cancelled: current.cancelled,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: accent.withValues(alpha: 0.18),
                                                  borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                                                ),
                                                child: Text(
                                                  badgeText,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 0.5,
                                                    color: accent,
                                                  ),
                                                ),
                                              ),
                                              if (moodText != null)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white.withValues(alpha: 0.10),
                                                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                                  ),
                                                  child: Text(
                                                    moodText,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              Text(
                                                timeStr,
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            current.title,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: -0.5,
                                              height: 1.18,
                                              decoration: current.cancelled ? TextDecoration.lineThrough : null,
                                            ),
                                          ),
                                          if (ev?.placeName != null) ...[
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Icon(Icons.place_rounded, size: 16, color: accent),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    ev!.placeName!,
                                                    style: TextStyle(color: accent, fontSize: 13.5, fontWeight: FontWeight.w700),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          if (uniqueSteps.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            for (final sig in uniqueSteps)
                                              Padding(
                                                padding: const EdgeInsets.only(bottom: 6),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _format12h(sig.tStart.add(offset)),
                                                      style: TextStyle(
                                                        color: accent,
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Text(
                                                        sig.text,
                                                        style: const TextStyle(
                                                          color: Color(0xFFE2E8F0),
                                                          fontSize: 13.2,
                                                          height: 1.35,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ] else if (isInferred) ...[
                                            const SizedBox(height: 10),
                                            Text(
                                              current.subtitle,
                                              style: const TextStyle(
                                                color: Color(0xFFCBD5E1),
                                                fontSize: 13.5,
                                                height: 1.45,
                                              ),
                                            ),
                                          ],
                                          if (ev != null) EvidencePhotoStrip(photoItems: ev.evidence),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Bottom playback + Share Story Poster dock
                  Row(
                    children: [
                      IconButton.outlined(
                        style: IconButton.styleFrom(side: BorderSide(color: Colors.white.withValues(alpha: 0.2))),
                        onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                        icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: HelixTokens.accent,
                            foregroundColor: HelixTokens.bgVoid,
                            minimumSize: const Size(0, 46),
                          ),
                          onPressed: () async {
                            HapticFeedback.mediumImpact();
                            setState(() => _playing = false);
                            _storyFillCtrl.stop();
                            _artCtrl.stop();
                            await ShareCardSheet.show(
                              context,
                              dayTitle: widget.dayTitle,
                              items: widget.items,
                            );
                            if (mounted && !state.liteVisuals && !_reduceMotion) {
                              _artCtrl.repeat();
                            }
                          },
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('Share Day Story', style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        style: IconButton.styleFrom(side: BorderSide(color: Colors.white.withValues(alpha: 0.2))),
                        onPressed: _index + 1 < items.length ? () => _goTo(_index + 1) : null,
                        icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilmSceneArtPainter extends CustomPainter {
  final double phase;
  final Color accent;
  final bool isTravel;
  final bool hasVoice;
  final bool cancelled;

  const _FilmSceneArtPainter({
    required this.phase,
    required this.accent,
    required this.isTravel,
    required this.hasVoice,
    required this.cancelled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Rich cosmic stage gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          colors: [accent.withValues(alpha: 0.34), const Color(0xFF0E1830), const Color(0xFF0B1325)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    // Ambient twinkling star bokeh
    final starP = Paint();
    for (var i = 0; i < 16; i++) {
      final sx = size.width * (((i * 61 + 13) % 92) / 100.0 + 0.04);
      final sy = size.height * (((i * 37 + 17) % 80) / 100.0 + 0.08);
      final twinkle = 0.2 + 0.35 * (math.sin(phase + i * 1.1) + 1) * 0.5;
      starP.color = Colors.white.withValues(alpha: twinkle);
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0) ? 1.8 : 1.1, starP);
    }

    final c = Offset(size.width / 2, size.height * 0.54);

    if (isTravel) {
      // Dashed amber trajectory arc with glowing comet orb & particle trail
      final p0 = Offset(size.width * 0.14, size.height * 0.70);
      final p2 = Offset(size.width * 0.86, size.height * 0.70);
      final ctrl = Offset(size.width * 0.50, size.height * 0.12);
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);

      final dashPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.85);
      for (final m in path.computeMetrics()) {
        double d = 0;
        while (d < m.length) {
          canvas.drawPath(m.extractPath(d, math.min(d + 9, m.length)), dashPaint);
          d += 15;
        }
      }

      // Origin & destination beacons
      canvas.drawCircle(p0, 12, Paint()..color = HelixTokens.evidenceGlow.withValues(alpha: 0.22));
      canvas.drawCircle(p0, 6.2, Paint()..color = HelixTokens.evidenceGlow);
      canvas.drawCircle(p2, 12, Paint()..color = HelixTokens.accent.withValues(alpha: 0.22));
      canvas.drawCircle(p2, 6.2, Paint()..color = HelixTokens.accent);

      // Comet + 3 fading trail dots
      final baseT = (phase / (math.pi * 2)) % 1.0;
      for (var k = 3; k >= 0; k--) {
        final t = (baseT - k * 0.045).clamp(0.0, 1.0);
        final inv = 1 - t;
        final pos = Offset(
          inv * inv * p0.dx + 2 * inv * t * ctrl.dx + t * t * p2.dx,
          inv * inv * p0.dy + 2 * inv * t * ctrl.dy + t * t * p2.dy,
        );
        if (k == 0) {
          canvas.drawCircle(pos, 14, Paint()..color = accent.withValues(alpha: 0.30));
          canvas.drawCircle(pos, 6.0, Paint()..color = Colors.white);
        } else {
          canvas.drawCircle(pos, (5 - k).toDouble(), Paint()..color = accent.withValues(alpha: 0.5 - k * 0.12));
        }
      }
    } else if (hasVoice) {
      // Mirrored stereo cyan/emerald acoustic equalizer bars + center pulse
      const bars = 23;
      for (var i = 0; i < bars; i++) {
        final frac = i / (bars - 1);
        final x = size.width * (0.12 + frac * 0.76);
        final env = math.sin(frac * math.pi);
        final h = 16 + 56 * env * (0.42 + 0.58 * math.sin(phase * 2.2 + i * 0.62).abs());
        final col = i.isEven ? accent : HelixTokens.accent;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, c.dy), width: 4.8, height: h), const Radius.circular(4)),
          Paint()..color = col.withValues(alpha: 0.90),
        );
      }
    } else if (cancelled) {
      // Diverging timeline paths: faded planned path vs coral skipped reality node
      final left = Offset(size.width * 0.16, c.dy);
      final rightTop = Offset(size.width * 0.84, size.height * 0.32);
      final rightBot = Offset(size.width * 0.84, size.height * 0.76);
      canvas.drawLine(left, rightTop, Paint()..color = Colors.white24..strokeWidth = 2.0);
      final livePath = Path()
        ..moveTo(left.dx, left.dy)
        ..quadraticBezierTo(c.dx, c.dy + 14, rightBot.dx, rightBot.dy);
      canvas.drawPath(
        livePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..color = HelixTokens.conflict,
      );
      final pulse = 18 + math.sin(phase * 2) * 5;
      canvas.drawCircle(c, pulse, Paint()..color = HelixTokens.conflict.withValues(alpha: 0.22));
      canvas.drawCircle(c, 9, Paint()..color = HelixTokens.conflict);
      canvas.drawCircle(rightBot, 6, Paint()..color = HelixTokens.evidenceGlow);
    } else {
      // Multi-ring 3D tilted orbital constellation + twinkling memory star nodes
      for (var r = 1; r <= 3; r++) {
        canvas.drawOval(
          Rect.fromCenter(center: c, width: 62.0 * r, height: 34.0 * r),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = accent.withValues(alpha: 0.40 - r * 0.09),
        );
      }
      for (var i = 0; i < 6; i++) {
        final a = phase * 0.65 + i * (math.pi * 2 / 6);
        final rr = 38.0 + (i % 2) * 26.0;
        final p = Offset(c.dx + math.cos(a) * rr * 1.48, c.dy + math.sin(a) * rr * 0.68);
        canvas.drawLine(c, p, Paint()..color = accent.withValues(alpha: 0.28)..strokeWidth = 1.1);
        canvas.drawCircle(p, 5.2, Paint()..color = i.isEven ? accent : Colors.white);
      }
      // Radiant faceted diamond core
      canvas.drawCircle(c, 22, Paint()..color = accent.withValues(alpha: 0.26));
      final pr = 13.0;
      final diamond = Path()
        ..moveTo(c.dx, c.dy - pr)
        ..lineTo(c.dx + pr * 0.82, c.dy)
        ..lineTo(c.dx, c.dy + pr)
        ..lineTo(c.dx - pr * 0.82, c.dy)
        ..close();
      canvas.drawPath(diamond, Paint()..color = accent);
      canvas.drawPath(
        diamond,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.75),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FilmSceneArtPainter old) =>
      (old.phase - phase).abs() > 0.03 ||
      old.accent != accent ||
      old.isTravel != isTravel ||
      old.hasVoice != hasVoice ||
      old.cancelled != cancelled;
}
