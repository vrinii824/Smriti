import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/spotlight_anchors.dart';

class WalkthroughStepSpec {
  final int number;
  final String chapter;
  final String tabName;
  final int tabIndex;
  final bool openChecks;
  final GlobalKey? anchorKey;
  final String spotlightCue;
  final String title;
  final String whyBuilt;
  final String howItWorks;
  final IconData icon;
  final Color color;

  const WalkthroughStepSpec({
    required this.number,
    required this.chapter,
    required this.tabName,
    required this.tabIndex,
    this.openChecks = false,
    this.anchorKey,
    required this.spotlightCue,
    required this.title,
    required this.whyBuilt,
    required this.howItWorks,
    required this.icon,
    required this.color,
  });
}

/// Complete 20-Step Sparsh-Grade Cinematic Spotlight Coach-Mark Tour!
/// Every step punches a live illuminated cutout hole directly around the EXACT
/// widget on screen, auto-scrolls it into frame, and smoothly morphs the spotlight
/// beam from feature to feature across Story, Ask, Galaxy, Checks & Vault.
final List<WalkthroughStepSpec> kSmriti20Steps = [
  // Chapter 1 · Story & Living Cinema (1-6)
  WalkthroughStepSpec(
    number: 1,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.smritiBrand,
    spotlightCue: 'SPOTLIGHT: Smriti Brand & Emblem',
    title: '1. Meet Smriti — Second Memory',
    whyBuilt: 'Your daily memories scatter across Gallery, Calendar, WhatsApp, Voice Notes, PDFs & Maps.',
    howItWorks: 'Smriti weaves all 8 scattered phone signals back into one calm, private, searchable timeline on-device.',
    icon: Icons.auto_stories_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 2,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.heroStylePill,
    spotlightCue: 'SPOTLIGHT: 3D Hero Style Switcher',
    title: '2. Three Switchable 3D Hero Styles',
    whyBuilt: 'Different moods deserve different views of your day — 3D Prism, Truth Dial, or Clean Editorial.',
    howItWorks: 'Tap this glowing style pill anytime to transform the top Hero Stage live.',
    icon: Icons.auto_awesome_mosaic_rounded,
    color: HelixTokens.accentIndigo,
  ),
  WalkthroughStepSpec(
    number: 3,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.playFilmBtn,
    spotlightCue: 'SPOTLIGHT: Play Day Film Button',
    title: '3. 1-Tap "Play Day Film" Cinema',
    whyBuilt: 'Flat lists feel like spreadsheets — real life memories deserve living cinema.',
    howItWorks: 'Turns your day into an animated movie reel with live filling bars, route comets & honest proof badges.',
    icon: Icons.play_circle_fill_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 4,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.shareStoryBtn,
    spotlightCue: 'SPOTLIGHT: Share Story Posters',
    title: '4. 3× High-Res PNG Share Posters',
    whyBuilt: 'Friends love recapping trips, college fests & memorable days on WhatsApp and Instagram.',
    howItWorks: 'Pick Midnight, Editorial Cream, or holographic ✦ Aurora and share a crisp PNG poster image in 1 tap.',
    icon: Icons.ios_share_rounded,
    color: HelixTokens.evidenceGlow,
  ),
  WalkthroughStepSpec(
    number: 5,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.recap14DayBtn,
    spotlightCue: 'SPOTLIGHT: 14-Day Daily Recap',
    title: '5. 14-Day Daily Recap & Distance',
    whyBuilt: 'You need a clean day-by-day summary showing places visited and km travelled at a glance.',
    howItWorks: 'Tap here to browse any of the past 14 days with Direct Evidence strictly separated from Inferred Gaps.',
    icon: Icons.calendar_view_week_rounded,
    color: HelixTokens.evidence,
  ),
  WalkthroughStepSpec(
    number: 6,
    chapter: 'Ch 1 · Meet Smriti',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.filterRow,
    spotlightCue: 'SPOTLIGHT: Honesty Filter Strip',
    title: '6. Verified Facts vs Estimated Gaps',
    whyBuilt: 'Normal AI apps silently mix guesses with real records — destroying trust.',
    howItWorks: 'Filter instantly between Verified Facts (Emerald), Estimated Bridges (Dashed Amber), Checks & ★ Highlights.',
    icon: Icons.verified_rounded,
    color: HelixTokens.inferredGlow,
  ),

  // Chapter 2 · Ask My Life & Offline AI Minds (7-11)
  WalkthroughStepSpec(
    number: 7,
    chapter: 'Ch 2 · Ask & AI',
    tabName: 'Ask',
    tabIndex: 1,
    anchorKey: SpotlightAnchors.askMindPill,
    spotlightCue: 'SPOTLIGHT: Active On-Device AI Mind',
    title: '7. Zero-Jargon Offline AI Minds',
    whyBuilt: 'Your personal memories are sacred — AI must run right inside your phone RAM with zero cloud uploads.',
    howItWorks: 'Tap this pill to switch between Instant Brain, Smart Mind, Deep Mind, or Genius Mind — works in Airplane Mode!',
    icon: Icons.psychology_rounded,
    color: HelixTokens.accentIndigo,
  ),
  WalkthroughStepSpec(
    number: 8,
    chapter: 'Ch 2 · Ask & AI',
    tabName: 'Ask',
    tabIndex: 1,
    anchorKey: SpotlightAnchors.askChips,
    spotlightCue: 'SPOTLIGHT: Smart Live Recall Chips',
    title: '8. Live GPS, English & Hinglish Recall',
    whyBuilt: 'Recalling your life should feel like texting a trusted friend — not digging through folders.',
    howItWorks: 'Ask "Where am I right now?" (pulls live GPS!), "Summarize today", or "Gym cancel hua kya?" — 100% private.',
    icon: Icons.chat_bubble_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 9,
    chapter: 'Ch 2 · Ask & AI',
    tabName: 'Ask',
    tabIndex: 1,
    anchorKey: SpotlightAnchors.askInputBar,
    spotlightCue: 'SPOTLIGHT: Grounded Ask Composer',
    title: '9. Zero-Hallucination Split Drawers',
    whyBuilt: 'An AI that invents dates or claims you went to skipped plans cannot be trusted.',
    howItWorks: 'Every answer separates ✓ Verified Moments, Skipped Plans & Estimated Bridges — guarded by our Fact Checker.',
    icon: Icons.fact_check_rounded,
    color: HelixTokens.evidence,
  ),
  WalkthroughStepSpec(
    number: 10,
    chapter: 'Ch 2 · Proof & AI',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.firstMomentCard,
    spotlightCue: 'SPOTLIGHT: Living Moment & AI Insight',
    title: '10. Living Spine, Photos, OCR & AI',
    whyBuilt: 'Every memory — photo, voice note, PDF or auto-fetched stop — deserves instant on-device insight.',
    howItWorks: 'Tap any moment for pinch-to-zoom photos, offline ML Kit OCR text reading, playable voice notes & AI analysis.',
    icon: Icons.auto_awesome_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 11,
    chapter: 'Ch 2 · Capture',
    tabName: 'Story',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.dropMemoryFab,
    spotlightCue: 'SPOTLIGHT: + Drop Memory Button',
    title: '11. 2-Second Voice, Note, GPS & Doc Drop',
    whyBuilt: 'When an exam hint or receipt happens live, full journaling is too slow.',
    howItWorks: 'Tap + Drop Memory to record a voice note, pin GPS, attach a PDF/PPT, or save a quick note — analyzed instantly!',
    icon: Icons.add_circle_rounded,
    color: HelixTokens.accent,
  ),

  // Chapter 3 · 3D Galaxy & Reality Checks (12-15)
  WalkthroughStepSpec(
    number: 12,
    chapter: 'Ch 3 · 3D Galaxy',
    tabName: 'Galaxy',
    tabIndex: 2,
    anchorKey: SpotlightAnchors.galaxyCanvas,
    spotlightCue: 'SPOTLIGHT: Interactive 3D Galaxy',
    title: '12. Orbit Your Memories in 3D Space',
    whyBuilt: 'Humans remember life as clusters of places and journeys — not flat spreadsheet rows.',
    howItWorks: 'Drag to spin your day in 3D! Emerald orbs are Verified Moments, cyan rings are Places & amber arcs are Estimates.',
    icon: Icons.hub_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 13,
    chapter: 'Ch 3 · Checks',
    tabName: 'Checks',
    tabIndex: 2,
    openChecks: true,
    anchorKey: SpotlightAnchors.galaxyDrawerTabs,
    spotlightCue: 'SPOTLIGHT: Reality Checks Drawer',
    title: '13. Skipped Plans Caught Automatically',
    whyBuilt: 'Calendars stay outdated when you cancel plans — your second memory must reflect real life.',
    howItWorks: 'When messages contradict a calendar plan, Smriti flags it here so you confirm or override in 1 tap.',
    icon: Icons.event_busy_rounded,
    color: HelixTokens.conflict,
  ),
  WalkthroughStepSpec(
    number: 14,
    chapter: 'Ch 3 · Checks',
    tabName: 'Checks',
    tabIndex: 2,
    openChecks: true,
    anchorKey: SpotlightAnchors.galaxyDrawerTabs,
    spotlightCue: 'SPOTLIGHT: Delay & GPS Glitch Guard',
    title: '14. Catches Delays & Impossible Travel',
    whyBuilt: 'Real phones have noisy GPS jumps and shifted meetings that corrupt ordinary timelines.',
    howItWorks: 'Smriti isolates impossible >150 km/h GPS glitches and saves every user confirmation permanently in SQLite.',
    icon: Icons.compare_arrows_rounded,
    color: HelixTokens.inferred,
  ),
  WalkthroughStepSpec(
    number: 15,
    chapter: 'Ch 3 · Places',
    tabName: 'Places',
    tabIndex: 2,
    anchorKey: SpotlightAnchors.galaxyDrawerTabs,
    spotlightCue: 'SPOTLIGHT: Human Place Memory',
    title: '15. Warm Human Place Names Everywhere',
    whyBuilt: 'Nobody thinks in raw GPS coordinates — we remember cafés, campuses & landmarks.',
    howItWorks: 'Smriti converts raw GPS fixes into crisp human place names on-device and tracks visits in Places.',
    icon: Icons.place_rounded,
    color: HelixTokens.evidence,
  ),

  // Chapter 4 & 5 · Real Phone Vault, Capture & Mastery (16-20)
  WalkthroughStepSpec(
    number: 16,
    chapter: 'Ch 4 · Vault',
    tabName: 'Vault',
    tabIndex: 3,
    anchorKey: SpotlightAnchors.vaultSyncBtn,
    spotlightCue: 'SPOTLIGHT: 1-Tap 8-Signal Phone Sync',
    title: '16. All 8 Real Android Signals Woven',
    whyBuilt: 'A true second memory weaves your real life across every app on your phone.',
    howItWorks: 'Syncs Photos, Screenshots + OCR, Voice Notes, 24/7 Locations, Calendar, Messages, PDFs/PPTs & App Activity!',
    icon: Icons.phone_android_rounded,
    color: HelixTokens.accent,
  ),
  WalkthroughStepSpec(
    number: 17,
    chapter: 'Ch 4 · Vault',
    tabName: 'Vault',
    tabIndex: 3,
    anchorKey: SpotlightAnchors.vaultMindsCard,
    spotlightCue: 'SPOTLIGHT: Offline AI Minds Vault',
    title: '17. Download Once · Airplane-Mode AI',
    whyBuilt: 'Cloud AI leaks your private journal. On-device AI keeps every word strictly inside your phone.',
    howItWorks: 'Manage Smart, Deep & Genius Minds here — once downloaded, your active AI brain stays ready across launches.',
    icon: Icons.airplanemode_active_rounded,
    color: HelixTokens.evidenceGlow,
  ),
  WalkthroughStepSpec(
    number: 18,
    chapter: 'Ch 5 · Control',
    tabName: 'Vault',
    tabIndex: 3,
    anchorKey: SpotlightAnchors.vaultCaptureCard,
    spotlightCue: 'SPOTLIGHT: 24/7 Capture & Notification',
    title: '18. Opt-In Capture & Quick Notification',
    whyBuilt: 'Background capture must always be transparent, opt-in, and controllable in 1 tap.',
    howItWorks: 'Toggle Background Location, Auto-Photos & Offline OCR separately — with Pause/Resume right in the notification shade!',
    icon: Icons.notifications_active_rounded,
    color: HelixTokens.evidence,
  ),
  WalkthroughStepSpec(
    number: 19,
    chapter: 'Ch 5 · Records',
    tabName: 'Vault',
    tabIndex: 3,
    anchorKey: SpotlightAnchors.vaultRecordsBtn,
    spotlightCue: 'SPOTLIGHT: Records & JSON Manager',
    title: '19. Full CRUD & 500-Row JSON Import',
    whyBuilt: 'Your memory belongs to you — fully editable, portable, and verifiable anytime.',
    howItWorks: 'Add, edit or delete any record, import up to 500 JSON rows with itemized validation errors, or export/wipe cleanly.',
    icon: Icons.tune_rounded,
    color: HelixTokens.accentIndigo,
  ),
  WalkthroughStepSpec(
    number: 20,
    chapter: 'Ch 5 · Mastery',
    tabName: 'Top Bar',
    tabIndex: 0,
    anchorKey: SpotlightAnchors.privacyEvalPill,
    spotlightCue: 'SPOTLIGHT: Zero-Cloud & Live Demos',
    title: '20. Zero Cloud + Every "i" = Live Demo',
    whyBuilt: 'Zero accounts, zero cloud, Android backup disabled — and every feature proves itself live.',
    howItWorks: 'Tap this top badge (or any glowing amber "i" icon) to inspect Origin Stories, 100K benchmarks & Live Cinematic Demos!',
    icon: Icons.science_rounded,
    color: HelixTokens.evidenceGlow,
  ),
];

/// TRUE SPARSH-GRADE CINEMATIC SPOTLIGHT COACH-MARK OVERLAY!
/// Dims the entire live screen EXCEPT a razor-sharp glowing punched-out spotlight
/// window hugging the exact real feature widget (`GlobalKey`), glides smoothly
/// between features, auto-scrolls targets into view, and positions a crisp
/// frosted-glass callout + glowing directional arrow on the non-overlapping side.
class AppWalkthroughOverlay extends StatefulWidget {
  final int stepIndex;
  final ValueChanged<int> onSelectStep;
  final VoidCallback onClose;

  const AppWalkthroughOverlay({
    super.key,
    required this.stepIndex,
    required this.onSelectStep,
    required this.onClose,
  });

  @override
  State<AppWalkthroughOverlay> createState() => _AppWalkthroughOverlayState();
}

class _AppWalkthroughOverlayState extends State<AppWalkthroughOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _morphCtrl;
  late final AnimationController _autoCtrl;

  Rect _fromRect = const Rect.fromLTWH(20, 120, 320, 120);
  Rect _toRect = const Rect.fromLTWH(20, 120, 320, 120);
  bool _hasMeasured = false;
  bool _autoPlay = false;
  int _measureEpoch = 0;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
    _morphCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _autoCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted && _autoPlay) {
          if (widget.stepIndex + 1 < kSmriti20Steps.length) {
            widget.onSelectStep(widget.stepIndex + 1);
          } else {
            setState(() => _autoPlay = false);
            widget.onClose();
          }
        }
      });
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant AppWalkthroughOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepIndex != widget.stepIndex) {
      _scheduleMeasure();
      if (_autoPlay) {
        _autoCtrl
          ..reset()
          ..forward();
      }
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _morphCtrl.dispose();
    _autoCtrl.dispose();
    super.dispose();
  }

  void _toggleAutoPlay() {
    HapticFeedback.selectionClick();
    setState(() => _autoPlay = !_autoPlay);
    if (_autoPlay) {
      _autoCtrl
        ..reset()
        ..forward();
    } else {
      _autoCtrl.stop();
    }
  }

  void _scheduleMeasure() {
    final epoch = ++_measureEpoch;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || epoch != _measureEpoch) return;
      final idx = widget.stepIndex.clamp(0, kSmriti20Steps.length - 1);
      final step = kSmriti20Steps[idx];
      final key = step.anchorKey;

      // Wait briefly if tab just switched so target subtree mounts cleanly
      if (key?.currentContext == null) {
        await Future<void>.delayed(const Duration(milliseconds: 110));
        if (!mounted || epoch != _measureEpoch) return;
      }

      final ctx = key?.currentContext;
      if (ctx != null && ctx.mounted) {
        try {
          await Scrollable.ensureVisible(
            ctx,
            alignment: 0.34,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        } catch (_) {}
      }

      if (!mounted || epoch != _measureEpoch) return;
      // Measure final rect after scroll settles
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || epoch != _measureEpoch) return;
        _measureAndAnimateTo(key);
      });
    });
  }

  void _measureAndAnimateTo(GlobalKey? key) {
    final media = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    Rect? measured;

    final ctx = key?.currentContext;
    if (ctx != null && ctx.mounted) {
      final ro = ctx.findRenderObject();
      if (ro is RenderBox && ro.hasSize && ro.size.width > 4 && ro.size.height > 4) {
        final topLeft = ro.localToGlobal(Offset.zero);
        const pad = 7.0;
        final raw = Rect.fromLTWH(
          topLeft.dx - pad,
          topLeft.dy - pad,
          ro.size.width + pad * 2,
          ro.size.height + pad * 2,
        );
        // Clamp neatly within visible viewport
        final clampedLeft = raw.left.clamp(6.0, media.width - 44.0);
        final clampedTop = raw.top.clamp(safeTop + 2.0, media.height - safeBottom - 44.0);
        final clampedRight = raw.right.clamp(clampedLeft + 36.0, media.width - 6.0);
        final clampedBottom = raw.bottom.clamp(clampedTop + 32.0, media.height - safeBottom - 6.0);
        // Cap excessively tall cards so the opposite-side tooltip always has generous breathing room
        final maxH = media.height * 0.36;
        final finalBottom = (clampedBottom - clampedTop) > maxH ? clampedTop + maxH : clampedBottom;
        measured = Rect.fromLTRB(clampedLeft, clampedTop, clampedRight, finalBottom);
      }
    }

    final fallback = Rect.fromLTWH(
      16,
      safeTop + 66,
      media.width - 32,
      math.min(180, media.height * 0.24),
    );
    final nextRect = measured ?? fallback;

    setState(() {
      if (!_hasMeasured) {
        _fromRect = nextRect;
        _toRect = nextRect;
        _hasMeasured = true;
        _morphCtrl.value = 1.0;
      } else {
        _fromRect = _currentRect();
        _toRect = nextRect;
        _morphCtrl
          ..reset()
          ..forward();
      }
    });
  }

  Rect _currentRect() {
    final t = Curves.easeOutCubic.transform(_morphCtrl.value.clamp(0.0, 1.0));
    return Rect.lerp(_fromRect, _toRect, t) ?? _toRect;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final idx = widget.stepIndex.clamp(0, kSmriti20Steps.length - 1);
    final step = kSmriti20Steps[idx];

    const chapterAnchors = [
      ('Story', 0),
      ('Ask AI', 6),
      ('Galaxy', 11),
      ('Checks', 12),
      ('Vault', 15),
    ];

    return AnimatedBuilder(
      animation: Listenable.merge([_pulseCtrl, _morphCtrl]),
      builder: (context, _) {
        final target = _currentRect();
        final placeBelow = target.center.dy < media.height * 0.49;

        // Compute smart non-overlapping callout position (opposite side of spotlight!)
        final double? cardTop = placeBelow
            ? (target.bottom + 20).clamp(pad.top + 60, media.height - pad.bottom - 295)
            : null;
        final double? cardBottom = !placeBelow
            ? (media.height - target.top + 20).clamp(pad.bottom + 72, media.height - pad.top - 295)
            : null;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Full-screen Dimmed Obsidian Scrim with TRUE Glowing Hole-Punch Cutout & Pointer Arrow!
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                // Tapping inside the glowing spotlight target advances smoothly!
                if (target.inflate(14).contains(d.globalPosition)) {
                  HapticFeedback.selectionClick();
                  if (idx + 1 < kSmriti20Steps.length) {
                    widget.onSelectStep(idx + 1);
                  } else {
                    widget.onClose();
                  }
                }
              },
              child: CustomPaint(
                painter: _SpotlightCutoutPainter(
                  hole: target,
                  accent: step.color,
                  pulse: _pulseCtrl.value,
                  arrowBelow: placeBelow,
                ),
                child: const SizedBox.expand(),
              ),
            ),

            // Sleek Compact Frosted-Glass Callout Card (auto-docked opposite the illuminated widget!)
            Positioned(
              left: 14,
              right: 14,
              top: cardTop,
              bottom: cardBottom,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(15, 11, 15, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: isDark ? const Color(0xF50B1325) : const Color(0xFAFFFFFF),
                    border: Border.all(color: step.color.withValues(alpha: 0.72), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: step.color.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.22),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header: Icon + Step Badge + Auto-Cinema Play/Pause + All 20 + Exit
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: step.color.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: step.color.withValues(alpha: 0.55)),
                            ),
                            child: Icon(step.icon, size: 17, color: step.color),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        step.spotlightCue,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.4,
                                          color: step.color,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: step.color.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                      ),
                                      child: Text(
                                        '${idx + 1}/20',
                                        style: TextStyle(
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w900,
                                          color: step.color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  step.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.8,
                                    fontWeight: FontWeight.w900,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Cinema Auto-Glide Toggle
                          InkWell(
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                            onTap: _toggleAutoPlay,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _autoPlay
                                    ? step.color.withValues(alpha: 0.22)
                                    : cs.surfaceContainerHighest.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                border: Border.all(
                                  color: _autoPlay ? step.color : cs.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _autoPlay ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    size: 13,
                                    color: _autoPlay ? step.color : cs.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Auto',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: _autoPlay ? step.color : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            padding: EdgeInsets.zero,
                            tooltip: 'All 20 Steps',
                            onPressed: () => _showAll20Directory(context, idx),
                            icon: Icon(Icons.format_list_numbered_rounded, size: 18, color: cs.onSurfaceVariant),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            padding: EdgeInsets.zero,
                            tooltip: 'Exit Tour',
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              widget.onClose();
                            },
                            icon: Icon(Icons.close_rounded, size: 18, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),

                      // Progress hairline (fills live when Auto-Cinema mode is playing!)
                      AnimatedBuilder(
                        animation: _autoCtrl,
                        builder: (_, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _autoPlay
                                ? ((idx + _autoCtrl.value) / kSmriti20Steps.length).clamp(0.0, 1.0)
                                : (idx + 1) / kSmriti20Steps.length,
                            minHeight: 3.5,
                            backgroundColor: cs.surfaceContainerHighest,
                            color: step.color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),

                      // 5 quick chapter jump chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var c = 0; c < chapterAnchors.length; c++) ...[
                              InkWell(
                                borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  widget.onSelectStep(chapterAnchors[c].$2);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                    color: idx >= chapterAnchors[c].$2 &&
                                            (c + 1 == chapterAnchors.length || idx < chapterAnchors[c + 1].$2)
                                        ? step.color.withValues(alpha: 0.22)
                                        : cs.surfaceContainerHighest.withValues(alpha: 0.55),
                                    border: Border.all(
                                      color: idx >= chapterAnchors[c].$2 &&
                                              (c + 1 == chapterAnchors.length || idx < chapterAnchors[c + 1].$2)
                                          ? step.color.withValues(alpha: 0.68)
                                          : cs.outlineVariant,
                                    ),
                                  ),
                                  child: Text(
                                    chapterAnchors[c].$1,
                                    style: TextStyle(
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w800,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                              if (c + 1 < chapterAnchors.length) const SizedBox(width: 5),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Origin Story highlight box
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                        decoration: BoxDecoration(
                          color: step.color.withValues(alpha: isDark ? 0.12 : 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: step.color.withValues(alpha: 0.30)),
                        ),
                        child: Text(
                          'Why we built this: ${step.whyBuilt}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.4, height: 1.32, fontWeight: FontWeight.w700, color: cs.onSurface),
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Concise feature explanation
                      Text(
                        step.howItWorks,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.8, height: 1.35, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 9),

                      // Navigation + Live Interactive Try Action
                      Row(
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 11),
                            ),
                            onPressed: idx > 0
                                ? () {
                                    HapticFeedback.selectionClick();
                                    widget.onSelectStep(idx - 1);
                                  }
                                : null,
                            child: const Text('Back', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                          if (idx == 1) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  final vals = StoryHeroStyle.values;
                                  state.setHeroStyle(vals[(vals.indexOf(state.heroStyle) + 1) % vals.length]);
                                },
                                child: const Text(
                                  'Switch Style',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.2, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ] else
                            const Spacer(),
                          if (idx == 1) const Spacer(),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 13),
                              backgroundColor: step.color,
                              foregroundColor: HelixTokens.bgVoid,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              if (idx + 1 < kSmriti20Steps.length) {
                                widget.onSelectStep(idx + 1);
                              } else {
                                widget.onClose();
                              }
                            },
                            icon: Icon(
                              idx + 1 == kSmriti20Steps.length ? Icons.check_rounded : Icons.arrow_forward_rounded,
                              size: 15,
                            ),
                            label: Text(
                              idx + 1 == kSmriti20Steps.length ? 'Finish Tour' : 'Next (${idx + 1}/20)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAll20Directory(BuildContext context, int activeIdx) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cs.surface,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          builder: (_, ctrl) => ListView.separated(
            controller: ctrl,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: kSmriti20Steps.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Complete 20-Step Spotlight Tour',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                      Text(
                        'Tap any step to fly the live spotlight directly onto that feature.',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                );
              }
              final s = kSmriti20Steps[i - 1];
              final sel = (i - 1) == activeIdx;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: sel ? s.color : cs.outlineVariant),
                ),
                tileColor: sel ? s.color.withValues(alpha: 0.14) : cs.surfaceContainerHighest.withValues(alpha: 0.45),
                leading: CircleAvatar(
                  radius: 17,
                  backgroundColor: s.color.withValues(alpha: 0.20),
                  child: Icon(s.icon, size: 17, color: s.color),
                ),
                title: Text(
                  s.title,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                ),
                subtitle: Text(
                  '${s.tabName} · ${s.whyBuilt}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(ctx).pop();
                  widget.onSelectStep(i - 1);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Paints the full-screen obsidian dim veil with a TRUE even-odd punched-out
/// rounded spotlight window, animated neon pulse aura, cinema viewfinder corner
/// brackets, and a glowing directional pointer triangle aimed at the callout!
class _SpotlightCutoutPainter extends CustomPainter {
  final Rect hole;
  final Color accent;
  final double pulse;
  final bool arrowBelow;

  const _SpotlightCutoutPainter({
    required this.hole,
    required this.accent,
    required this.pulse,
    required this.arrowBelow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(hole, const Radius.circular(18));

    // 1. Dark cinema scrim with exact punched-out illuminated hole!
    final scrimPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(rr)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(scrimPath, Paint()..color = const Color(0xD4030712));

    // 2. Pulsing outer holographic halo ring
    final wave = 0.5 + 0.5 * math.sin(pulse * math.pi * 2);
    final outerInflate = 4.0 + wave * 6.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(hole.inflate(outerInflate), Radius.circular(18 + outerInflate * 0.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = accent.withValues(alpha: (0.48 - wave * 0.28).clamp(0.10, 0.55)),
    );

    // 3. Crisp glowing spotlight frame rim
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = accent.withValues(alpha: 0.92),
    );

    // 4. Four sleek cinema viewfinder corner brackets
    final bLen = math.min(18.0, math.min(hole.width, hole.height) * 0.30);
    final bp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.90);
    final l = hole.left - 3;
    final r = hole.right + 3;
    final t = hole.top - 3;
    final b = hole.bottom + 3;
    canvas.drawPath(Path()..moveTo(l, t + bLen)..lineTo(l, t)..lineTo(l + bLen, t), bp);
    canvas.drawPath(Path()..moveTo(r - bLen, t)..lineTo(r, t)..lineTo(r, t + bLen), bp);
    canvas.drawPath(Path()..moveTo(l, b - bLen)..lineTo(l, b)..lineTo(l + bLen, b), bp);
    canvas.drawPath(Path()..moveTo(r - bLen, b)..lineTo(r, b)..lineTo(r, b - bLen), bp);

    // 5. Glowing directional beacon triangle connecting spotlight to callout card
    final ax = hole.center.dx.clamp(42.0, size.width - 42.0);
    final arrowPath = Path();
    if (arrowBelow) {
      final tipY = hole.bottom + 6;
      arrowPath
        ..moveTo(ax, tipY)
        ..lineTo(ax - 9, tipY + 12)
        ..lineTo(ax + 9, tipY + 12)
        ..close();
    } else {
      final tipY = hole.top - 6;
      arrowPath
        ..moveTo(ax, tipY)
        ..lineTo(ax - 9, tipY - 12)
        ..lineTo(ax + 9, tipY - 12)
        ..close();
    }
    canvas.drawPath(arrowPath, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _SpotlightCutoutPainter old) =>
      old.hole != hole || old.accent != accent || old.pulse != pulse || old.arrowBelow != arrowBelow;
}

/// Backward-compatible launcher so any caller starts the live Spotlight Tour!
class WalkthroughGuideSheet {
  static Future<void> show(
    BuildContext context, {
    bool liteMode = false,
    ValueChanged<int>? onJumpToTab,
  }) async {
    await context.read<LifeCacheProvider>().startInteractiveWalkthrough(startAt: 0);
  }
}
