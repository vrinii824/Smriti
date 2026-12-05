import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import 'walkthrough_guide_sheet.dart';

/// Privacy Shield, real photo ingestion with rationale, biometric app lock,
/// and Markdown/JSON audit export.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final counts = state.dbCounts;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Shield & Data')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppTheme.evidenceTint,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.verified_user_rounded, color: AppTheme.evidenceColor),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('100% On-Device Personal Processing', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryDark)),
                        SizedBox(height: 4),
                        Text(
                          'Your photos, notes, timeline, and conflict overrides stay in local SQLite. '
                          'No personal data is ever uploaded. Network access (if enabled) is used strictly for optional open-source GGUF model downloads.',
                          style: TextStyle(fontSize: 12.5, height: 1.35, color: AppTheme.primaryDark),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    state.evaluationMode ? Icons.science_rounded : Icons.sensors_rounded,
                    color: state.evaluationMode ? AppTheme.syntheticColor : AppTheme.evidenceColor,
                  ),
                  title: Text(
                    state.evaluationMode ? 'Evaluation Mode (Synthetic Data)' : 'Production Mode (Real-Time Data)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    state.evaluationMode
                        ? 'Evaluating with synthetic persona/trip + live benchmarks. Turn OFF for real device signals only.'
                        : 'Running strictly on real device EXIF photos & live captured memories ($state.realCount real signals). Turn ON for Evaluator synthetic mode.'
                            .replaceFirst('\$state.realCount', '${state.realCount}'),
                  ),
                  value: state.evaluationMode,
                  onChanged: (v) async {
                    await state.toggleEvaluationMode(v);
                    if (context.mounted && state.statusMessage != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(state.statusMessage!)),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.movie_filter_rounded, color: AppTheme.primary),
                  title: const Text('Replay 3D Cinematic Launch Intro', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Watch the cosmic 3D warp-speed intro & 20-step tour'),
                  trailing: const Icon(Icons.play_arrow_rounded),
                  onTap: () {
                    Navigator.of(context).pop();
                    state.replayCinematicIntro();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded, color: AppTheme.primary),
                  title: const Text('20-Step Interactive Walkthrough Guide', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Step-by-step tour of 3D Helix, Local Engine, Conflicts & Modes'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => WalkthroughGuideSheet.show(context, liteMode: state.liteVisuals),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.speed_rounded, color: AppTheme.primary),
                  title: const Text('Lite Visuals (Battery / Low-End)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Disables glass blur, particles, 3D tilt, and tunnel animations'),
                  value: state.liteVisuals,
                  onChanged: (v) => state.toggleLiteVisuals(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined, color: AppTheme.primary),
                  title: const Text('Memory Helix Dark Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Cosmic dark glass theme (default)'),
                  value: state.darkMode,
                  onChanged: (v) => state.toggleDarkMode(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded, color: AppTheme.primary),
                  title: const Text('Biometric / Device PIN Lock', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Require device authentication when opening LifeCache'),
                  value: state.appLockEnabled,
                  onChanged: (v) async {
                    final ok = await state.toggleAppLock(v);
                    if (!ok && context.mounted && state.statusMessage != null) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.statusMessage!)));
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, color: AppTheme.primary),
                  title: const Text('Import Real Device Photos (EXIF)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${state.realCount} real items currently loaded'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _importWithRationale(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.flight_takeoff_rounded, color: AppTheme.primary),
                  title: const Text('Load 7-Day Goa & Hampi Trip (Day 1 → 7)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Step through 7 days 1-by-1 with real travel conflicts & Ask Q&A'),
                  onTap: () async {
                    await state.startSevenDayTrip(day: 1);
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.science_outlined, color: AppTheme.syntheticColor),
                  title: const Text('Reload SYNTHETIC Demo Persona (Seed 42)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${state.syntheticCount} synthetic signals loaded'),
                  onTap: () async {
                    await state.loadDemoPersona(seed: 42);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Reloaded SYNTHETIC persona (seed 42).')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Audit Report Export
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined, color: AppTheme.primary),
                  title: const Text('Export Timeline Audit (Markdown)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Copy full EVIDENCE vs AI-INFERRED report to clipboard'),
                  onTap: () async {
                    final md = state.exportAuditMarkdown();
                    await Clipboard.setData(ClipboardData(text: md));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Markdown audit report copied to clipboard.')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.data_object_rounded, color: AppTheme.primary),
                  title: const Text('Export Graph Snapshot (JSON)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Copy structured JSON with separate evidence & inferred layers'),
                  onTap: () async {
                    final js = state.exportAuditJson();
                    await Clipboard.setData(ClipboardData(text: js));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('JSON snapshot copied to clipboard.')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // SQLite table audit
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Local SQLite Tables', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final e in counts.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Text(e.key, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                          const Spacer(),
                          Text('${e.value} rows', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.conflictColor,
              side: const BorderSide(color: AppTheme.conflictColor),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () async {
              await state.clearAllData();
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Wipe All Local Data'),
          ),
        ],
      ),
    );
  }

  Future<void> _importWithRationale(BuildContext context) async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Why Photo Access?'),
        content: const Text(
          'LifeCache reads photo timestamps and EXIF GPS metadata locally via Android MediaStore to place real photos onto your timeline.\n\n'
          'No photos ever leave your device. If you deny access, LifeCache continues working normally with the SYNTHETIC demo persona.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Continue')),
        ],
      ),
    );
    if (proceed != true || !context.mounted) return;
    final res = await context.read<LifeCacheProvider>().importDevicePhotos();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
    }
  }
}
