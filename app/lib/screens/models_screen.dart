import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/local_ai_service.dart';
import '../theme/app_theme.dart';
import '../widgets/layer_badge.dart';
import '../widgets/tilt_3d_card.dart';

/// In-app Local AI Model Manager.
/// Offers two curated open-source GGUF models — Light (469 MB) and Medium (1.04 GB),
/// both strictly under 2 GB — downloaded on-demand after app install and executed
/// 100% offline via llama.cpp (`llamadart`).
class ModelsScreen extends StatelessWidget {
  const ModelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<LocalAiProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Local On-Device AI Models')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Tilt3DCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            glowColor: AppTheme.localAiColor,
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF0369A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    LayerBadge.localAi('100% OFFLINE INFERENCE'),
                    const Text('< 2 GB each', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFFBAE6FD))),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose a Light or Medium open-source GGUF model to download once from Hugging Face. '
                  'After download, inference runs completely locally via llama.cpp (works in Airplane Mode). '
                  'AI summaries are always badged separately from DIRECT EVIDENCE.',
                  style: TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFFE2E8F0)),
                ),
              ],
            ),
          ),
          if (ai.errorMessage != null) ...[
            const SizedBox(height: 10),
            Card(
              color: AppTheme.conflictTint,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  ai.errorMessage!,
                  style: const TextStyle(color: AppTheme.conflictColor, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (final spec in kLocalModels) ...[
            _ModelCard(spec: spec),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 6),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Zero-Download Mode Always Works', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  SizedBox(height: 4),
                  Text(
                    'Even without downloading a model, LifeCache reconstructs timelines, detects contradictions, '
                    'infers travel/routine gaps, and answers Ask queries deterministically offline.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.35),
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

class _ModelCard extends StatelessWidget {
  final LocalModelSpec spec;
  const _ModelCard({required this.spec});

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<LocalAiProvider>();
    final downloaded = ai.isDownloaded(spec.id);
    final downloading = ai.isDownloading(spec.id);
    final active = ai.activeModelId == spec.id;
    final progress = ai.downloadProgress(spec.id);
    final recMb = (ai.receivedBytes(spec.id) / (1024 * 1024)).toStringAsFixed(1);

    final isLight = spec.tier == ModelTier.light;

    return Tilt3DCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      glowColor: active ? AppTheme.localAiColor : (isLight ? AppTheme.evidenceColor : AppTheme.primary),
      border: active ? Border.all(color: AppTheme.localAiColor, width: 2) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Row(
              children: [
                LayerBadge(
                  label: isLight ? 'LIGHT MODEL' : 'MEDIUM MODEL',
                  color: isLight ? AppTheme.evidenceColor : AppTheme.primary,
                  background: isLight ? AppTheme.evidenceTint : const Color(0xFFEFF6FF),
                  icon: isLight ? Icons.bolt_rounded : Icons.psychology_rounded,
                ),
                const SizedBox(width: 8),
                if (active) LayerBadge.localAi('ACTIVE'),
                const Spacer(),
                Text(
                  spec.sizeLabel,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(spec.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(
              '${spec.quantization} · ${spec.license} · ${spec.ramHint}',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(spec.summary, style: TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            if (downloading) ...[
              LinearProgressIndicator(value: progress, minHeight: 7, borderRadius: BorderRadius.circular(4)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Downloading... ${(progress * 100).toStringAsFixed(0)}% ($recMb MB / ${spec.sizeLabel})',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => ai.cancelDownload(spec.id),
                    child: const Text('Cancel', style: TextStyle(color: AppTheme.conflictColor)),
                  ),
                ],
              ),
            ] else if (!downloaded) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => ai.downloadModel(spec),
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
                  icon: const Icon(Icons.download_rounded),
                  label: Text('Download ${spec.sizeLabel}'),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: active
                        ? OutlinedButton.icon(
                            onPressed: ai.isModelLoading ? null : () => ai.unloadModel(),
                            icon: const Icon(Icons.stop_circle_outlined),
                            label: const Text('Unload Model'),
                          )
                        : FilledButton.icon(
                            onPressed: ai.isModelLoading ? null : () => ai.loadModel(spec),
                            style: FilledButton.styleFrom(backgroundColor: AppTheme.localAiColor),
                            icon: ai.isModelLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.play_arrow_rounded),
                            label: Text(ai.isModelLoading ? 'Loading...' : 'Load into RAM'),
                          ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Delete downloaded weights',
                    onPressed: () => ai.deleteModel(spec),
                    icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.conflictColor),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}
