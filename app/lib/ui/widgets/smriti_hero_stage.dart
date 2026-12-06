import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../state/lifecache_provider.dart';
import '../theme/tokens.dart';
import 'spotlight_anchors.dart';

/// 3 switchable animated 3D Hero styles for the Story tab — zero offscreen blur,
/// ValueNotifier drag yaw, auto-paused in Editorial / Lite / Reduced Motion modes.
class SmritiHeroStage extends StatefulWidget {
  final StoryHeroStyle style;
  final String title;
  final String subtitle;
  final int verifiedCount;
  final int estimatedCount;
  final int checkCount;
  final int truthScorePct;
  final int streakDays;
  final bool liteMode;
  final VoidCallback onCycleStyle;
  final VoidCallback onPlayFilm;
  final VoidCallback onShareCard;
  final Widget? trailingBadge;

  const SmritiHeroStage({
    super.key,
    required this.style,
    required this.title,
    required this.subtitle,
    required this.verifiedCount,
    required this.estimatedCount,
    required this.checkCount,
    required this.truthScorePct,
    required this.streakDays,
    required this.liteMode,
    required this.onCycleStyle,
    required this.onPlayFilm,
    required this.onShareCard,
    this.trailingBadge,
  });

  @override
  State<SmritiHeroStage> createState() => _SmritiHeroStageState();
}

class _SmritiHeroStageState extends State<SmritiHeroStage> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final ValueNotifier<double> _dragYaw = ValueNotifier<double>(0.0);
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant SmritiHeroStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun =
        !widget.liteMode && !_reduceMotion && widget.style != StoryHeroStyle.cleanEditorial;
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _dragYaw.dispose();
    super.dispose();
  }

  String get _styleName => switch (widget.style) {
        StoryHeroStyle.prismHelix => '3D Prism',
        StoryHeroStyle.truthDial => 'Truth Dial',
        StoryHeroStyle.cleanEditorial => 'Editorial',
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final simplified = _reduceMotion || widget.liteMode;

    return GestureDetector(
      key: SpotlightAnchors.heroStage,
      onHorizontalDragUpdate: (d) => _dragYaw.value += d.delta.dx * 0.012,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HelixTokens.rLg),
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF0B1328), Color(0xFF080D1C), Color(0xFF0E162B)]
                : const [Color(0xFFFFFFFF), Color(0xFFF1F7FF), Color(0xFFEEF2FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: isDark ? HelixTokens.accent.withValues(alpha: 0.24) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: HelixTokens.inferred.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                    border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_fire_department_rounded, size: 13, color: HelixTokens.inferred),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${widget.streakDays} ${widget.streakDays == 1 ? 'Day' : 'Days'} Logged',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      key: SpotlightAnchors.heroStylePill,
                      borderRadius: BorderRadius.circular(HelixTokens.rPill),
                      onTap: widget.onCycleStyle,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(HelixTokens.rPill),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome_mosaic_rounded, size: 13, color: cs.primary),
                            const SizedBox(width: 5),
                            Text(
                              _styleName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.onSurface),
                            ),
                            const SizedBox(width: 2),
                            Icon(Icons.expand_more_rounded, size: 14, color: cs.onSurfaceVariant),
                          ],
                        ),
                      ),
                    ),
                    if (widget.trailingBadge != null) ...[
                      const SizedBox(width: 6),
                      widget.trailingBadge!,
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.style != StoryHeroStyle.cleanEditorial) ...[
                  RepaintBoundary(
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_ctrl, _dragYaw]),
                        builder: (_, _) => CustomPaint(
                          painter: widget.style == StoryHeroStyle.prismHelix
                              ? _MiniPrismHelixPainter(
                                  phase: (simplified ? 0.2 : _ctrl.value) * math.pi * 2 + _dragYaw.value,
                                  isDark: isDark,
                                )
                              : _TruthDialPainter(
                                  phase: (simplified ? 0.0 : _ctrl.value) * math.pi * 2,
                                  truthRatio: (widget.truthScorePct / 100.0).clamp(0.0, 1.0),
                                  truthPct: widget.truthScorePct,
                                  isDark: isDark,
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: widget.style == StoryHeroStyle.cleanEditorial ? 20 : 16.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.35,
                          height: 1.15,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.2, height: 1.32, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          _HeroStat(value: '${widget.verifiedCount}', label: 'Verified', color: HelixTokens.evidence),
                          _HeroStat(value: '${widget.estimatedCount}', label: 'Estimated', color: HelixTokens.inferred),
                          _HeroStat(value: '${widget.truthScorePct}%', label: 'Clarity', color: HelixTokens.accent),
                          if (widget.checkCount > 0)
                            _HeroStat(value: '${widget.checkCount}', label: 'Checks', color: HelixTokens.conflict),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: SpotlightAnchors.playFilmBtn,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(148, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    backgroundColor: HelixTokens.accent,
                    foregroundColor: HelixTokens.bgVoid,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: widget.onPlayFilm,
                  icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                  label: const Text(
                    'Play Day Film',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  key: SpotlightAnchors.shareStoryBtn,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  onPressed: widget.onShareCard,
                  icon: Icon(Icons.ios_share_rounded, size: 16, color: cs.primary),
                  label: Text(
                    'Share Story',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.onSurface),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _HeroStat({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(value, style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w900, color: color)),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.2, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _MiniPrismHelixPainter extends CustomPainter {
  final double phase;
  final bool isDark;
  const _MiniPrismHelixPainter({required this.phase, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;

    canvas.drawCircle(c, r * 0.95, Paint()..color = HelixTokens.accent.withValues(alpha: isDark ? 0.12 : 0.08));

    for (var ring = 0; ring < 2; ring++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ring == 0 ? 0.45 : -0.55);
      canvas.scale(1.0, 0.42);
      canvas.drawCircle(
        Offset.zero,
        r * (ring == 0 ? 0.95 : 0.76),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = (ring == 0 ? HelixTokens.accent : HelixTokens.evidence)
              .withValues(alpha: isDark ? 0.45 : 0.35),
      );
      canvas.restore();
    }

    final points = <({Offset pos, double z, Color col})>[];
    const count = 10;
    for (var i = 0; i < count; i++) {
      final t = i / (count - 1);
      final y = (t - 0.5) * size.height * 0.72;
      final a = phase + t * math.pi * 2.2;
      points.add((pos: Offset(c.dx + math.cos(a) * r * 0.50, c.dy + y), z: math.sin(a), col: HelixTokens.evidence));
      points.add((
        pos: Offset(c.dx + math.cos(a + math.pi) * r * 0.50, c.dy + y),
        z: math.sin(a + math.pi),
        col: i % 3 == 0 ? HelixTokens.inferred : HelixTokens.accent,
      ));
    }

    for (var i = 0; i < points.length; i += 2) {
      canvas.drawLine(
        points[i].pos,
        points[i + 1].pos,
        Paint()
          ..color = (isDark ? Colors.white : HelixTokens.accentDeep).withValues(alpha: 0.16)
          ..strokeWidth = 1.0,
      );
    }

    points.sort((a, b) => a.z.compareTo(b.z));
    for (final pt in points) {
      final rad = 3.2 * (0.74 + (pt.z + 1.0) * 0.24);
      canvas.drawCircle(pt.pos, rad * 1.65, Paint()..color = pt.col.withValues(alpha: 0.22));
      canvas.drawCircle(pt.pos, rad, Paint()..color = pt.col);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPrismHelixPainter old) =>
      (old.phase - phase).abs() > 0.025 || old.isDark != isDark;
}

class _TruthDialPainter extends CustomPainter {
  final double phase;
  final double truthRatio;
  final int truthPct;
  final bool isDark;
  const _TruthDialPainter({
    required this.phase,
    required this.truthRatio,
    required this.truthPct,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.40;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.10),
    );

    final rect = Rect.fromCircle(center: c, radius: r);
    final sweep = (math.pi * 2 * truthRatio).clamp(0.2, math.pi * 2);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7.0
        ..color = HelixTokens.evidence,
    );

    final spark = Offset(c.dx + math.cos(phase) * (r + 4), c.dy + math.sin(phase) * (r + 4));
    canvas.drawCircle(spark, 2.8, Paint()..color = HelixTokens.accent);

    final tp = TextPainter(
      text: TextSpan(
        text: '$truthPct%',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: isDark ? HelixTokens.textPrimary : const Color(0xFF0F172A),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2 - 4));

    final sub = TextPainter(
      text: const TextSpan(
        text: 'CLARITY',
        style: TextStyle(
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: HelixTokens.evidence,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    sub.paint(canvas, Offset(c.dx - sub.width / 2, c.dy + 8));
  }

  @override
  bool shouldRepaint(covariant _TruthDialPainter old) =>
      (old.phase - phase).abs() > 0.03 || old.truthPct != truthPct || old.isDark != isDark;
}
