import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import 'evaluator_mode.dart';

enum DemoStageKind {
  scatterToHelix,
  dayFilmBeam,
  evidenceVsGhost,
  noisyOrMeter,
  realityCheckHeal,
  askChatSplit,
  offlineMindWave,
  eightPipelines,
  voiceDropCluster,
  galaxyOrbit3d,
  exifClockSkew,
  vaultShieldSql,
}

class DemoSceneSpec {
  final String tag;
  final String title;
  final String caption;
  final String telemetry;
  final Color accent;
  final DemoStageKind kind;

  const DemoSceneSpec({
    required this.tag,
    required this.title,
    required this.caption,
    required this.telemetry,
    required this.accent,
    required this.kind,
  });
}

/// Full-Screen 60fps Cinematic Live Demo Theater opened from ANY Evaluator `i`
/// badge or the `EVAL X/12` Command Center — every one of the 12 DemoStageKinds
/// renders its own bespoke mathematical/visual animation.
class EvaluatorLiveDemoScreen extends StatefulWidget {
  final SmritiEvalGuideItem item;
  final bool liteMode;
  final VoidCallback? onTryLive;

  const EvaluatorLiveDemoScreen({
    super.key,
    required this.item,
    this.liteMode = false,
    this.onTryLive,
  });

  @override
  State<EvaluatorLiveDemoScreen> createState() => _EvaluatorLiveDemoScreenState();
}

class _EvaluatorLiveDemoScreenState extends State<EvaluatorLiveDemoScreen>
    with TickerProviderStateMixin {
  late final AnimationController _stageCtrl;
  late final AnimationController _enterCtrl;
  late final AnimationController _sceneFillCtrl;
  late final List<DemoSceneSpec> _scenes;
  int _index = 0;
  bool _autoPlay = true;

  @override
  void initState() {
    super.initState();
    _scenes = _scenesFor(widget.item.topic);
    // Live Demo Theater ALWAYS animates smoothly so tapping any `i` button shows a living cinema!
    _stageCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
    _enterCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))..forward();
    _sceneFillCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 5))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && _autoPlay && _scenes.length > 1) {
          _jumpTo((_index + 1) % _scenes.length, haptic: false);
        }
      });
    if (_scenes.length > 1) {
      _sceneFillCtrl.forward();
    } else {
      _sceneFillCtrl.value = 1.0;
    }
  }

  void _jumpTo(int next, {bool haptic = true}) {
    if (haptic) HapticFeedback.selectionClick();
    setState(() => _index = next.clamp(0, _scenes.length - 1));
    _enterCtrl
      ..reset()
      ..forward();
    _stageCtrl
      ..reset()
      ..repeat();
    _sceneFillCtrl.reset();
    if (_autoPlay && _scenes.length > 1) {
      _sceneFillCtrl.forward();
    }
  }

  @override
  void dispose() {
    _sceneFillCtrl.dispose();
    _stageCtrl.dispose();
    _enterCtrl.dispose();
    super.dispose();
  }

  List<DemoSceneSpec> _scenesFor(SmritiEvalTopic topic) => switch (topic) {
        SmritiEvalTopic.storyReconstruction => const [
            DemoSceneSpec(
              tag: 'ACT 1 · SCATTERED SIGNALS',
              title: '8 Disconnected Apps on Thursday',
              caption: '09:12 GPS · 09:40 Slides · 10:03 Audio · 10:21 Photo · 10:35 Shot · 10:45 PDF · 11:15 Exit',
              telemetry: 'RAW SIGNALS: 8 MODALITIES · UNALIGNED',
              accent: HelixTokens.accent,
              kind: DemoStageKind.eightPipelines,
            ),
            DemoSceneSpec(
              tag: 'ACT 2 · TEMPORAL ALIGNMENT',
              title: 'Snapped Into One Living Chapter',
              caption: 'Spatio-temporal clustering weaves all 7 presentation traces into a single 99–100% Verified Moment.',
              telemetry: 'CLUSTER ARI: 0.880 · KENDALL τ: 1.000',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.scatterToHelix,
            ),
            DemoSceneSpec(
              tag: 'ACT 3 · HONEST ANSWER',
              title: 'Direct Proof + Separate Travel Bridge',
              caption: 'Hostel → Campus gap (08:40–09:12) is inferred separately at ≤60% — never merged into facts.',
              telemetry: 'EVIDENCE TABLE ≠ INFERRED TABLE',
              accent: HelixTokens.inferred,
              kind: DemoStageKind.evidenceVsGhost,
            ),
          ],
        SmritiEvalTopic.dayFilmReplay => const [
            DemoSceneSpec(
              tag: 'SCENE 1 · LIVING CINEMA',
              title: 'Memories Should Feel Like Film',
              caption: 'Play Day Film turns verified moments, thumbnails, and places into an animated 60fps memory reel.',
              telemetry: '60/120 FPS REPAINTBOUNDARY STAGE',
              accent: HelixTokens.accent,
              kind: DemoStageKind.dayFilmBeam,
            ),
            DemoSceneSpec(
              tag: 'SCENE 2 · HONEST SUBTITLES',
              title: 'Emerald Proof vs Amber Estimate',
              caption: 'Even in cinema mode, every frame seals whether it was directly recorded or estimated from gaps.',
              telemetry: 'ZERO HALLUCINATION · 1-TAP SHARE',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.evidenceVsGhost,
            ),
          ],
        SmritiEvalTopic.evidenceVsInference => const [
            DemoSceneSpec(
              tag: 'INVARIANT 1 · HARD SPLIT',
              title: 'Solid Crystal vs Hollow Dashed Ghost',
              caption: 'Observed phone traces live in `events`. Deduced travel/routine gaps live strictly in `inferred_events`.',
              telemetry: 'STRICT 60% CONFIDENCE CEILING',
              accent: HelixTokens.inferred,
              kind: DemoStageKind.evidenceVsGhost,
            ),
            DemoSceneSpec(
              tag: 'INVARIANT 2 · EXPLAINABLE RATIONALE',
              title: 'Every Guess Explains Its Math',
              caption: 'Hostel 08:40 → Campus 09:12 (1.9 km in 32 min ≈ 4 km/h) generates a plain-English rationale card.',
              telemetry: 'INF PRECISION: 82.7% · RECALL: 81.8%',
              accent: HelixTokens.accent,
              kind: DemoStageKind.scatterToHelix,
            ),
          ],
        SmritiEvalTopic.confidenceMath => const [
            DemoSceneSpec(
              tag: 'STEP 1 · NOISY-OR STACKING',
              title: '1 − Π(1 − pᵢ) Across Modalities',
              caption: 'Photo (0.90) + GPS (0.75) + Voice (0.70) + Calendar (0.40) compound cleanly into 99% verified proof.',
              telemetry: 'EXACT CONFIDENCE.DART PRIORS',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.noisyOrMeter,
            ),
            DemoSceneSpec(
              tag: 'STEP 2 · HONEST PENALTIES',
              title: 'Weak Signals Stay Modest',
              caption: 'Single-item stays (×0.85), naive EXIF clocks (×0.95), and cancelled plans (×0.20) automatically drop.',
              telemetry: 'ECE: 0.184 vs 0.400 NAIVE BASELINE',
              accent: HelixTokens.inferred,
              kind: DemoStageKind.exifClockSkew,
            ),
          ],
        SmritiEvalTopic.realityCheck => const [
            DemoSceneSpec(
              tag: 'DETECTOR 1 · CANCELLED PLAN',
              title: 'Message Beats Outdated Calendar',
              caption: 'Calendar says 18:30 Gym, but 18:22 text says "Skipping gym tonight" → struck through automatically.',
              telemetry: 'TRUST: USER > OBSERVED > MSG > CAL',
              accent: HelixTokens.conflict,
              kind: DemoStageKind.realityCheckHeal,
            ),
            DemoSceneSpec(
              tag: 'DETECTOR 2 · TIME SHIFT & GPS GLITCH',
              title: 'Catches Delays & >150 km/h Teleports',
              caption: '13:00 Coffee observed at 14:25 shifts cleanly; Mumbai GPS glitch 6 min after Pune is isolated.',
              telemetry: 'CONFLICT RECALL: 97.5% · SQLITE OVERRIDE',
              accent: HelixTokens.inferred,
              kind: DemoStageKind.exifClockSkew,
            ),
          ],
        SmritiEvalTopic.askMemoryChat => const [
            DemoSceneSpec(
              tag: 'STAGE 1 · ENGLISH + HINGLISH NLU',
              title: 'Ask Like You Talk to a Friend',
              caption: '"Thursday presentation" or "Gym cancel hua kya?" resolves in <2 ms offline with split proof cards.',
              telemetry: 'BM25 + TEMPORAL + HINGLISH ALIASES',
              accent: HelixTokens.accent,
              kind: DemoStageKind.askChatSplit,
            ),
            DemoSceneSpec(
              tag: 'STAGE 2 · SPLIT CITATION DRAWERS',
              title: 'Answers Never Mix Fact & Guess',
              caption: 'Every reply renders separate Verified Moments, Skipped Plans, and tappable Estimated Bridges.',
              telemetry: 'ZERO CLOUD API · HALLUCINATION GUARD',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.evidenceVsGhost,
            ),
          ],
        SmritiEvalTopic.offlineMindLlm => const [
            DemoSceneSpec(
              tag: 'TIER 1 · ZERO-JARGON MINDS',
              title: 'Smart · Deep · Genius Minds',
              caption: 'Normal users pick plain benefits — never seeing GGUF/Q4_K_M nerd jargon — powered by llama.cpp.',
              telemetry: 'SMOLLM2 360M · QWEN2.5 0.5B / 1.5B',
              accent: HelixTokens.accentIndigo,
              kind: DemoStageKind.offlineMindWave,
            ),
            DemoSceneSpec(
              tag: 'TIER 2 · AIRPLANE-MODE VERIFIED',
              title: 'Download Once. Offline Forever.',
              caption: 'One-time Apache-2.0 weight download with GGUF verification; all prompting runs 100% in local RAM.',
              telemetry: 'ZERO PERSONAL BYTES OVER NETWORK',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.vaultShieldSql,
            ),
          ],
        SmritiEvalTopic.multimodalIngest => const [
            DemoSceneSpec(
              tag: 'NATIVE KOTLIN BRIDGE',
              title: 'All 8 Real Android Signal Pipes',
              caption: 'MediaStore Photos+Thumbs, Screenshots, recurring Calendar Instances, Voice, GPS+Geocoder, Docs, Share & Apps.',
              telemetry: 'BACKGROUND EXECUTOR · ZERO ANR',
              accent: HelixTokens.accent,
              kind: DemoStageKind.eightPipelines,
            ),
            DemoSceneSpec(
              tag: 'HUMAN PLACE NAMES',
              title: 'Zero Raw Coordinates Exposed',
              caption: 'Android Geocoder converts raw EXIF coordinates into warm human place names cached locally.',
              telemetry: 'MEDIASTORE THUMBNAILS + GEOCODER',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.galaxyOrbit3d,
            ),
          ],
        SmritiEvalTopic.memoryDropCapture => const [
            DemoSceneSpec(
              tag: '2-SECOND CAPTURE',
              title: 'Voice, Photo, PDF & Share-to-Smriti',
              caption: 'Tap to record a real `.m4a` voice memory, attach a PDF receipt, or Share straight from WhatsApp.',
              telemetry: 'REAL MEDIARECORDER + ACTION_SEND',
              accent: HelixTokens.accentIndigo,
              kind: DemoStageKind.voiceDropCluster,
            ),
            DemoSceneSpec(
              tag: 'INSTANT AUTO-WEAVE',
              title: 'Merges Into Your Current Stay',
              caption: 'New captures re-run the engine in <5 ms and raise the event\'s Verified Clarity score live.',
              telemetry: 'ENGINE LATENCY: <5 MS INCREMENTAL',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.noisyOrMeter,
            ),
          ],
        SmritiEvalTopic.galaxy3dGraph => const [
            DemoSceneSpec(
              tag: 'SPATIAL EXPERIENCE GRAPH',
              title: 'Orbit Your Life in 3D Space',
              caption: 'Solid emerald Event orbs, cyan Place rings, and hollow amber Inferred bridges projected in 3D.',
              telemetry: 'EVENTS · PLACES · TAP HIT-TEST',
              accent: HelixTokens.accent,
              kind: DemoStageKind.galaxyOrbit3d,
            ),
            DemoSceneSpec(
              tag: 'DRAGGABLE INSPECTOR',
              title: 'Tap Any Orb → Full Proof Audit',
              caption: 'Inspect every underlying photo, note, conflict, and confidence factor right from the 3D canvas.',
              telemetry: 'GPU-FAST CONCENTRIC HALOS · 120 FPS',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.scatterToHelix,
            ),
          ],
        SmritiEvalTopic.temporalAlignment => const [
            DemoSceneSpec(
              tag: 'CLOCK-SKEW NORMALIZER',
              title: 'Fixes Timezone-Naive EXIF Clocks',
              caption: 'Camera JPEGs without timezone offset are shifted by +05:30 IST with ±30 min uncertainty preserved.',
              telemetry: 'CLOCKKIND.LOCALNAIVE → UTC ALIGNED',
              accent: HelixTokens.inferred,
              kind: DemoStageKind.exifClockSkew,
            ),
            DemoSceneSpec(
              tag: 'ROBUSTNESS GUARDRAILS',
              title: 'Clamps Corrupt Durations Cleanly',
              caption: 'Inverted timestamps and 100,000-signal stress runs execute in 1.9 seconds with zero crashes.',
              telemetry: '100K SIGNALS IN 1,912 MS',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.scatterToHelix,
            ),
          ],
        SmritiEvalTopic.privacyVaultAudit => const [
            DemoSceneSpec(
              tag: 'SQLITE LAYER PROOF',
              title: '6 Isolated Local Tables',
              caption: 'evidence, events, inferred_events, graph_edges, conflicts, and overrides stay strictly on-device.',
              telemetry: 'FAIL-CLOSED BIOMETRIC · FULL WIPE',
              accent: HelixTokens.evidence,
              kind: DemoStageKind.vaultShieldSql,
            ),
            DemoSceneSpec(
              tag: '7-DAY INCREMENTAL CASE STUDY',
              title: 'Goa & Hampi Day 1 → Day 7',
              caption: 'Step day-by-day through flights, scuba cancellations, highway trips, and 5-signal corroboration.',
              telemetry: 'PLAY_STORE_BUILD=TRUE STRIPS EVAL',
              accent: HelixTokens.accent,
              kind: DemoStageKind.dayFilmBeam,
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final scene = _scenes[_index];
    return Scaffold(
      backgroundColor: HelixTokens.bgVoid,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar: eyebrow above full title so ZERO feature names ever clip!
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LIVE DEMO THEATER',
                          style: TextStyle(
                            color: HelixTokens.inferredGlow,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() => _autoPlay = !_autoPlay);
                      if (_autoPlay) {
                        _stageCtrl.repeat();
                        _sceneFillCtrl.forward();
                      } else {
                        _stageCtrl.stop();
                        _sceneFillCtrl.stop();
                      }
                    },
                    icon: Icon(_autoPlay ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),

              // Smooth live-filling story progress pills
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 0; i < _scenes.length; i++) ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _jumpTo(i),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            height: 4,
                            color: Colors.white.withValues(alpha: 0.16),
                            child: i < _index
                                ? ColoredBox(color: scene.accent)
                                : i == _index
                                    ? AnimatedBuilder(
                                        animation: _sceneFillCtrl,
                                        builder: (_, _) => FractionallySizedBox(
                                          alignment: Alignment.centerLeft,
                                          widthFactor: _sceneFillCtrl.value.clamp(0.0, 1.0),
                                          child: ColoredBox(color: scene.accent),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                    if (i + 1 < _scenes.length) const SizedBox(width: 6),
                  ],
                ],
              ),

              const SizedBox(height: 12),

              // Origin Story strip ("Why We Built This")
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_stories_rounded, size: 16, color: HelixTokens.inferredGlow),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Why we built this: ${_firstSentence(widget.item.originStory)}',
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.8, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),

              // Center 60fps Bespoke Animated Canvas Stage (zero widget rebuilds + cached TextPainters!)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0A1020), Color(0xFF0E172E), Color(0xFF070C18)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: scene.accent.withValues(alpha: 0.42)),
                    ),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _LiveDemoStagePainter(
                          stageAnim: _stageCtrl,
                          kind: scene.kind,
                          accent: scene.accent,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),

              // Hardware-accelerated FadeTransition (no Opacity saveLayer!)
              FadeTransition(
                opacity: CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOutCubic),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1528),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scene.accent.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            scene.tag,
                            style: TextStyle(
                              color: scene.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: scene.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              scene.telemetry,
                              style: TextStyle(color: scene.accent, fontSize: 10, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        scene.title,
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        scene.caption,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Controls row
              Row(
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    onPressed: () => _jumpTo((_index - 1 + _scenes.length) % _scenes.length),
                    child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        backgroundColor: scene.accent,
                        foregroundColor: HelixTokens.bgVoid,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                        if (widget.onTryLive != null) {
                          widget.onTryLive!();
                        } else {
                          try {
                            context.read<LifeCacheProvider>().requestTabJump(widget.item.tabIndex);
                          } catch (_) {}
                        }
                      },
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Try Live in App', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    onPressed: () => _jumpTo((_index + 1) % _scenes.length),
                    child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  String _firstSentence(String s) {
    final idx = s.indexOf('. ');
    if (idx > 20 && idx < 180) return '${s.substring(0, idx)}.';
    return s;
  }
}

class _LiveDemoStagePainter extends CustomPainter {
  final Animation<double> stageAnim;
  final DemoStageKind kind;
  final Color accent;

  static final Map<String, TextPainter> _tpCache = {};

  _LiveDemoStagePainter({
    required this.stageAnim,
    required this.kind,
    required this.accent,
  }) : super(repaint: stageAnim);

  @override
  void paint(Canvas canvas, Size size) {
    final phase = stageAnim.value * math.pi * 2;
    final c = Offset(size.width / 2, size.height / 2);
    final minDim = math.min(size.width, size.height);

    // Subtle precision grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (var x = 24.0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 24.0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Core glow
    canvas.drawCircle(
      c,
      minDim * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [accent.withValues(alpha: 0.22), accent.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: c, radius: minDim * 0.48)),
    );

    switch (kind) {
      case DemoStageKind.eightPipelines:
        final labels = ['PHOTO', 'SHOT', 'CAL', 'VOICE', 'GPS', 'DOC', 'MSG', 'APP'];
        final cols = [
          HelixTokens.accent,
          HelixTokens.accentIndigo,
          HelixTokens.inferred,
          HelixTokens.conflict,
          HelixTokens.evidence,
          const Color(0xFF0EA5E9),
          const Color(0xFF8B5CF6),
          const Color(0xFF14B8A6),
        ];
        final r = minDim * 0.36;
        for (var i = 0; i < 8; i++) {
          final a = phase * 0.4 + (i * math.pi * 2 / 8);
          final p = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r * 0.85);
          canvas.drawLine(p, c, Paint()..color = cols[i].withValues(alpha: 0.38)..strokeWidth = 1.5);
          final pulse = (phase / (math.pi * 2) + i * 0.12) % 1.0;
          final dot = Offset.lerp(p, c, pulse)!;
          canvas.drawCircle(dot, 3.8, Paint()..color = cols[i]);
          canvas.drawCircle(p, 16, Paint()..color = const Color(0xFF13203A));
          canvas.drawCircle(p, 16, Paint()..style = PaintingStyle.stroke..color = cols[i]..strokeWidth = 1.6);
          _drawLabel(canvas, labels[i], p, 8.2, Colors.white);
        }
        canvas.drawCircle(c, 26, Paint()..color = accent.withValues(alpha: 0.24));
        canvas.drawCircle(c, 18, Paint()..color = accent);
        _drawLabel(canvas, 'SMRITI', c, 8.5, HelixTokens.bgVoid);

      case DemoStageKind.evidenceVsGhost:
        final left = Offset(size.width * 0.28, c.dy);
        final right = Offset(size.width * 0.72, c.dy);
        final lift = math.sin(phase) * 6;
        final r1 = RRect.fromRectAndRadius(
          Rect.fromCenter(center: left.translate(0, lift), width: size.width * 0.34, height: minDim * 0.48),
          const Radius.circular(18),
        );
        canvas.drawRRect(r1, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.22));
        canvas.drawRRect(
          r1,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = HelixTokens.evidenceGlow,
        );
        _drawLabel(canvas, 'VERIFIED\n99%\nevents table', left.translate(0, lift), 11, HelixTokens.evidenceGlow);

        canvas.drawLine(
          Offset(c.dx, size.height * 0.18),
          Offset(c.dx, size.height * 0.82),
          Paint()..color = Colors.white24..strokeWidth = 1.5,
        );

        final r2 = RRect.fromRectAndRadius(
          Rect.fromCenter(center: right.translate(0, -lift), width: size.width * 0.34, height: minDim * 0.48),
          const Radius.circular(18),
        );
        canvas.drawRRect(r2, Paint()..color = HelixTokens.inferred.withValues(alpha: 0.10));
        canvas.drawRRect(
          r2,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = HelixTokens.inferredGlow.withValues(alpha: 0.78),
        );
        _drawLabel(canvas, 'ESTIMATED\n≤ 60% CAP\ninferred table', right.translate(0, -lift), 11, HelixTokens.inferredGlow);

      case DemoStageKind.noisyOrMeter:
        // Matches exact confidence.dart priors: Geotagged Photo 0.90, GPS 0.75, Voice 0.70, Calendar 0.40!
        final bars = [
          ('Photo+GPS', 0.90, HelixTokens.evidence),
          ('GPS Fix', 0.75, HelixTokens.accent),
          ('Voice Note', 0.70, HelixTokens.accentIndigo),
          ('Calendar', 0.40, HelixTokens.inferred),
          ('Noisy-OR', 0.99, HelixTokens.evidenceGlow),
        ];
        final t = (math.sin(phase - math.pi / 2) * 0.5 + 0.5).clamp(0.20, 1.0);
        for (var i = 0; i < bars.length; i++) {
          final y = size.height * (0.16 + i * 0.155);
          final maxW = size.width * 0.54;
          final w = maxW * bars[i].$2 * t;
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.28, y, maxW, 13), const Radius.circular(8)),
            Paint()..color = Colors.white.withValues(alpha: 0.08),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.28, y, w, 13), const Radius.circular(8)),
            Paint()..color = bars[i].$3,
          );
          _drawLabel(canvas, bars[i].$1, Offset(size.width * 0.13, y + 6.5), 9.5, Colors.white70);
          _drawLabel(canvas, '${(bars[i].$2 * t * 100).round()}%', Offset(size.width * 0.90, y + 6.5), 9.5, bars[i].$3);
        }

      case DemoStageKind.realityCheckHeal:
        final heal = (math.sin(phase) * 0.5 + 0.5);
        final col = Color.lerp(HelixTokens.conflict, HelixTokens.evidence, heal)!;
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: size.width * 0.72, height: minDim * 0.44),
          const Radius.circular(20),
        );
        canvas.drawRRect(box, Paint()..color = col.withValues(alpha: 0.16));
        canvas.drawRRect(box, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = col);
        if (heal < 0.55) {
          final crack = Path()
            ..moveTo(c.dx - 16, c.dy - minDim * 0.22)
            ..lineTo(c.dx + 8, c.dy - 6)
            ..lineTo(c.dx - 10, c.dy + 12)
            ..lineTo(c.dx + 14, c.dy + minDim * 0.22);
          canvas.drawPath(crack, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = HelixTokens.conflict);
        }
        _drawLabel(
          canvas,
          heal < 0.55 ? 'CONFLICT DETECTED\nCal 18:30 vs Msg "Skipping"' : 'REALITY HEALED ✓\nPersisted in SQLite Override',
          c,
          12,
          Colors.white,
        );

      case DemoStageKind.offlineMindWave:
        for (var ring = 1; ring <= 4; ring++) {
          final rr = ((phase * 18 + ring * 26) % (minDim * 0.42)) + 16;
          final alpha = (1.0 - rr / (minDim * 0.46)).clamp(0.0, 1.0);
          canvas.drawCircle(
            c,
            rr,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = accent.withValues(alpha: alpha * 0.72),
          );
        }
        canvas.drawCircle(c, 32, Paint()..color = accent.withValues(alpha: 0.24));
        canvas.drawCircle(c, 22, Paint()..color = accent);
        _drawLabel(canvas, 'LOCAL\nRAM', c, 9.5, HelixTokens.bgVoid);
        _drawLabel(canvas, '✈ AIRPLANE MODE · 0 KB CLOUD', Offset(c.dx, size.height * 0.86), 9.5, HelixTokens.evidenceGlow);

      case DemoStageKind.voiceDropCluster:
        // Live 11-bar voice waveform collapsing into a Verified Moment pill
        final barCount = 11;
        final barSpacing = 12.0;
        final baseLeft = c.dx - (barCount - 1) * barSpacing / 2;
        for (var i = 0; i < barCount; i++) {
          final amp = (math.sin(phase * 2.2 + i * 0.7).abs() * 0.75 + 0.25) * (minDim * 0.28);
          final x = baseLeft + i * barSpacing;
          canvas.drawLine(
            Offset(x, c.dy - amp * 0.5 - 12),
            Offset(x, c.dy + amp * 0.5 - 12),
            Paint()
              ..color = Color.lerp(HelixTokens.accent, HelixTokens.conflict, i / barCount)!
              ..strokeWidth = 4.5
              ..strokeCap = StrokeCap.round,
          );
        }
        final pill = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(c.dx, size.height * 0.78), width: size.width * 0.56, height: 34),
          const Radius.circular(18),
        );
        canvas.drawRRect(pill, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.20));
        canvas.drawRRect(pill, Paint()..style = PaintingStyle.stroke..color = HelixTokens.evidenceGlow..strokeWidth = 1.5);
        _drawLabel(canvas, 'VOICE SAVED → +18% PROOF', Offset(c.dx, size.height * 0.78), 10, HelixTokens.evidenceGlow);

      case DemoStageKind.dayFilmBeam:
        // Gliding horizontal cinema film strip with Emerald & Amber frames
        final filmY = c.dy;
        final frameW = size.width * 0.34;
        final frameH = minDim * 0.44;
        final shift = (phase / (math.pi * 2)) * (frameW + 18);
        final frames = [
          ('09:12', 'VERIFIED', HelixTokens.evidenceGlow),
          ('08:40', 'ESTIMATED', HelixTokens.inferredGlow),
          ('10:21', 'VERIFIED', HelixTokens.accent),
          ('14:25', 'VERIFIED', HelixTokens.evidenceGlow),
        ];
        for (var i = -1; i < frames.length + 1; i++) {
          final f = frames[(i + frames.length) % frames.length];
          final fx = c.dx + i * (frameW + 18) - shift;
          if (fx < -frameW || fx > size.width + frameW) continue;
          final rect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(fx, filmY), width: frameW, height: frameH),
            const Radius.circular(14),
          );
          canvas.drawRRect(rect, Paint()..color = f.$3.withValues(alpha: 0.14));
          canvas.drawRRect(rect, Paint()..style = PaintingStyle.stroke..color = f.$3..strokeWidth = 1.8);
          _drawLabel(canvas, '${f.$1}\n${f.$2}', Offset(fx, filmY), 10.5, Colors.white);
        }
        // Top & bottom cinema sprockets
        for (var sx = 14.0; sx < size.width; sx += 26) {
          final p = Paint()..color = Colors.white.withValues(alpha: 0.14);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(sx, filmY - frameH / 2 - 18, 12, 8), const Radius.circular(2)), p);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(sx, filmY + frameH / 2 + 10, 12, 8), const Radius.circular(2)), p);
        }

      case DemoStageKind.askChatSplit:
        // Animated Question bubble branching down into Verified + Estimated drawers
        final qBox = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(c.dx, size.height * 0.24), width: size.width * 0.66, height: 38),
          const Radius.circular(16),
        );
        canvas.drawRRect(qBox, Paint()..color = HelixTokens.accentIndigo.withValues(alpha: 0.35));
        canvas.drawRRect(qBox, Paint()..style = PaintingStyle.stroke..color = HelixTokens.accent..strokeWidth = 1.4);
        _drawLabel(canvas, '"Gym cancel hua kya?"', Offset(c.dx, size.height * 0.24), 11, Colors.white);

        final pulse = (phase / (math.pi * 2)) % 1.0;
        final leftDst = Offset(size.width * 0.28, size.height * 0.72);
        final rightDst = Offset(size.width * 0.72, size.height * 0.72);
        final src = Offset(c.dx, size.height * 0.24 + 19);
        canvas.drawLine(src, leftDst.translate(0, -26), Paint()..color = HelixTokens.evidenceGlow.withValues(alpha: 0.55)..strokeWidth = 1.6);
        canvas.drawLine(src, rightDst.translate(0, -26), Paint()..color = HelixTokens.inferredGlow.withValues(alpha: 0.55)..strokeWidth = 1.6);
        canvas.drawCircle(Offset.lerp(src, leftDst.translate(0, -26), pulse)!, 3.5, Paint()..color = HelixTokens.evidenceGlow);
        canvas.drawCircle(Offset.lerp(src, rightDst.translate(0, -26), pulse)!, 3.5, Paint()..color = HelixTokens.inferredGlow);

        final lBox = RRect.fromRectAndRadius(Rect.fromCenter(center: leftDst, width: size.width * 0.36, height: 52), const Radius.circular(14));
        canvas.drawRRect(lBox, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.18));
        canvas.drawRRect(lBox, Paint()..style = PaintingStyle.stroke..color = HelixTokens.evidenceGlow..strokeWidth = 1.6);
        _drawLabel(canvas, '✓ VERIFIED\nSkipped @ 18:22', leftDst, 9.8, HelixTokens.evidenceGlow);

        final rBox = RRect.fromRectAndRadius(Rect.fromCenter(center: rightDst, width: size.width * 0.36, height: 52), const Radius.circular(14));
        canvas.drawRRect(rBox, Paint()..color = HelixTokens.inferred.withValues(alpha: 0.14));
        canvas.drawRRect(rBox, Paint()..style = PaintingStyle.stroke..color = HelixTokens.inferredGlow..strokeWidth = 1.5);
        _drawLabel(canvas, '✦ ESTIMATED\nSeparate ≤60%', rightDst, 9.8, HelixTokens.inferredGlow);

      case DemoStageKind.exifClockSkew:
        // Twin clocks aligning from naive EXIF (+00:00) into IST (+05:30)
        final snap = (math.sin(phase - math.pi / 2) * 0.5 + 0.5);
        final leftX = size.width * (0.28 + snap * 0.14);
        final rightX = size.width * (0.72 - snap * 0.14);
        final rad = minDim * 0.18;
        canvas.drawCircle(Offset(leftX, c.dy), rad, Paint()..color = HelixTokens.inferred.withValues(alpha: 0.14));
        canvas.drawCircle(Offset(leftX, c.dy), rad, Paint()..style = PaintingStyle.stroke..color = HelixTokens.inferredGlow..strokeWidth = 2);
        _drawLabel(canvas, 'EXIF\nNAIVE', Offset(leftX, c.dy), 9.5, HelixTokens.inferredGlow);

        canvas.drawCircle(Offset(rightX, c.dy), rad, Paint()..color = HelixTokens.evidence.withValues(alpha: 0.16));
        canvas.drawCircle(Offset(rightX, c.dy), rad, Paint()..style = PaintingStyle.stroke..color = HelixTokens.evidenceGlow..strokeWidth = 2);
        _drawLabel(canvas, 'UTC\n+05:30', Offset(rightX, c.dy), 9.5, HelixTokens.evidenceGlow);
        _drawLabel(
          canvas,
          snap > 0.7 ? 'ALIGNED · ±30 MIN UNCERTAINTY PRESERVED ✓' : 'SHIFTING NAIVE CAMERA CLOCK...',
          Offset(c.dx, size.height * 0.84),
          9.5,
          snap > 0.7 ? HelixTokens.evidenceGlow : HelixTokens.inferredGlow,
        );

      case DemoStageKind.vaultShieldSql:
        // 6 Stacked Isolated SQLite Tables guarded by emerald lock halo
        final tables = ['evidence', 'events (VERIFIED)', 'inferred_events (≤60%)', 'graph_edges', 'conflicts', 'overrides'];
        for (var i = 0; i < tables.length; i++) {
          final y = size.height * (0.17 + i * 0.125);
          final col = i == 1
              ? HelixTokens.evidenceGlow
              : (i == 2 ? HelixTokens.inferredGlow : HelixTokens.accent);
          final glow = (math.sin(phase - i * 0.55) * 0.5 + 0.5);
          final rect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(c.dx, y), width: size.width * 0.66, height: 24),
            const Radius.circular(8),
          );
          canvas.drawRRect(rect, Paint()..color = col.withValues(alpha: 0.10 + glow * 0.10));
          canvas.drawRRect(rect, Paint()..style = PaintingStyle.stroke..color = col.withValues(alpha: 0.55)..strokeWidth = 1.2);
          _drawLabel(canvas, tables[i], Offset(c.dx, y), 9.5, Colors.white);
        }

      case DemoStageKind.galaxyOrbit3d:
        // True 3D spherical orbit of Places (cyan rings) & Moments (emerald/amber orbs)
        final rOuter = minDim * 0.36;
        canvas.drawOval(
          Rect.fromCenter(center: c, width: rOuter * 2.1, height: rOuter * 0.85),
          Paint()..style = PaintingStyle.stroke..color = HelixTokens.accent.withValues(alpha: 0.28)..strokeWidth = 1.4,
        );
        final nodes = <({Offset p, double z, Color col, String tag})>[];
        for (var i = 0; i < 7; i++) {
          final a = phase + i * (math.pi * 2 / 7);
          final x = c.dx + math.cos(a) * rOuter;
          final y = c.dy + math.sin(a) * rOuter * 0.42 + math.sin(a * 2) * 14;
          final z = math.sin(a);
          final col = i == 2 ? HelixTokens.inferredGlow : (i == 5 ? HelixTokens.conflict : HelixTokens.evidenceGlow);
          nodes.add((p: Offset(x, y), z: z, col: col, tag: i == 0 ? 'CAMPUS' : (i == 3 ? 'HOSTEL' : '')));
        }
        for (var i = 0; i < nodes.length; i++) {
          canvas.drawLine(nodes[i].p, c, Paint()..color = nodes[i].col.withValues(alpha: 0.22)..strokeWidth = 1.2);
        }
        nodes.sort((a, b) => a.z.compareTo(b.z));
        for (final n in nodes) {
          final rad = 5.5 + (n.z + 1) * 3.0;
          canvas.drawCircle(n.p, rad * 1.9, Paint()..color = n.col.withValues(alpha: 0.20));
          canvas.drawCircle(n.p, rad, Paint()..color = n.col);
          if (n.tag.isNotEmpty) _drawLabel(canvas, n.tag, n.p.translate(0, -rad - 9), 8.2, Colors.white70);
        }
        canvas.drawCircle(c, 16, Paint()..color = HelixTokens.accent.withValues(alpha: 0.24));
        canvas.drawCircle(c, 9, Paint()..color = HelixTokens.accent);

      case DemoStageKind.scatterToHelix:
        // Morphs smoothly from scattered dots to structured double helix
        final snap = (math.sin(phase - math.pi / 2) * 0.5 + 0.5);
        final pts = <({Offset p, double z, Color col})>[];
        for (var i = 0; i < 16; i++) {
          final frac = i / 15.0;
          final hx = size.width * (0.14 + frac * 0.72);
          final a = phase + frac * math.pi * 3.0;
          final hy1 = c.dy + math.sin(a) * minDim * 0.23;
          final sx1 = c.dx + math.cos(i * 1.7) * size.width * 0.36;
          final sy1 = c.dy + math.sin(i * 2.3) * minDim * 0.32;
          final p1 = Offset.lerp(Offset(sx1, sy1), Offset(hx, hy1), snap)!;
          pts.add((p: p1, z: math.cos(a), col: HelixTokens.evidenceGlow));

          final hy2 = c.dy + math.sin(a + math.pi) * minDim * 0.23;
          final sx2 = c.dx + math.sin(i * 2.1) * size.width * 0.36;
          final sy2 = c.dy + math.cos(i * 1.9) * minDim * 0.32;
          final p2 = Offset.lerp(Offset(sx2, sy2), Offset(hx, hy2), snap)!;
          pts.add((p: p2, z: math.cos(a + math.pi), col: i % 3 == 0 ? HelixTokens.inferredGlow : accent));
        }
        for (var i = 0; i < pts.length; i += 2) {
          canvas.drawLine(
            pts[i].p,
            pts[i + 1].p,
            Paint()..color = Colors.white.withValues(alpha: 0.24 * snap)..strokeWidth = 1.2,
          );
        }
        pts.sort((a, b) => a.z.compareTo(b.z));
        for (final pt in pts) {
          final rad = 4.5 + (pt.z + 1) * 2.4;
          canvas.drawCircle(pt.p, rad * 1.85, Paint()..color = pt.col.withValues(alpha: 0.20));
          canvas.drawCircle(pt.p, rad, Paint()..color = pt.col);
        }
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset center, double fontSize, Color color) {
    final key = '$text|$fontSize|${color.toARGB32()}';
    final tp = _tpCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w800, height: 1.25),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _LiveDemoStagePainter old) =>
      old.kind != kind || old.accent != accent;
}
