import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/media_thumb.dart';
import '../ui/widgets/smriti_emblem.dart';
import 'share_card_sheet.dart';

/// Full-Screen Cinematic Living Memory Reel ("Play Day Film").
/// Features bespoke visual scene art per moment (animated travel route arc,
/// glowing voice waveform, real gallery collages, editorial stage cards),
/// honest tier badges (Verified >= 75%, Likely 50-74%, Estimated <= 60%),
/// zero duplicated text, and zero BLASTBufferQueue frame-queue pressure.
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
  int _index = 0;
  bool _playing = true;
  Timer? _timer;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _slideCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))..forward();
    _artCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _scheduleNext();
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

  void _scheduleNext() {
    _timer?.cancel();
    if (!_playing || widget.items.length <= 1) return;
    _timer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      if (_index + 1 < widget.items.length) {
        _goTo(_index + 1);
      } else {
        setState(() => _playing = false);
      }
    });
  }

  void _goTo(int next) {
    if (widget.items.isEmpty) return;
    final clamped = next.clamp(0, widget.items.length - 1);
    if (clamped == _index) return;
    setState(() => _index = clamped);
    _slideCtrl
      ..reset()
      ..forward();
    _scheduleNext();
  }

  String _format12h(DateTime local) {
    final h24 = local.hour;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final m = local.minute.toString().padLeft(2, '0');
    final suffix = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:$m $suffix';
  }

  @override
  void dispose() {
    _timer?.cancel();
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

    // Filter out sub-steps that simply duplicate the headline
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
          // Static GPU-fast layered cosmic vignette (zero per-frame full-screen repaints!)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.35),
                radius: 1.15,
                colors: [
                  accent.withValues(alpha: 0.24),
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
                  // Top story progress segments
                  Row(
                    children: [
                      for (var i = 0; i < progressCount; i++) ...[
                        Expanded(
                          child: Container(
                            height: 3.5,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: i <= activeBar ? accent : Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                        if (i + 1 < progressCount) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Header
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
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          if (!_playing && _index == items.length - 1) {
                            setState(() => _playing = true);
                            _goTo(0);
                          } else {
                            setState(() => _playing = !_playing);
                            _scheduleNext();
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
                                  color: const Color(0xE60B1325),
                                  border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Visual Kinetic Scene Banner (Route Arc / Audio Wave / Constellation Stage)
                                    SizedBox(
                                      height: 186,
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

                  // Bottom playback + Share Story Card dock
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
                            setState(() => _playing = false);
                            _timer?.cancel();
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
    // Rich horizon gradient header
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          colors: [accent.withValues(alpha: 0.30), const Color(0xFF0E1830), const Color(0xFF0B1325)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    final c = Offset(size.width / 2, size.height * 0.54);

    if (isTravel) {
      // Animated route arc with glowing traveler dot
      final p0 = Offset(size.width * 0.16, size.height * 0.68);
      final p2 = Offset(size.width * 0.84, size.height * 0.68);
      final ctrl = Offset(size.width * 0.50, size.height * 0.14);
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = accent.withValues(alpha: 0.75),
      );
      canvas.drawCircle(p0, 6.5, Paint()..color = HelixTokens.evidenceGlow);
      canvas.drawCircle(p2, 6.5, Paint()..color = HelixTokens.accent);
      final t = (phase / (math.pi * 2)) % 1.0;
      final inv = 1 - t;
      final pos = Offset(
        inv * inv * p0.dx + 2 * inv * t * ctrl.dx + t * t * p2.dx,
        inv * inv * p0.dy + 2 * inv * t * ctrl.dy + t * t * p2.dy,
      );
      canvas.drawCircle(pos, 11, Paint()..color = accent.withValues(alpha: 0.25));
      canvas.drawCircle(pos, 5.5, Paint()..color = Colors.white);
    } else if (hasVoice) {
      // Animated acoustic voice bars
      const bars = 21;
      for (var i = 0; i < bars; i++) {
        final frac = i / (bars - 1);
        final x = size.width * (0.14 + frac * 0.72);
        final env = math.sin(frac * math.pi);
        final h = (14 + 46 * env * (0.45 + 0.55 * math.sin(phase * 2 + i * 0.65).abs()));
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, c.dy), width: 4.5, height: h), const Radius.circular(4)),
          Paint()..color = accent.withValues(alpha: 0.85),
        );
      }
    } else {
      // Glowing orbital rings + memory nodes
      for (var r = 1; r <= 3; r++) {
        canvas.drawCircle(
          c,
          24.0 * r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = accent.withValues(alpha: 0.36 - r * 0.08),
        );
      }
      for (var i = 0; i < 5; i++) {
        final a = phase * 0.6 + i * (math.pi * 2 / 5);
        final rr = 34.0 + (i % 2) * 24.0;
        final p = Offset(c.dx + math.cos(a) * rr * 1.45, c.dy + math.sin(a) * rr * 0.65);
        canvas.drawLine(c, p, Paint()..color = accent.withValues(alpha: 0.25)..strokeWidth = 1.1);
        canvas.drawCircle(p, 5.0, Paint()..color = i.isEven ? accent : Colors.white70);
      }
      canvas.drawCircle(c, 16, Paint()..color = accent.withValues(alpha: 0.26));
      canvas.drawCircle(c, 9, Paint()..color = cancelled ? HelixTokens.conflict : accent);
    }
  }

  @override
  bool shouldRepaint(covariant _FilmSceneArtPainter old) =>
      (old.phase - phase).abs() > 0.03 || old.accent != accent || old.isTravel != isTravel || old.hasVoice != hasVoice;
}
