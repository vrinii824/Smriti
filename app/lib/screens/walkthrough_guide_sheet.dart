import 'package:flutter/material.dart';

import '../ui/theme/tokens.dart';

class _GuideStep {
  final String chapter;
  final String title;
  final String whyBuilt;
  final String howItWorks;
  final IconData icon;
  final Color color;

  const _GuideStep({
    required this.chapter,
    required this.title,
    required this.whyBuilt,
    required this.howItWorks,
    required this.icon,
    required this.color,
  });
}

/// 20-Step Interactive Guided Tour grouped into 5 human chapters — zero nerd
/// jargon, telling the real Origin Story ("Why We Built This") for every feature.
class WalkthroughGuideSheet extends StatefulWidget {
  final bool liteMode;
  const WalkthroughGuideSheet({super.key, this.liteMode = false});

  static Future<void> show(BuildContext context, {bool liteMode = false}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => WalkthroughGuideSheet(liteMode: liteMode),
    );
  }

  @override
  State<WalkthroughGuideSheet> createState() => _WalkthroughGuideSheetState();
}

class _WalkthroughGuideSheetState extends State<WalkthroughGuideSheet> {
  final _pageCtrl = PageController();
  int _idx = 0;

  static const _steps = <_GuideStep>[
    // Chapter 1: Meet Smriti (1-4)
    _GuideStep(
      chapter: 'Chapter 1 · Meet Smriti',
      title: '1. Why Smriti Exists',
      whyBuilt: 'Your memories are shattered across Gallery, Calendar, WhatsApp, Voice Notes, PDFs & Maps.',
      howItWorks: 'Smriti weaves all 8 scattered phone signals back into one calm, private, searchable timeline.',
      icon: Icons.auto_stories_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 1 · Meet Smriti',
      title: '2. Verified vs Estimated (Zero Lies)',
      whyBuilt: 'Normal AI apps silently make up missing details and mix guesses with real facts.',
      howItWorks: 'Solid Emerald cards are Verified Moments your phone witnessed. Dashed Amber cards are Estimated Bridges — capped at 60% and never mixed.',
      icon: Icons.verified_rounded,
      color: HelixTokens.evidence,
    ),
    _GuideStep(
      chapter: 'Chapter 1 · Meet Smriti',
      title: '3. Three Switchable 3D Hero Styles',
      whyBuilt: 'Different moods deserve different views of your day.',
      howItWorks: 'Tap the style pill on Story to switch between 3D Prism Helix, Cosmic Truth Dial, and Clean Editorial anytime.',
      icon: Icons.auto_awesome_mosaic_rounded,
      color: HelixTokens.accentIndigo,
    ),
    _GuideStep(
      chapter: 'Chapter 1 · Meet Smriti',
      title: '4. Your Daily Memory Streak & Proof Score',
      whyBuilt: 'A healthy habit makes recalling your week effortless.',
      howItWorks: 'Every day you sync or drop a memory extends your Streak and lifts your Verified Proof Score.',
      icon: Icons.local_fire_department_rounded,
      color: HelixTokens.inferred,
    ),

    // Chapter 2: Living Cinema & Sharing (5-8)
    _GuideStep(
      chapter: 'Chapter 2 · Story & Sharing',
      title: '5. 1-Tap "Play Day Film"',
      whyBuilt: 'Flat lists feel like spreadsheets — real memories feel like cinema.',
      howItWorks: 'Tap Play Day Film on any day to watch an animated 60fps memory reel with real photos and honest subtitles.',
      icon: Icons.play_circle_fill_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 2 · Story & Sharing',
      title: '6. Shareable Day Proof Cards',
      whyBuilt: 'Friends love recapping trips, college days, and events together.',
      howItWorks: 'Tap Share on Story or Day Film to generate a sleek Smriti Memory Card and send it straight to WhatsApp.',
      icon: Icons.ios_share_rounded,
      color: HelixTokens.evidenceGlow,
    ),
    _GuideStep(
      chapter: 'Chapter 2 · Story & Sharing',
      title: '7. Real Gallery Thumbnails Inside Cards',
      whyBuilt: 'Seeing "IMG_4821.jpg" means nothing — seeing the actual photo brings the moment back instantly.',
      howItWorks: 'Synced photos & screenshots render crisp thumbnail strips directly on their reconstructed moment cards.',
      icon: Icons.photo_library_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 2 · Story & Sharing',
      title: '8. Playable Voice Notes Right on Story',
      whyBuilt: 'A 5-second voice memo captures emotion and details faster than typing.',
      howItWorks: 'Record real voice notes from + Drop and play them right back inside their matching timeline card.',
      icon: Icons.mic_rounded,
      color: HelixTokens.conflict,
    ),

    // Chapter 3: 2-Second Capture & 8 Signals (9-12)
    _GuideStep(
      chapter: 'Chapter 3 · Effortless Capture',
      title: '9. 2-Second Memory Drop Dock',
      whyBuilt: 'When your professor drops an exam hint or you grab a receipt, typing a journal entry takes too long.',
      howItWorks: 'Tap "+ Drop Memory" to record Voice, jot a Note, drop a GPS Check-In, or attach a PDF/receipt in 2 seconds.',
      icon: Icons.add_circle_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 3 · Effortless Capture',
      title: '10. Share-to-Smriti From Any App',
      whyBuilt: 'Important messages, tickets, and photos live inside WhatsApp, Chrome, and Gallery.',
      howItWorks: 'Tap Android Share inside any app and pick Smriti — it snaps straight into your living timeline.',
      icon: Icons.share_rounded,
      color: HelixTokens.accentIndigo,
    ),
    _GuideStep(
      chapter: 'Chapter 3 · Effortless Capture',
      title: '11. Real Calendar & App Activity Sync',
      whyBuilt: 'Comparing what you planned against what actually happened reveals the real story.',
      howItWorks: 'Connect your real Android Calendar and optional App Activity in Vault with 1 tap.',
      icon: Icons.calendar_month_rounded,
      color: HelixTokens.inferred,
    ),
    _GuideStep(
      chapter: 'Chapter 3 · Effortless Capture',
      title: '12. Human Place Names (Zero Raw Coordinates)',
      whyBuilt: 'Nobody thinks in "(28.7108, 77.1404)" — humans think in cafés, campuses, and neighborhoods.',
      howItWorks: 'Smriti turns GPS coordinates into warm human place names automatically on-device.',
      icon: Icons.place_rounded,
      color: HelixTokens.evidence,
    ),

    // Chapter 4: Ask My Life & Offline Minds (13-16)
    _GuideStep(
      chapter: 'Chapter 4 · Ask & Offline Minds',
      title: '13. Conversational Ask My Life',
      whyBuilt: 'Recalling your Thursday presentation or Goa Day 3 should feel like texting a friend.',
      howItWorks: 'Ask naturally in English or Hinglish — e.g. "Gym cancel hua kya?" — and inspect Verified vs Estimated drawers.',
      icon: Icons.chat_bubble_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 4 · Ask & Offline Minds',
      title: '14. Zero-Jargon Offline Minds',
      whyBuilt: 'Normal people shouldn\'t have to decode technical AI acronyms just to get private answers.',
      howItWorks: 'Pick Instant Brain (built-in), Smart Mind (fast), Deep Mind (balanced), or Genius Mind (deepest) in plain English.',
      icon: Icons.psychology_rounded,
      color: HelixTokens.accentIndigo,
    ),
    _GuideStep(
      chapter: 'Chapter 4 · Ask & Offline Minds',
      title: '15. Download Once · Works in Airplane Mode',
      whyBuilt: 'Your personal memories should never be uploaded to someone else\'s cloud server.',
      howItWorks: 'Download an Offline Mind once on Wi-Fi, flip on Airplane Mode, and watch private answers stream right on your phone.',
      icon: Icons.airplanemode_active_rounded,
      color: HelixTokens.evidenceGlow,
    ),
    _GuideStep(
      chapter: 'Chapter 4 · Ask & Offline Minds',
      title: '16. Tap Any Citation for Full Proof Math',
      whyBuilt: 'Trust grows when you can inspect every source behind an answer.',
      howItWorks: 'Tap any Verified Moment to see the exact signals and confidence breakdown line by line.',
      icon: Icons.fact_check_rounded,
      color: HelixTokens.evidence,
    ),

    // Chapter 5: Galaxy, Reality Checks & Vault (17-20)
    _GuideStep(
      chapter: 'Chapter 5 · Galaxy & Vault',
      title: '17. Drag-to-Orbit 3D Memory Galaxy',
      whyBuilt: 'Life is spatial — places and journeys connect across days.',
      howItWorks: 'Open Galaxy and spin your moments in 3D space; swipe up the bottom sheet to explore Moments, Checks & Places.',
      icon: Icons.hub_rounded,
      color: HelixTokens.accent,
    ),
    _GuideStep(
      chapter: 'Chapter 5 · Galaxy & Vault',
      title: '18. Reality Check (Schedule vs Real Life)',
      whyBuilt: 'Calendars stay outdated when you skip gym or arrive late — real life should win.',
      howItWorks: 'Smriti spots skipped plans, time shifts, and GPS glitches and lets you confirm the truth in 1 tap forever.',
      icon: Icons.compare_arrows_rounded,
      color: HelixTokens.conflict,
    ),
    _GuideStep(
      chapter: 'Chapter 5 · Galaxy & Vault',
      title: '19. Biometric Private Vault & Proof Export',
      whyBuilt: 'Your life history is deeply personal — only you hold the keys.',
      howItWorks: 'Lock Smriti with Fingerprint/PIN, copy a Memory Proof Markdown report anytime, or wipe all local data in 1 tap.',
      icon: Icons.fingerprint_rounded,
      color: HelixTokens.evidence,
    ),
    _GuideStep(
      chapter: 'Chapter 5 · Galaxy & Vault',
      title: '20. Midnight Obsidian & Editorial Daylight',
      whyBuilt: 'Great tools adapt seamlessly to late-night reflection and bright daylight.',
      howItWorks: 'Switch themes in 1 tap from the top bar — and toggle Battery Saver Motion anytime in Vault.',
      icon: Icons.dark_mode_rounded,
      color: HelixTokens.inferredGlow,
    ),
  ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final step = _steps[_idx];

    return SafeArea(
      child: SizedBox(
        height: 430,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: step.color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                      ),
                      child: Text(
                        step.chapter.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6, color: step.color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_idx + 1} / ${_steps.length}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (_idx + 1) / _steps.length,
                  minHeight: 4,
                  color: step.color,
                ),
              ),
              const SizedBox(height: 12),

              Expanded(
                child: PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _idx = i),
                  itemBuilder: (_, i) {
                    final s = _steps[i];
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: s.color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: s.color.withValues(alpha: 0.45)),
                            ),
                            child: Icon(s.icon, size: 28, color: s.color),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.title,
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cs.onSurface),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'WHY WE BUILT THIS',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.7, color: s.color),
                                ),
                                const SizedBox(height: 4),
                                Text(s.whyBuilt, style: TextStyle(fontSize: 13, height: 1.4, color: cs.onSurface)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.howItWorks,
                            style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: _idx > 0
                        ? () => _pageCtrl.previousPage(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                            )
                        : null,
                    child: const Text('Back'),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: step.color, foregroundColor: HelixTokens.bgVoid),
                    onPressed: () {
                      if (_idx + 1 < _steps.length) {
                        _pageCtrl.nextPage(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                        );
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                    child: Text(_idx + 1 == _steps.length ? 'Start Exploring' : 'Next Step'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
