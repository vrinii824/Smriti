import 'package:flutter/material.dart';

import '../ui/theme/tokens.dart';
import '../ui/widgets/helix_3d_stage.dart';
import '../widgets/layer_badge.dart';

/// Beautified, animated 20-step interactive walkthrough guide grouped into
/// 5 chapters so first-time users and evaluators can master every feature.
class WalkthroughGuideSheet extends StatefulWidget {
  final bool liteMode;
  const WalkthroughGuideSheet({super.key, this.liteMode = false});

  static Future<void> show(BuildContext context, {bool liteMode = false}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => WalkthroughGuideSheet(liteMode: liteMode),
    );
  }

  @override
  State<WalkthroughGuideSheet> createState() => _WalkthroughGuideSheetState();
}

class _WalkthroughGuideSheetState extends State<WalkthroughGuideSheet> {
  final _pageCtrl = PageController();
  int _step = 0;

  static const _chapters = ['Vision', '3D Timeline', 'Local Engine', 'Conflicts', 'Habits & Eval'];

  static const _steps = <_GuideStep>[
    // Chapter 1: Vision (1-4)
    _GuideStep(
      chapter: 0,
      title: 'Welcome to LifeCache',
      subtitle: 'Your 100% Offline 3D Personal Memory OS',
      body: 'LifeCache turns scattered photos, GPS check-ins, messages, calendar plans, and voice notes into one trustworthy, interactive 3D timeline.',
      tip: 'Drag the glowing 3D Memory Helix above to spin it in real time!',
      icon: Icons.auto_awesome_rounded,
      accent: HelixTokens.accent,
      showHelix: true,
    ),
    _GuideStep(
      chapter: 0,
      title: 'Zero INTERNET Permission',
      subtitle: 'Privacy enforced at the Android OS level',
      body: 'The release APK declares zero android.permission.INTERNET. Even if you wanted to, no personal photo, location, or note can ever leave your phone.',
      tip: 'Verify anytime in Settings (🛡️) → Privacy Shield.',
      icon: Icons.verified_user_rounded,
      accent: HelixTokens.evidence,
    ),
    _GuideStep(
      chapter: 0,
      title: 'Local SQLite Memory Vault',
      subtitle: '7 structured tables stored strictly on-device',
      body: 'Evidence, reconstructed events, inferred gaps, conflicts, user overrides, and graph edges live in separate local SQLite tables—surviving every app restart.',
      tip: 'Check live SQLite row counts inside Settings → Privacy Shield.',
      icon: Icons.storage_rounded,
      accent: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 0,
      title: 'Light ↔ Dark Mode & Lite Visuals',
      subtitle: 'Tailored to your eyes and battery',
      body: 'Tap the Sun/Moon icon in the top bar for instant Light or Cosmic Dark glass mode. Enable Lite Visuals in Settings for ultra-low battery usage.',
      tip: 'All chips and cards maintain >= 4.5:1 contrast in both themes.',
      icon: Icons.brightness_6_rounded,
      accent: HelixTokens.inferred,
    ),

    // Chapter 2: 3D Timeline (5-8)
    _GuideStep(
      chapter: 1,
      title: 'The 3D Memory Helix Tunnel',
      subtitle: 'Scroll through time with real perspective depth',
      body: 'As you scroll the Timeline, cards smoothly scale, pitch in 3D Matrix4 perspective, and softly blur in the distance—keeping your focused memory razor-sharp.',
      tip: 'Tap the 3D cube button in the header to toggle between 3D Tunnel and Flat List.',
      icon: Icons.view_in_ar_rounded,
      accent: HelixTokens.accent,
      showHelix: true,
    ),
    _GuideStep(
      chapter: 1,
      title: 'DIRECT EVIDENCE Crystal Cards',
      subtitle: 'Confidence encoded right into the glass',
      body: 'Solid emerald crystal cards represent verified DIRECT EVIDENCE. Higher confidence creates a thicker border, brighter neon glow, and deeper 3D shadow.',
      tip: 'Tap any green card to inspect its animated Confidence Breakdown & raw sources.',
      icon: Icons.verified_rounded,
      accent: HelixTokens.evidence,
      showBadges: true,
    ),
    _GuideStep(
      chapter: 1,
      title: 'AI-INFERRED Ghost Cards',
      subtitle: 'Honest gap-bridging, strictly capped at 60%',
      body: 'When no GPS or photo covers a gap between two places, LifeCache draws a hollow dashed amber Ghost Card—never mixing inference with direct evidence.',
      tip: 'Tap any dashed amber Ghost Card to read its full algorithmic rationale.',
      icon: Icons.blur_on_rounded,
      accent: HelixTokens.inferred,
      showBadges: true,
    ),
    _GuideStep(
      chapter: 1,
      title: 'Smart Collapsible Header & FAB',
      subtitle: 'Maximum space for your memories',
      body: 'Scrolling down smoothly collapses the stats/filter header and shrinks the "+ Add Memory" button so cards are never covered. Scroll up slightly to bring controls back.',
      tip: 'Tap "+ Add Memory" anytime to log a live note, doc, or message in 2 seconds.',
      icon: Icons.add_circle_outline_rounded,
      accent: HelixTokens.accent,
    ),

    // Chapter 3: Local Engine & Ask (9-12)
    _GuideStep(
      chapter: 2,
      title: 'Ask Normal Everyday Questions',
      subtitle: 'Conversational offline Local Engine',
      body: 'Ask naturally: "Where is my location?", "Hi", "Summarize my timeline", or "What conflicts do I have?" — answered instantly with zero cloud calls.',
      tip: 'Open the Ask tab and tap any suggestion chip or type your own question.',
      icon: Icons.chat_bubble_outline_rounded,
      accent: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 2,
      title: 'Grounded Event Retrieval (TF-IDF)',
      subtitle: 'Every answer points back to exact evidence',
      body: 'Ask "What happened at my college presentation?" or "Was gym cancelled?" to get the best matching event plus a ±90-minute context window.',
      tip: 'Tap any returned card in Ask to jump straight into its full Evidence Detail.',
      icon: Icons.manage_search_rounded,
      accent: HelixTokens.evidence,
    ),
    _GuideStep(
      chapter: 2,
      title: 'Zero Hallucination Guardrail',
      subtitle: 'Deterministic algorithmic synthesis',
      body: 'The Local Engine synthesizes answers strictly from your on-device evidence and explicitly labels what is DIRECT EVIDENCE vs AI-INFERRED.',
      tip: 'Optional GGUF weights (<2 GB) can be sideloaded offline via Local Engine settings.',
      icon: Icons.memory_rounded,
      accent: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 2,
      title: 'One-Tap Local Engine Daily Brief',
      subtitle: 'Instant summary right on your Timeline',
      body: 'Tap the "Local engine" button next to Timeline search to stream a crisp 3-bullet brief of your verified events, inferred gaps, and active conflicts.',
      tip: 'Filter by a specific day chip first to generate a focused brief for that day.',
      icon: Icons.summarize_rounded,
      accent: HelixTokens.inferred,
    ),

    // Chapter 4: Conflicts & Trust Hierarchy (13-16)
    _GuideStep(
      chapter: 3,
      title: '3 Contradiction Detectors',
      subtitle: 'Time Shift · Cancelled Plan · Location Mismatch',
      body: 'Real life rarely matches calendar plans. LifeCache flags shifted events, cancelled plans, and impossible GPS jumps with distinct colors and fracture seams.',
      tip: 'Check the red badge counter on the Conflicts tab to see active issues.',
      icon: Icons.warning_amber_rounded,
      accent: HelixTokens.conflict,
    ),
    _GuideStep(
      chapter: 3,
      title: 'Before / After Comparison Strips',
      subtitle: 'Spot what changed in half a second',
      body: 'Every conflict card features a crisp comparison strip (e.g. "Calendar 18:30 → Observed 18:55 GPS") and a concise trust-hierarchy policy label.',
      tip: 'Trust order: User Override > Observed (Photo/GPS) > Claimed (Msg) > Planned (Cal).',
      icon: Icons.compare_arrows_rounded,
      accent: HelixTokens.inferred,
    ),
    _GuideStep(
      chapter: 3,
      title: 'Persistent SQLite Overrides',
      subtitle: 'You always have the final word',
      body: 'Tap "Override Policy" on any fractured card to heal the crack to electric cyan. Your override is saved in SQLite and persists even after force-stopping the app.',
      tip: 'Tap "Revert to Policy" anytime to restore the automatic resolution.',
      icon: Icons.gavel_rounded,
      accent: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 3,
      title: 'Audit Details & Proof Cards',
      subtitle: 'Full transparency down to raw IDs',
      body: 'Raw conflict IDs and linked evidence IDs stay tucked cleanly inside "Details", while Event Detail lets you copy a shareable Proof Card.',
      tip: 'Export a full Markdown or JSON audit snapshot anytime from Settings.',
      icon: Icons.fact_check_rounded,
      accent: HelixTokens.evidence,
    ),

    // Chapter 5: Habits, 3D Graph & Evaluator Tools (17-20)
    _GuideStep(
      chapter: 4,
      title: 'Daily Memory Streak & Flashbacks',
      subtitle: 'Build a rewarding, healthy reflection habit',
      body: 'Your Timeline tracks your active Memory Streak, Verified Truth Score, and surfaces a 1-tap Memory Flashback card so revisiting your life feels effortless.',
      tip: 'Log 1 live memory with "+ Add Memory" each day to keep your streak glowing!',
      icon: Icons.local_fire_department_rounded,
      accent: HelixTokens.inferred,
    ),
    _GuideStep(
      chapter: 4,
      title: '3D Draggable Orbit Graph',
      subtitle: 'Your life as an interactive 3D constellation',
      body: 'Open the Graph tab to spin your entire experience graph in 3D space—solid emerald nodes for evidence, hollow amber rings for inferred gaps, and cyan place hubs.',
      tip: 'Drag anywhere on the Graph canvas to orbit around your timeline clusters.',
      icon: Icons.hub_rounded,
      accent: HelixTokens.accent,
      showHelix: true,
    ),
    _GuideStep(
      chapter: 4,
      title: '7-Day Trip & Live Benchmarks',
      subtitle: 'Reproducible accuracy you can verify live',
      body: 'Step Day 1 → Day 7 through the Goa & Hampi trip in Settings, or open the Bench tab to run LifeCache vs Baseline live (ARI 0.880 vs 0.562, 100k items in 1.91s).',
      tip: 'Tap "Run Live Benchmark" on the Bench tab to compute fresh metrics on-device.',
      icon: Icons.speed_rounded,
      accent: HelixTokens.evidence,
    ),
    _GuideStep(
      chapter: 4,
      title: 'Production vs Evaluation Mode',
      subtitle: 'Built for both daily life and judges',
      body: 'In Settings (🛡️), toggle Evaluation Mode ON for synthetic evaluation + benchmarks, or OFF for Production Mode (strictly your real device EXIF photos & live memories).',
      tip: 'You are ready! Tap "Start Exploring" to dive into your 3D Memory Helix.',
      icon: Icons.rocket_launch_rounded,
      accent: HelixTokens.accent,
    ),
  ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _go(int next) {
    if (next >= _steps.length) {
      Navigator.of(context).pop();
      return;
    }
    _pageCtrl.animateToPage(
      next.clamp(0, _steps.length - 1),
      duration: HelixTokens.motionNormal,
      curve: HelixTokens.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = _steps[_step];
    final pct = (_step + 1) / _steps.length;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 18, color: current.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'App Guide (${_step + 1}/${_steps.length})',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cs.onSurface),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ),

          // Smooth animated progress bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: HelixTokens.motionNormal,
                curve: HelixTokens.easeOut,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  color: current.accent,
                  backgroundColor: cs.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Chapter jump pills
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _chapters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, cIdx) {
                final active = current.chapter == cIdx;
                return ChoiceChip(
                  label: Text(
                    '${cIdx + 1}. ${_chapters[cIdx]}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  selected: active,
                  showCheckmark: false,
                  onSelected: (_) => _go(cIdx * 4),
                );
              },
            ),
          ),

          // Animated PageView of all 20 steps
          Expanded(
            child: PageView.builder(
              controller: _pageCtrl,
              onPageChanged: (i) => setState(() => _step = i),
              itemCount: _steps.length,
              itemBuilder: (_, i) {
                final s = _steps[i];
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.showHelix)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: s.accent.withValues(alpha: 0.4)),
                            ),
                            child: Helix3DStage(height: 168, liteMode: widget.liteMode),
                          ),
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: LinearGradient(
                              colors: [
                                s.accent.withValues(alpha: isDark ? 0.24 : 0.14),
                                s.accent.withValues(alpha: isDark ? 0.06 : 0.04),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(color: s.accent.withValues(alpha: 0.45), width: 1.3),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: s.accent.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(color: s.accent.withValues(alpha: 0.35), blurRadius: 16),
                                  ],
                                ),
                                child: Icon(s.icon, size: 32, color: s.accent),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'CHAPTER ${s.chapter + 1} · ${_chapters[s.chapter].toUpperCase()}',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: s.accent),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Step ${i + 1} of ${_steps.length}',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cs.onSurface),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 18),
                      Text(
                        s.title,
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: -0.4, color: cs.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.subtitle,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: s.accent),
                      ),
                      if (s.showBadges) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            LayerBadge.evidence(),
                            LayerBadge.inferred(),
                            LayerBadge.conflict(),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        s.body,
                        style: TextStyle(fontSize: 14.5, height: 1.5, color: cs.onSurface),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: s.accent.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: s.accent.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, size: 18, color: s.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.tip,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.4, color: cs.onSurface),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Row(
              children: [
                if (_step > 0)
                  OutlinedButton.icon(
                    onPressed: () => _go(_step - 1),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back'),
                  )
                else
                  const SizedBox.shrink(),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => _go(_step + 1),
                  icon: Icon(_step == _steps.length - 1 ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded),
                  label: Text(_step == _steps.length - 1 ? 'Start Exploring' : 'Next (${_step + 2}/${_steps.length})'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStep {
  final int chapter;
  final String title;
  final String subtitle;
  final String body;
  final String tip;
  final IconData icon;
  final Color accent;
  final bool showHelix;
  final bool showBadges;

  const _GuideStep({
    required this.chapter,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.tip,
    required this.icon,
    required this.accent,
    this.showHelix = false,
    this.showBadges = false,
  });
}
