import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../screens/benchmark_screen.dart';
import '../screens/insights_screen.dart';
import '../screens/settings_screen.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import 'evaluator_live_demo_screen.dart';

/// All 12 Evaluator topics mapped 1-to-1 to SNH-AD-05 judging requirements and
/// everyday consumer features. Each exposes a floating `i` badge when Judge Mode
/// is ON (and is completely compiled out when `PLAY_STORE_BUILD=true`).
enum SmritiEvalTopic {
  storyReconstruction,
  dayFilmReplay,
  evidenceVsInference,
  confidenceMath,
  realityCheck,
  askMemoryChat,
  offlineMindLlm,
  multimodalIngest,
  memoryDropCapture,
  galaxy3dGraph,
  temporalAlignment,
  privacyVaultAudit,
}

class SmritiEvalGuideItem {
  final SmritiEvalTopic topic;
  final String title;
  final String category;
  final String rubricTag;
  final String originStory;
  final String whatItDoes;
  final List<String> howToTest;
  final String underTheHood;
  final int tabIndex;

  const SmritiEvalGuideItem({
    required this.topic,
    required this.title,
    required this.category,
    required this.rubricTag,
    required this.originStory,
    required this.whatItDoes,
    required this.howToTest,
    required this.underTheHood,
    required this.tabIndex,
  });
}

const Map<SmritiEvalTopic, SmritiEvalGuideItem> kSmritiEvalGuides = {
  SmritiEvalTopic.storyReconstruction: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.storyReconstruction,
    title: 'Living Story Reconstruction',
    category: 'Core SNH-AD-05 Engine',
    rubricTag: 'Timeline Reconstruction & Clustering',
    originStory:
        'After a packed college presentation or a Goa trip, your day is shattered across 8 apps — gallery photos, screenshots, voice notes, a moved calendar invite, and buried WhatsApp chats. Nobody should spend 20 minutes digging through 8 scattered apps just to remember Thursday morning.',
    whatItDoes:
        'Automatically clusters fragmented photos, screenshots, voice notes, GPS fixes, documents, messages, app sessions, and calendar invites into one chronological living story with smart human chapter titles.',
    howToTest: [
      'Load the Thursday College Presentation Story from EVAL or Story.',
      'Observe 09:12 Campus → 09:40 Slides → 10:03 Audio → 10:21 Photo → 10:45 PDF → 11:15 Exit woven into one 99–100% Verified chapter.',
      'Switch between 3 Hero Styles (3D Prism · Clarity Dial · Editorial) at the top.',
    ],
    underTheHood:
        'Pure-Dart LifeCacheEngine spatio-temporal clustering (maxGap 30m, maxStayDistance 300m, ARI 0.880 vs 0.562 baseline, Kendall τ = 1.000, 100K signals in 1.9 s).',
    tabIndex: 0,
  ),
  SmritiEvalTopic.dayFilmReplay: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.dayFilmReplay,
    title: 'Play Day Film & Shareable Card',
    category: 'Cinematic Consumer Delight',
    rubricTag: 'UX Polish & Everyday Impact',
    originStory:
        'Scrolling flat rows feels like reading a bank statement, while real memories feel like cinema. We wanted people to relive any day like a 60fps story film and share a verified Day Story Card with friends in 1 tap.',
    whatItDoes:
        'Animates every moment of a selected day in a full-screen 60fps memory film with kinetic scene art, photo collages, honest Verified/Estimated seals, and a 2-template Share to WhatsApp/Friends poster card.',
    howToTest: [
      'Tap "Play Day Film" on the Story Hero stage.',
      'Tap left/right to jump scenes or let auto-play glide through Verified & Estimated moments.',
      'Tap "Share Card" to toggle Obsidian/Editorial Cream templates and share via Android.',
    ],
    underTheHood:
        'RepaintBoundary-isolated 60/120fps CustomPainter kinetic scene stage + native Android Intent.ACTION_SEND sharing via MediaShareHelper.kt.',
    tabIndex: 0,
  ),
  SmritiEvalTopic.evidenceVsInference: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.evidenceVsInference,
    title: 'Verified vs Estimated Separation',
    category: 'Radical Honesty Guardrail',
    rubricTag: 'Direct Evidence vs AI Inference',
    originStory:
        'Modern "AI memory" tools smoothly hallucinate missing periods and blend guesses with real facts. For a student proving attendance, a freelancer logging hours, or a family recalling a trip, a fake memory destroys trust forever.',
    whatItDoes:
        'Physically separates directly witnessed moments (solid emerald cards) from deduced travel or routine gaps (hollow dashed amber bridges hard-capped at 60% confidence) with plain-English math.',
    howToTest: [
      'Filter Story by "Estimated ✦" to isolate inferred travel/routine bridges.',
      'Tap any dashed amber bridge (e.g., Hostel → Campus) to read the exact distance, speed, and gap rationale.',
      'Open SQLite Proof in EVAL to confirm separate `events` and `inferred_events` tables.',
    ],
    underTheHood:
        'Separate Event vs InferredEvent types and separate SQLite tables (`events` vs `inferred_events`). Inference confidence is mathematically bounded by `cfg.inferredConfidenceCap = 0.60`.',
    tabIndex: 0,
  ),
  SmritiEvalTopic.confidenceMath: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.confidenceMath,
    title: 'Explainable Proof Confidence',
    category: 'Transparent Scoring',
    rubricTag: 'Evidence Confidence Calibration',
    originStory:
        'A single unconfirmed calendar invite is NOT as trustworthy as a moment backed by GPS + photos + voice audio. Yet normal apps display both identically. We built a transparent proof meter anyone can verify.',
    whatItDoes:
        'Calculates every moment\'s Clarity score from independent signal priors (Geotagged Photo 0.90, GPS 0.75, Voice 0.70, Calendar 0.40) and explicit penalties, displaying the exact breakdown when you tap any card.',
    howToTest: [
      'Tap any Verified Moment card in Story to open Moment Proof.',
      'Inspect the line-by-line Noisy-OR factors (Photo, GPS, Voice, Calendar priors & penalties).',
      'Compare a multi-signal moment (~99%) against a single-signal (~64%) or skipped entry (~7%).',
    ],
    underTheHood:
        'Noisy-OR fusion `1 - Π(1 - p_i)` with single-item (×0.85), naive-EXIF (×0.95), and cancelled (×0.20) consistency adjustments. Held-out ECE 0.184 vs 0.400 naive baseline.',
    tabIndex: 0,
  ),
  SmritiEvalTopic.realityCheck: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.realityCheck,
    title: 'Reality Check (Conflict Resolver)',
    category: 'Truth vs Schedule',
    rubricTag: 'Contradiction Handling & Overrides',
    originStory:
        'Every Indian student has a Google Calendar full of lies: "6:30 PM Gym" skipped via WhatsApp, a "1:00 PM Coffee" that actually happened at 2:25 PM, or a photo whose GPS glitched 120 km away. We built Reality Check so real life wins over outdated plans.',
    whatItDoes:
        'Detects Cancelled Plans, Time Shifts, and Impossible GPS Jumps (>150 km/h) using a clear trust hierarchy (`You > Observed > Texted > Planned`) with clear 2-choice Confirm or Override buttons saved in SQLite.',
    howToTest: [
      'Open Galaxy → Checks sheet (or tap the "Reality Checks waiting" banner on Story).',
      'Review Calendar 18:30 Gym vs Text "Skipping gym" and tap "✓ Yes, Skipped" or "Actually Went".',
      'Restart the app to verify your choice persists cleanly inside SQLite.',
    ],
    underTheHood:
        '3 deterministic detectors in `contradict.dart` with stable FNV-1a conflict IDs stored in SQLite `overrides` & `app_meta`. Held-out recall 97.5% across low/medium/high noise.',
    tabIndex: 2,
  ),
  SmritiEvalTopic.askMemoryChat: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.askMemoryChat,
    title: 'Ask My Life (English & Hinglish)',
    category: 'Conversational Recall',
    rubricTag: 'Experience Query Reconstruction',
    originStory:
        'Remembering should feel like texting your sharpest friend — "Thursday presentation" or "Gym cancel hua kya?" — with instant proof cards showing exactly where every answer came from.',
    whatItDoes:
        'Multi-turn conversational chat over your private timeline supporting English & Hinglish queries, returning clear answers with 3 split citation drawers: Verified Moments, Skipped Plans, and tappable Estimated Bridges.',
    howToTest: [
      'Open the Ask tab and tap "Thursday presentation" or "Summarize my day".',
      'Try a Hinglish follow-up like "Gym cancel hua kya?" or "Places I visited".',
      'Tap any Verified Moment or Estimated Bridge chip below the reply to verify citations.',
    ],
    underTheHood:
        'BM25-weighted TF-IDF retrieval with temporal day hints, modality filters, and Hinglish alias expansion (<2 ms offline) plus optional grounded on-device LLM synthesis with hallucination guard.',
    tabIndex: 1,
  ),
  SmritiEvalTopic.offlineMindLlm: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.offlineMindLlm,
    title: 'Private Offline Minds (On-Device AI)',
    category: 'Zero-Cloud Local LLM',
    rubricTag: 'On-Device AI Privacy & Working Models',
    originStory:
        'Everyone wants AI intelligence over their personal memories, yet nobody wants to upload their private gallery, voice memos, and GPS history to a cloud server. And normal users shouldn\'t have to decode nerd names like "GGUF Q4_K_M".',
    whatItDoes:
        'Lets anyone pick a human-named Offline Mind (Instant Brain · Smart Mind · Deep Mind · Genius Mind), download it once from verified open-source weights, and stream grounded AI answers right in Airplane Mode.',
    howToTest: [
      'Tap the top Mind pill in Ask (or open Vault → Offline Minds).',
      'Tap Download on Smart Mind (258 MB) to watch live MB/s progress, then Activate into RAM.',
      'Turn on Airplane Mode and ask "Summarize my day" — watch real grounded replies stream locally!',
    ],
    underTheHood:
        'Native `llama.cpp` via `llamadart` running SmolLM2-360M-Q4_K_M (258 MB), Qwen2.5-0.5B-Q4_K_M (469 MB), or Qwen2.5-1.5B-Q4_K_M (1.04 GB), strictly Apache-2.0 with GGUF magic check & hallucination guard.',
    tabIndex: 3,
  ),
  SmritiEvalTopic.multimodalIngest: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.multimodalIngest,
    title: '8-Signal Native Android Ingestion',
    category: 'Real Device Integration',
    rubricTag: 'Multimodal Data Ingestion (8/8)',
    originStory:
        'A memory app that only works on fake demo data isn\'t real. We built native Android Kotlin pipelines across all 8 signal types mentioned in SNH-AD-05 so Smriti reconstructs your ACTUAL phone life.',
    whatItDoes:
        'Connects real MediaStore Photos (with live thumbnails!), Screenshots, recurring Android CalendarContract Instances, Voice Recordings, GPS + Reverse-Geocoded Place Names, SAF Documents, Share-to-Smriti, and opt-in App Activity.',
    howToTest: [
      'Open Vault and inspect the 8-Signal Phone Control Deck.',
      'Tap "Sync Real Phone Now" (or any individual tile like Photos, Calendar, or Places).',
      'Watch real thumbnails & human place names (never raw lat/lng!) appear straight on Story.',
    ],
    underTheHood:
        'Background-threaded Kotlin `CalendarUsageHelper.kt`, `MediaShareHelper.kt`, and `MainActivity.kt` over `MethodChannel("com.lifecache/signals")` + `photo_manager` thumbnail cache.',
    tabIndex: 3,
  ),
  SmritiEvalTopic.memoryDropCapture: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.memoryDropCapture,
    title: '2-Second Memory Drop & Share',
    category: 'Effortless Daily Habit',
    rubricTag: 'Live Capture & Incremental Rebuild',
    originStory:
        'Your professor drops an exam hint while walking out, or a friend sends a bill on WhatsApp. Typing a full journal takes too long, so we made capturing take literally 2 seconds — voice, doc, check-in, or Android Share.',
    whatItDoes:
        'Floating + Drop Memory dock records real `.m4a` voice memories (playable right on Story cards!), attaches PDFs/receipts via SAF, drops GPS check-ins, and accepts Android Share (`ACTION_SEND`) from any app.',
    howToTest: [
      'Tap the glowing "+ Drop Memory" button on Story.',
      'Record a quick 3-second Voice Note or drop a quick note/check-in.',
      'Play your real voice recording back right on the newly woven Story card!',
    ],
    underTheHood:
        'Android `MediaRecorder` (AAC `.m4a`) + `MediaPlayer` with completion callback + `ACTION_OPEN_DOCUMENT` SAF (25 MB cap) + `ACTION_SEND` Intent Filter feeding real `Evidence(mediaPath: ...)` into SQLite.',
    tabIndex: 0,
  ),
  SmritiEvalTopic.galaxy3dGraph: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.galaxy3dGraph,
    title: '3D Memory Galaxy & Places',
    category: 'Spatial Experience Graph',
    rubricTag: 'Temporally Reconstructed Experience Graph',
    originStory:
        'Humans remember life in places, clusters, and journeys — not flat spreadsheets. We built an interactive 3D Memory Galaxy you can orbit with one finger and tap any orb to drill straight into its proof.',
    whatItDoes:
        'Full-bleed 3D orbitable graph projecting Verified Moment orbs, Place rings, and hollow Estimated bridges with tap-to-inspect hit testing, paired with a smooth draggable sheet for Moments, Checks, and Places.',
    howToTest: [
      'Open the Galaxy tab and drag horizontally/vertically to orbit the 3D Memory Helix.',
      'Tap any emerald orb on the 3D canvas to open its Moment Proof screen directly.',
      'Drag the bottom sheet up to switch between Moments, Checks, and Places.',
    ],
    underTheHood:
        '3D perspective projection (`OrbitGraph`) over `ExperienceGraph(nodes, edges)` with real 2D tap hit-testing and GPU-fast concentric halos inside `RepaintBoundary` — zero `MaskFilter.blur` frame drops.',
    tabIndex: 2,
  ),
  SmritiEvalTopic.temporalAlignment: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.temporalAlignment,
    title: 'EXIF Clock-Skew & Alignment',
    category: 'Signal Normalization',
    rubricTag: 'Temporal Event Alignment',
    originStory:
        'Phone cameras often store local wall-clock EXIF timestamps without timezones, putting a 2:00 PM photo 5.5 hours off from your GPS logs. Without temporal alignment, your whole day falls apart.',
    whatItDoes:
        'Normalizes naive camera clocks into UTC using device offset (+05:30 IST), widens uncertainty windows honestly, clamps inverted durations, and scales smoothly to 100,000 signals.',
    howToTest: [
      'Open EVAL → Live Benchmarks to run real-time ARI, Pairwise F1, Kendall τ, and ECE scoring.',
      'Enable Scalability Check to watch 1,000 and 10,000 signals reconstruct live in a background Isolate.',
      'Switch to the 7-Day Goa & Hampi Trip to see Day 1 EXIF skew auto-corrected.',
    ],
    underTheHood:
        '`align.dart` (`ClockKind.localNaive` shift + ±30m uncertainty) verified by unit tests + 100K-item runtime benchmark (`1,911.8 ms`).',
    tabIndex: 0,
  ),
  SmritiEvalTopic.privacyVaultAudit: SmritiEvalGuideItem(
    topic: SmritiEvalTopic.privacyVaultAudit,
    title: 'Private Vault & Audit Proof',
    category: 'Zero-Cloud Trust Architecture',
    rubricTag: 'Privacy, Security & Reproducibility',
    originStory:
        'Your personal memories are the most intimate dataset you own. Smriti was architected from day one so your photos, voice notes, locations, and overrides stay locked inside local SQLite — never on our servers.',
    whatItDoes:
        'Provides fail-closed Biometric Fingerprint/PIN vault lock (re-locking when backgrounded), 1-tap Markdown & JSON Memory Proof export, live SQLite table verification, true file+DB local wipe, and Play Store build stripping.',
    howToTest: [
      'Open Vault → tap "Copy Memory Proof Report" to copy your full Verified vs Estimated audit.',
      'Open EVAL → SQLite & Audit to verify all 6 isolated local tables.',
      'Test Clear Local Vault (deletes both SQLite rows AND voice/document files on disk).',
    ],
    underTheHood:
        'Local `sqflite` (`evidence`, `events`, `inferred_events`, `graph_edges`, `conflicts`, `overrides`), fail-closed `local_auth` gate, disk wipe in `MediaShareHelper.kt`, and compile-time `kPlayStoreBuild` stripping.',
    tabIndex: 3,
  ),
};

/// Floating amber `i` Evaluator button placed right next to major features
/// when Hackathon Judge Mode is active (returns SizedBox.shrink in Play Store builds).
/// Uses a generous tactile tap zone + rootNavigator push so EVERY `i` button
/// opens its Origin Story & Live Cinematic Demo 100% reliably from any screen or sheet!
class SmritiEvalBadge extends StatelessWidget {
  final SmritiEvalTopic topic;
  final VoidCallback? onTryLive;

  const SmritiEvalBadge({
    super.key,
    required this.topic,
    this.onTryLive,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    if (!state.showEvaluatorChrome) return const SizedBox.shrink();
    final tested = state.testedEvalTopics.contains(topic.name);
    final accent = tested ? HelixTokens.evidenceGlow : HelixTokens.inferredGlow;

    return Tooltip(
      message: 'Feature Story & Live Cinematic Demo',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          showSmritiEvalGuideSheet(context, topic: topic, onTryLive: onTryLive);
        },
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.22),
              border: Border.all(color: accent.withValues(alpha: 0.90), width: 1.5),
            ),
            child: Icon(
              tested ? Icons.check_rounded : Icons.info_outline_rounded,
              size: 16,
              color: accent,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showSmritiEvalGuideSheet(
  BuildContext context, {
  required SmritiEvalTopic topic,
  VoidCallback? onTryLive,
}) async {
  final item = kSmritiEvalGuides[topic]!;
  final state = context.read<LifeCacheProvider>();
  // Capture root Navigator BEFORE opening/popping any modal so "Watch Live Cinematic Demo"
  // NEVER aborts on deactivated modal contexts!
  final rootNav = Navigator.of(context, rootNavigator: true);
  await state.markEvalTopicTested(topic.name);
  if (!context.mounted) return;

  final cs = Theme.of(context).colorScheme;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: cs.surface,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.86),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: HelixTokens.inferred.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                            border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            item.rubricTag.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                              color: HelixTokens.inferred,
                            ),
                          ),
                        ),
                        Text(
                          item.category,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(item.title, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: cs.onSurface)),
                    const SizedBox(height: 12),

                    // Origin Story ("Why We Built This")
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: HelixTokens.accentIndigo.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: HelixTokens.accentIndigo.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_stories_rounded, size: 15, color: HelixTokens.accent),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'WHY WE BUILT THIS (ORIGIN STORY)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.7,
                                    color: HelixTokens.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.originStory,
                            style: TextStyle(fontSize: 13, height: 1.42, color: cs.onSurface),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text('What It Does', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cs.onSurface)),
                    const SizedBox(height: 4),
                    Text(item.whatItDoes, style: TextStyle(fontSize: 13, height: 1.4, color: cs.onSurfaceVariant)),
                    const SizedBox(height: 12),

                    Text(
                      'How to Verify Live (30 Seconds)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cs.onSurface),
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < item.howToTest.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${i + 1}. ', style: const TextStyle(fontWeight: FontWeight.w900, color: HelixTokens.evidence)),
                            Expanded(
                              child: Text(item.howToTest[i], style: TextStyle(fontSize: 12.8, height: 1.35, color: cs.onSurface)),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),

                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Text(
                        'Under the Hood: ${item.underTheHood}',
                        style: TextStyle(fontSize: 11.8, height: 1.38, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Pinned sticky CTA footer using captured rootNav (100% bulletproof!)
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.65))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: HelixTokens.inferred,
                        foregroundColor: HelixTokens.bgVoid,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        Navigator.of(ctx).pop();
                        rootNav.push(
                          MaterialPageRoute<void>(
                            builder: (_) => EvaluatorLiveDemoScreen(
                              item: item,
                              liteMode: state.liteVisuals,
                              onTryLive: onTryLive ?? () => state.requestTabJump(item.tabIndex),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
                      label: const Text(
                        'Watch Live Demo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(ctx).pop();
                      if (onTryLive != null) {
                        onTryLive();
                      } else {
                        state.requestTabJump(item.tabIndex);
                      }
                    },
                    icon: const Icon(Icons.bolt_rounded, size: 17),
                    label: const Text('Try Live', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Top-Bar `EVAL X/12` Command Center — gives SpectoV SNH-AD-05 judges 1-tap
/// access to all 12 feature Origin Stories & live demos, SNH-AD-05 datasets,
/// live Benchmarks, SQLite proof, 18s Cinematic Premiere, and 20-Step Walkthrough.
class EvalCommandCenterSheet extends StatelessWidget {
  final BuildContext parentContext;
  final ValueChanged<int> onJumpToTab;
  final ScrollController? scrollController;

  const EvalCommandCenterSheet._inner({
    required this.parentContext,
    required this.scrollController,
    required this.onJumpToTab,
  });

  static Future<void> show(BuildContext parentContext, {required ValueChanged<int> onJumpToTab}) {
    return showModalBottomSheet<void>(
      context: parentContext,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(parentContext).colorScheme.surface,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.94,
        minChildSize: 0.55,
        builder: (_, ctrl) => EvalCommandCenterSheet._inner(
          parentContext: parentContext,
          scrollController: ctrl,
          onJumpToTab: onJumpToTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final tested = state.testedEvalTopics.length;

    final quickActions = <({IconData icon, String label, VoidCallback onTap})>[
      (
        icon: Icons.school_rounded,
        label: 'Presentation Day',
        onTap: () async {
          Navigator.of(context).pop();
          await state.loadPresentationStory();
          onJumpToTab(0);
        },
      ),
      (
        icon: Icons.flight_takeoff_rounded,
        label: '7-Day Goa Trip',
        onTap: () async {
          Navigator.of(context).pop();
          await state.startSevenDayTrip(day: 1);
          onJumpToTab(0);
        },
      ),
      (
        icon: Icons.speed_rounded,
        label: 'Live Benchmarks',
        onTap: () {
          Navigator.of(context).pop();
          if (!parentContext.mounted) return;
          Navigator.of(parentContext).push(MaterialPageRoute(builder: (_) => const _BenchmarkPage()));
        },
      ),
      (
        icon: Icons.insights_rounded,
        label: 'Life Insights',
        onTap: () {
          Navigator.of(context).pop();
          if (!parentContext.mounted) return;
          Navigator.of(parentContext).push(MaterialPageRoute(builder: (_) => const InsightsScreen()));
        },
      ),
      (
        icon: Icons.storage_rounded,
        label: 'SQLite & Audit',
        onTap: () {
          Navigator.of(context).pop();
          if (!parentContext.mounted) return;
          Navigator.of(parentContext).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
        },
      ),
      (
        icon: Icons.movie_filter_rounded,
        label: 'Replay Premiere',
        onTap: () {
          Navigator.of(context).pop();
          state.replayCinematicIntro();
        },
      ),
      (
        icon: Icons.menu_book_rounded,
        label: '20-Step Tour',
        onTap: () {
          Navigator.of(context).pop();
          state.startInteractiveWalkthrough();
        },
      ),
      (
        icon: Icons.restart_alt_rounded,
        label: 'Reset Eval ($tested/12)',
        onTap: () async {
          await state.resetEvalProgress();
        },
      ),
    ];

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        Row(
          children: [
            const Icon(Icons.science_rounded, color: HelixTokens.inferredGlow),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'SNH-AD-05 Judge Command Center',
                style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w900, color: cs.onSurface),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: HelixTokens.evidence.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(HelixTokens.rPill),
              ),
              child: Text(
                'Explored $tested/${SmritiEvalTopic.values.length}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: HelixTokens.evidenceGlow),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Tap any feature row for its Origin Story & rubric guide, or tap Demo for its 60fps Live Cinematic Theater.',
          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.35),
        ),
        const SizedBox(height: 14),

        // Clean 2-Column Technical Proof Launcher Grid (zero ragged wrap!)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: HelixTokens.accent.withValues(alpha: 0.09),
            border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.32)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SNH-AD-05 TECHNICAL PROOF · 1-TAP LAUNCH',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: HelixTokens.accent,
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 2.95,
                children: [
                  for (final act in quickActions)
                    _QuickProofTile(icon: act.icon, label: act.label, onTap: act.onTap),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'All 12 Features · Origin Stories & Live Cinematic Demos',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: cs.onSurface),
        ),
        const SizedBox(height: 10),

        for (final topic in SmritiEvalTopic.values) ...[
          _EvalTopicRow(
            item: kSmritiEvalGuides[topic]!,
            tested: state.testedEvalTopics.contains(topic.name),
            onOpenGuide: () {
              // Pop the command center first, then open the Origin Story guide on
              // the live parentContext so it never aborts due to unmounted modal context!
              Navigator.of(context).pop();
              if (!parentContext.mounted) return;
              showSmritiEvalGuideSheet(
                parentContext,
                topic: topic,
                onTryLive: () => onJumpToTab(kSmritiEvalGuides[topic]!.tabIndex),
              );
            },
            onLaunchDemo: () async {
              HapticFeedback.mediumImpact();
              final rootNav = Navigator.of(parentContext, rootNavigator: true);
              await state.markEvalTopicTested(topic.name);
              if (context.mounted) Navigator.of(context).pop();
              rootNav.push(
                MaterialPageRoute<void>(
                  builder: (_) => EvaluatorLiveDemoScreen(
                    item: kSmritiEvalGuides[topic]!,
                    liteMode: state.liteVisuals,
                    onTryLive: () => onJumpToTab(kSmritiEvalGuides[topic]!.tabIndex),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _QuickProofTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickProofTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? HelixTokens.bgGlass : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: HelixTokens.accent),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.4, fontWeight: FontWeight.w800, color: cs.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EvalTopicRow extends StatelessWidget {
  final SmritiEvalGuideItem item;
  final bool tested;
  final VoidCallback onOpenGuide;
  final VoidCallback onLaunchDemo;

  const _EvalTopicRow({
    required this.item,
    required this.tested,
    required this.onOpenGuide,
    required this.onLaunchDemo,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tested ? HelixTokens.evidence.withValues(alpha: 0.45) : cs.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(
            tested ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: tested ? HelixTokens.evidenceGlow : HelixTokens.inferredGlow,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onOpenGuide,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                  ),
                  Text(
                    item.rubricTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: onLaunchDemo,
            child: const Text('Demo', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class _BenchmarkPage extends StatelessWidget {
  const _BenchmarkPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SNH-AD-05 Live Benchmarks')),
      body: const BenchmarkScreen(),
    );
  }
}
