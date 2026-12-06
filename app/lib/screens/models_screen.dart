import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../data/local_ai_service.dart';
import '../ui/theme/tokens.dart';

/// Zero-Jargon Offline Minds Hub — everyday users choose between Instant Brain,
/// Smart Mind, Deep Mind, and Genius Mind in plain human language with real
/// working downloads, live MB/s progress, and Airplane-Mode ready activation.
class ModelsScreen extends StatelessWidget {
  const ModelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<LocalAiProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Minds'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: SmritiEvalBadge(topic: SmritiEvalTopic.offlineMindLlm),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Privacy & Airplane-Mode Hero Banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF091224), Color(0xFF142244)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.45)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.airplanemode_active_rounded, color: HelixTokens.evidenceGlow, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'DOWNLOAD ONCE · WORKS IN AIRPLANE MODE',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: HelixTokens.evidenceGlow,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Choose How Smriti Thinks',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 4),
                Text(
                  'Your photos, voice notes, and questions never leave your phone. Pick an Offline Mind below — download it once on Wi-Fi, then ask anything completely offline.',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.8, height: 1.4),
                ),
              ],
            ),
          ),

          if (ai.errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HelixTokens.conflict.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: HelixTokens.conflict.withValues(alpha: 0.45)),
              ),
              child: Text(
                ai.errorMessage!,
                style: const TextStyle(color: HelixTokens.conflict, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Built-in Instant Brain card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? HelixTokens.bgGlass : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: !ai.hasActiveModel ? HelixTokens.evidence : cs.outlineVariant,
                width: !ai.hasActiveModel ? 1.8 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bolt_rounded, color: HelixTokens.accent, size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Instant Brain',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: (!ai.hasActiveModel ? HelixTokens.evidence : HelixTokens.accent).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                      ),
                      child: Text(
                        !ai.hasActiveModel ? 'ACTIVE NOW' : 'BUILT-IN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: !ai.hasActiveModel ? HelixTokens.evidence : HelixTokens.accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Always ready with zero download. Finds your verified moments, skipped plans, and places instantaneously in English or Hinglish.',
                  style: TextStyle(fontSize: 12.8, height: 1.4, color: cs.onSurfaceVariant),
                ),
                if (ai.hasActiveModel) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => ai.unloadModel(),
                    child: const Text('Switch Back to Instant Brain'),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Downloadable Smart Mind, Deep Mind, Genius Mind
          for (final spec in kLocalModels) ...[
            _OfflineMindCard(spec: spec),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _OfflineMindCard extends StatelessWidget {
  final LocalModelSpec spec;
  const _OfflineMindCard({required this.spec});

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<LocalAiProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final downloaded = ai.isDownloaded(spec.id);
    final downloading = ai.isDownloading(spec.id);
    final active = ai.activeModelId == spec.id;
    final progress = ai.downloadProgress(spec.id);
    final recMb = (ai.receivedBytes(spec.id) / (1024 * 1024)).toStringAsFixed(1);
    final speed = ai.speedMBps(spec.id);

    final accent = switch (spec.tier) {
      ModelTier.fast => HelixTokens.evidence,
      ModelTier.balanced => HelixTokens.accent,
      ModelTier.deep => HelixTokens.accentIndigo,
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? HelixTokens.bgGlass : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? HelixTokens.evidence : (spec.tier == ModelTier.fast ? accent.withValues(alpha: 0.45) : cs.outlineVariant),
          width: active ? 2.0 : 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                  ),
                  child: Text(
                    active ? 'ACTIVE OFFLINE' : spec.badgeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: accent),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                spec.sizeLabel,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: cs.onSurface),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            spec.displayName,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cs.onSurface),
          ),
          const SizedBox(height: 5),
          Text(
            spec.consumerSummary,
            style: TextStyle(fontSize: 12.8, height: 1.4, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),

          // Friendly visual Speed & Depth dots (zero tech jargon!)
          Row(
            children: [
              _DotsMeter(label: 'Speed', filled: spec.speedDots, color: HelixTokens.evidence),
              const SizedBox(width: 16),
              _DotsMeter(label: 'Depth', filled: spec.depthDots, color: HelixTokens.accent),
            ],
          ),

          const SizedBox(height: 14),
          if (downloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: progress, minHeight: 8, color: accent),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Downloading ${(progress * 100).toStringAsFixed(0)}% · $recMb / ${spec.sizeLabel}'
                    '${speed > 0.05 ? ' (${speed.toStringAsFixed(1)} MB/s)' : ''}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurface),
                  ),
                ),
                TextButton(
                  onPressed: () => ai.cancelDownload(spec.id),
                  child: const Text('Cancel', style: TextStyle(color: HelixTokens.conflict, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ] else if (!downloaded) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: HelixTokens.bgVoid),
                onPressed: () => ai.downloadModel(spec),
                icon: const Icon(Icons.download_rounded, size: 19),
                label: Text('Download ${spec.displayName} (${spec.sizeLabel})'),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: active
                      ? Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: HelixTokens.evidence.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(HelixTokens.rMd),
                            border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.55)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 17, color: HelixTokens.evidenceGlow),
                              SizedBox(width: 6),
                              Text(
                                'Active · Ready Offline',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: HelixTokens.evidenceGlow,
                                ),
                              ),
                            ],
                          ),
                        )
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: HelixTokens.evidence,
                            foregroundColor: HelixTokens.bgVoid,
                          ),
                          onPressed: ai.isModelLoading ? null : () => ai.loadModel(spec),
                          icon: ai.isModelLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: HelixTokens.bgVoid),
                                )
                              : const Icon(Icons.play_arrow_rounded),
                          label: Text(ai.isModelLoading ? 'Waking Up Mind...' : 'Activate ${spec.displayName}'),
                        ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Remove download',
                  onPressed: () => ai.deleteModel(spec),
                  icon: const Icon(Icons.delete_outline_rounded, color: HelixTokens.conflict),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DotsMeter extends StatelessWidget {
  final String label;
  final int filled;
  final Color color;
  const _DotsMeter({required this.label, required this.filled, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(width: 6),
        for (var i = 0; i < 3; i++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? color : color.withValues(alpha: 0.18),
            ),
          ),
      ],
    );
  }
}
