import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/spotlight_anchors.dart';
import 'daily_recap_screen.dart';
import 'models_screen.dart';
import 'records_manager_screen.dart';
import 'walkthrough_guide_sheet.dart';

/// Tab 4 · VAULT — Zero-Cloud Privacy Banner, Zero-Jargon Offline Mind Hub,
/// 8-Signal Phone Control Deck, Biometric Vault Lock, and Memory Proof export.
class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final ai = context.watch<LocalAiProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amberInk = isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309);

    Future<void> showMsg(String msg) async {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        // 1-Tap Sync & Zero-Cloud Privacy Hero
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: isDark
                  ? const [Color(0xFF0C152B), Color(0xFF101D38)]
                  : const [Color(0xFFFFFFFF), Color(0xFFEEF6FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_rounded, color: HelixTokens.evidenceGlow, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your Private Memory Vault',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: cs.onSurface),
                    ),
                  ),
                  if (state.showEvaluatorChrome)
                    const SmritiEvalBadge(topic: SmritiEvalTopic.multimodalIngest),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: HelixTokens.evidence.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(HelixTokens.rPill),
                  border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.airplanemode_active_rounded, size: 13, color: HelixTokens.evidenceGlow),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '0 KB Uploaded · Airplane-Mode Ready',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isDark ? HelixTokens.evidenceGlow : HelixTokens.evidence,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Everything stays strictly inside your phone\'s private on-device vault. Sync your gallery, calendar & places in one tap.',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              SizedBox(
                key: SpotlightAnchors.vaultSyncBtn,
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: state.loading
                      ? null
                      : () async {
                          final msg = await state.syncRealPhoneSignals();
                          await showMsg(msg);
                        },
                  icon: state.loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: HelixTokens.bgVoid),
                        )
                      : const Icon(Icons.sync_rounded, size: 19),
                  label: Text(state.loading ? 'Syncing Your Phone...' : 'Sync Real Phone Now'),
                ),
              ),
            ],
          ),
        ),

        // Clear Sample-Data Disclosure Banner (builds total trust for first-time users!)
        if (state.hasSynthetic && state.activeEvidence.any((e) => e.synthetic)) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: HelixTokens.inferred.withValues(alpha: isDark ? 0.13 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.42)),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_stories_rounded, size: 18, color: amberInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sample Story Active (${state.syntheticCount} sample items)',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.realCount == 0
                            ? 'None of your personal files have been read yet.'
                            : 'Blended with ${state.realCount} real items from your phone.',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () async {
                    await state.removeSampleStories();
                    if (state.statusMessage != null) await showMsg(state.statusMessage!);
                  },
                  child: Text('Clear Sample', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: amberInk)),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Prominent Offline Minds Hub Card (Zero Jargon!)
        InkWell(
          key: SpotlightAnchors.vaultMindsCard,
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ModelsScreen())),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF0E1730), Color(0xFF1A2248)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: ai.hasActiveModel
                    ? HelixTokens.evidence.withValues(alpha: 0.65)
                    : HelixTokens.accentIndigo.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: HelixTokens.accent.withValues(alpha: 0.18),
                  ),
                  child: Icon(
                    ai.hasActiveModel ? Icons.auto_awesome_rounded : Icons.psychology_rounded,
                    color: ai.hasActiveModel ? HelixTokens.evidenceGlow : HelixTokens.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Offline Minds',
                        style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (ai.hasActiveModel ? HelixTokens.evidence : HelixTokens.accent).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(HelixTokens.rPill),
                        ),
                        child: Text(
                          'Active: ${ai.hasActiveModel ? ai.activeSpec!.displayName : 'Instant Brain'}',
                          style: TextStyle(
                            color: ai.hasActiveModel ? HelixTokens.evidenceGlow : HelixTokens.accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Download Smart, Deep, or Genius Mind once — runs 100% in Airplane Mode.',
                        style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded, color: Colors.white70),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        // 1-Tap Android System Access Strip (unlocks WhatsApp Docs/Voice, All Major Apps & Live Chats!)
        if (!state.permStatus.allFiles || !state.permStatus.usage || !state.permStatus.notifications) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: HelixTokens.accent.withValues(alpha: isDark ? 0.11 : 0.07),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.36)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unlock Automatic Phone Capture',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: cs.onSurface),
                ),
                const SizedBox(height: 3),
                Text(
                  'Grant these Android permissions once so opened WhatsApp/File Manager docs, voice notes, chats & all major apps record automatically:',
                  style: TextStyle(fontSize: 11.2, height: 1.32, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (!state.permStatus.allFiles)
                      ActionChip(
                        avatar: const Icon(Icons.folder_open_rounded, size: 15, color: HelixTokens.accent),
                        label: const Text('All Files (Docs & Voice)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        onPressed: () async {
                          await state.openAllFilesAccessSettings();
                          if (state.statusMessage != null) await showMsg(state.statusMessage!);
                        },
                      ),
                    if (!state.permStatus.usage)
                      ActionChip(
                        avatar: const Icon(Icons.apps_rounded, size: 15, color: HelixTokens.evidenceGlow),
                        label: const Text('Usage Access (All Apps)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        onPressed: () async {
                          await state.importAppUsageSessions();
                          if (state.statusMessage != null) await showMsg(state.statusMessage!);
                        },
                      ),
                    if (!state.permStatus.notifications)
                      ActionChip(
                        avatar: const Icon(Icons.chat_rounded, size: 15, color: HelixTokens.accentIndigo),
                        label: const Text('Live WhatsApp & Chats', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        onPressed: () async {
                          await state.enableOrSyncLiveMessages();
                          if (state.statusMessage != null) await showMsg(state.statusMessage!);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 8-Signal Control Grid (All 8 SNH-AD-05 Modalities!)
        Row(
          children: [
            Expanded(
              child: Text(
                'Your Memory Sources (8)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: cs.onSurface),
              ),
            ),
            Text(
              '${state.activeEvidence.length} total',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cs.primary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.05,
          children: [
            _SignalTile(
              icon: Icons.photo_library_rounded,
              title: 'Photos',
              count: state.countByType(SourceType.photo),
              accent: HelixTokens.accent,
              onTap: () async {
                final res = await state.importDevicePhotos();
                await showMsg(res.message);
              },
            ),
            _SignalTile(
              icon: Icons.screenshot_rounded,
              title: 'Screenshots',
              count: state.countByType(SourceType.screenshot),
              accent: HelixTokens.accentIndigo,
              onTap: () async {
                final res = await state.importDevicePhotos();
                await showMsg(res.message);
              },
            ),
            _SignalTile(
              icon: Icons.calendar_month_rounded,
              title: 'Calendar',
              count: state.countByType(SourceType.calendar),
              accent: HelixTokens.inferred,
              onTap: () async {
                await state.importCalendarEvents();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
            _SignalTile(
              icon: Icons.mic_rounded,
              title: 'Voice Notes',
              count: state.countByType(SourceType.voiceNote),
              accent: HelixTokens.conflict,
              onTap: () async {
                await state.syncRecentVoiceNotes();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
            _SignalTile(
              icon: Icons.place_rounded,
              title: 'Places',
              count: state.countByType(SourceType.location),
              accent: HelixTokens.evidence,
              onTap: () async {
                await state.checkInCurrentLocation();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
            _SignalTile(
              icon: Icons.description_rounded,
              title: 'Documents',
              count: state.countByType(SourceType.document),
              accent: const Color(0xFF0EA5E9),
              onTap: () async {
                await state.syncRecentDocuments();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
            _SignalTile(
              icon: Icons.chat_bubble_rounded,
              title: state.permStatus.notifications ? 'Messages ✓' : 'Messages (Setup)',
              count: state.countByType(SourceType.message),
              accent: const Color(0xFF8B5CF6),
              onTap: () async {
                await state.enableOrSyncLiveMessages();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
            _SignalTile(
              icon: Icons.apps_rounded,
              title: state.permStatus.usage ? 'App Activity ✓' : 'App Activity',
              count: state.countByType(SourceType.appActivity),
              accent: const Color(0xFF14B8A6),
              onTap: () async {
                await state.importAppUsageSessions();
                if (state.statusMessage != null) await showMsg(state.statusMessage!);
              },
            ),
          ],
        ),

        const SizedBox(height: 18),

        // Privacy, Appearance & Guides Card
        Row(
          children: [
            Expanded(
              child: Text(
                'Privacy & Experience',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: cs.onSurface),
              ),
            ),
            if (state.showEvaluatorChrome)
              const SmritiEvalBadge(topic: SmritiEvalTopic.privacyVaultAudit),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              // Opt-In Background Capture + Persistent Notification Transparency Control Deck
              ListTile(
                key: SpotlightAnchors.vaultCaptureCard,
                leading: Icon(
                  state.captureState.anyCaptureEnabled && !state.captureState.paused
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_paused_rounded,
                  color: state.captureState.anyCaptureEnabled && !state.captureState.paused
                      ? HelixTokens.evidenceGlow
                      : HelixTokens.accent,
                ),
                title: const Text('Background Capture & Notification', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                  state.captureState.anyCaptureEnabled
                      ? (state.captureState.paused
                          ? 'Paused — tap Resume here or directly in the notification shade.'
                          : 'Active — persistent notification shows live status with Pause / Resume / Open buttons.')
                      : 'Off by default. Turn on any source below to enable transparent background recording.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (state.captureState.anyCaptureEnabled)
                SwitchListTile(
                  secondary: Icon(
                    state.captureState.paused ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded,
                    color: HelixTokens.inferred,
                  ),
                  title: const Text('Pause All Background Capture', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Instantly pauses all background recording without losing settings'),
                  value: state.captureState.paused,
                  onChanged: (v) async {
                    await state.updateBackgroundCapture(paused: v);
                    if (state.statusMessage != null) await showMsg(state.statusMessage!);
                  },
                ),
              SwitchListTile(
                secondary: Icon(
                  Icons.my_location_rounded,
                  color: state.captureState.bgLocation ? HelixTokens.evidenceGlow : HelixTokens.accent,
                ),
                title: const Text('Background Location ("Allow all the time")', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Records visits & routes like Google Maps Timeline even when closed'),
                value: state.captureState.bgLocation,
                onChanged: (v) async {
                  await state.updateBackgroundCapture(bgLocation: v, paused: false);
                  if (state.statusMessage != null) await showMsg(state.statusMessage!);
                },
              ),
              SwitchListTile(
                secondary: Icon(
                  Icons.photo_library_rounded,
                  color: state.captureState.bgPhotos ? HelixTokens.evidenceGlow : HelixTokens.accent,
                ),
                title: const Text('Auto-Scan New Photos', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Detects new gallery shots automatically (opt-in)'),
                value: state.captureState.bgPhotos,
                onChanged: (v) async {
                  await state.updateBackgroundCapture(bgPhotos: v, paused: false);
                  if (state.statusMessage != null) await showMsg(state.statusMessage!);
                },
              ),
              SwitchListTile(
                secondary: Icon(
                  Icons.document_scanner_rounded,
                  color: state.captureState.bgOcr ? HelixTokens.evidenceGlow : cs.onSurfaceVariant,
                ),
                title: const Text('On-Device Photo OCR & Vision', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Reads text inside receipts & screenshots locally (0 KB uploaded)'),
                value: state.captureState.bgOcr,
                onChanged: (v) async {
                  await state.updateBackgroundCapture(bgOcr: v);
                  await showMsg(v ? 'On-device OCR enabled (100% private).' : 'On-device OCR turned off.');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.calendar_view_week_rounded, color: HelixTokens.accent),
                title: const Text('14-Day Daily Recap', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Events, places, distance (km) & Evidence vs Inference per day'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DailyRecapScreen()),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                key: SpotlightAnchors.vaultRecordsBtn,
                leading: const Icon(Icons.tune_rounded, color: HelixTokens.accentIndigo),
                title: const Text('Manage Records & JSON Import', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('Add, edit, delete records · Validated JSON import (≤500) & export'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RecordsManagerScreen()),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded, color: HelixTokens.accent),
                title: const Text('Biometric App Lock', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Require fingerprint or device PIN to open Smriti'),
                value: state.appLockEnabled,
                onChanged: (v) async {
                  final ok = await state.toggleAppLock(v);
                  if (!ok && state.statusMessage != null) await showMsg(state.statusMessage!);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: Icon(
                  state.darkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: HelixTokens.inferred,
                ),
                title: Text(
                  state.darkMode ? 'Midnight Obsidian Theme' : 'Editorial Daylight Theme',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Switch between deep dark glass and bright paper'),
                value: state.darkMode,
                onChanged: (v) => state.toggleDarkMode(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.battery_saver_rounded, color: HelixTokens.evidence),
                title: const Text('Battery Saver Motion', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Uses simpler static visuals on older phones'),
                value: state.liteVisuals,
                onChanged: (v) => state.toggleLiteVisuals(v),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.menu_book_rounded, color: HelixTokens.accent),
                title: const Text('Interactive Guided Tour', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('20-step story walkthrough of every feature'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => WalkthroughGuideSheet.show(context, liteMode: state.liteVisuals),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.movie_filter_rounded, color: HelixTokens.accentIndigo),
                title: const Text('Replay Cinematic Intro', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Watch Smriti\'s 4-Act origin story premiere'),
                trailing: const Icon(Icons.play_arrow_rounded),
                onTap: state.replayCinematicIntro,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.description_outlined, color: HelixTokens.evidence),
                title: const Text('Copy Memory Proof Report', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Clean Markdown summary with Verified vs Estimated tags'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: state.exportAuditMarkdown()));
                  await showMsg('Memory Proof report copied to clipboard!');
                },
              ),
              if (!kPlayStoreBuild) ...[
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.science_rounded, color: HelixTokens.inferred),
                  title: const Text('Hackathon Judge Mode', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Shows EVAL X/12 Command Center & floating i live demo badges'),
                  value: state.evaluationMode,
                  onChanged: (v) async {
                    await state.toggleEvaluationMode(v);
                    if (state.statusMessage != null) await showMsg(state.statusMessage!);
                  },
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: HelixTokens.conflict,
            side: BorderSide(color: HelixTokens.conflict.withValues(alpha: 0.6)),
          ),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (dCtx) => AlertDialog(
                title: const Text('Clear Local Memory Vault?'),
                content: const Text(
                  'This permanently deletes all saved memories, recorded voice notes, attached files, and Reality Check choices from this phone.',
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: const Text('Cancel')),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: HelixTokens.conflict, foregroundColor: Colors.white),
                    onPressed: () => Navigator.of(dCtx).pop(true),
                    child: const Text('Yes, Clear Vault'),
                  ),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
            await state.clearAllData();
            await showMsg('Your local memory vault & recordings have been completely cleared.');
          },
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Clear Local Vault'),
        ),
      ],
    );
  }
}

class _SignalTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  final Color accent;
  final VoidCallback onTap;

  const _SignalTile({
    required this.icon,
    required this.title,
    required this.count,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? HelixTokens.bgGlass : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: count > 0 ? accent.withValues(alpha: 0.45) : cs.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: accent),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: accent),
                  ),
                ),
              ],
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: cs.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
