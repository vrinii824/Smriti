import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/depth_card.dart';
import '../ui/widgets/ghost_card.dart';
import '../widgets/layer_badge.dart';
import 'event_detail_screen.dart';
import 'models_screen.dart';

/// Offline query screen:
///  * Always produces an instant, deterministic TF-IDF timeline reconstruction
///    with every item badged DIRECT EVIDENCE or AI-INFERRED.
///  * When a local GGUF model (Light 0.5B or Medium 1.5B, <2 GB) is active,
///    streams a grounded on-device synthesis strictly separated from evidence.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _ctrl = TextEditingController();
  QueryAnswer? _answer;
  String _aiSynthesis = '';
  StreamSubscription<String>? _sub;
  bool _autoRan = false;

  static const _demoSuggestions = [
    'What happened at my college presentation?',
    'Where did I have lunch?',
    'Was gym cancelled?',
    'What happened at Phoenix Mall?',
  ];

  static const _tripSuggestions = [
    'Was scuba diving cancelled?',
    'Where did I stay in Goa?',
    'What happened at Hampi?',
    'How did I get from Goa to Hampi?',
  ];

  List<String> _suggestionsFor(LifeCacheProvider state) =>
      state.tripDayLoaded > 0 ? _tripSuggestions : _demoSuggestions;

  @override
  void dispose() {
    _sub?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _runQuery(LifeCacheProvider state, LocalAiProvider ai, [String? preset]) {
    if (preset != null) {
      _ctrl.text = preset;
      _ctrl.selection = TextSelection.collapsed(offset: preset.length);
    }
    final q = _ctrl.text.trim();
    final res = state.result;
    if (res == null || q.isEmpty) return;
    FocusScope.of(context).unfocus();
    _sub?.cancel();
    final ans = answerQuery(res, q, cfg: state.config);
    setState(() {
      _answer = ans;
      _aiSynthesis = '';
    });
    _sub = ai
        .synthesizeAnswer(question: q, answer: ans, cfg: state.config)
        .listen((tok) {
      if (!mounted) return;
      setState(() => _aiSynthesis += tok);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final ai = context.watch<LocalAiProvider>();
    final offset = state.config.utcOffset;
    final suggestions = _suggestionsFor(state);

    if (!_autoRan && state.result != null) {
      _autoRan = true;
      final initialQ = _ctrl.text.trim().isEmpty ? suggestions.first : _ctrl.text.trim();
      _ctrl.text = initialQ;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runQuery(state, ai, initialQ);
      });
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'Ask Your Timeline',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ModelsScreen()),
              ),
              icon: const Icon(Icons.memory_rounded, size: 16),
              label: Text(ai.hasActiveModel ? ai.activeSpec!.name : 'Local engine'),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          ai.hasActiveModel
              ? 'Grounded on-device ${ai.activeSpec!.name} active (100% offline). Citations stay strictly separated into DIRECT EVIDENCE vs AI-INFERRED.'
              : '100% offline algorithmic local engine (TF-IDF retrieval + deterministic extractive synthesis). Zero cloud calls, zero INTERNET permission.',
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.35),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HelixTokens.rMd),
            boxShadow: state.liteVisuals
                ? null
                : [
                    BoxShadow(
                      color: HelixTokens.accent.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  onSubmitted: (_) => _runQuery(state, ai),
                  decoration: const InputDecoration(
                    hintText: 'Ask about an event, place, or day...',
                    prefixIcon: Icon(Icons.search_rounded, color: HelixTokens.accent),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: state.result == null ? null : () => _runQuery(state, ai),
                child: const Text('Ask'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final q in suggestions)
              ActionChip(
                label: Text(q, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                onPressed: state.result == null ? null : () => _runQuery(state, ai, q),
              ),
          ],
        ),
        const SizedBox(height: 16),

        if (_aiSynthesis.isNotEmpty || ai.isGenerating) ...[
          GhostCard(
            color: HelixTokens.accent,
            liteMode: state.liteVisuals,
            semanticsLabel: 'Local AI synthesis',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    LayerBadge.localAi(
                      ai.hasActiveModel
                          ? '${ai.activeSpec!.name.toUpperCase()} · LOCAL'
                          : 'LOCAL ENGINE (OFFLINE)',
                    ),
                    if (ai.isGenerating)
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _aiSynthesis.isEmpty ? 'Synthesizing locally on-device...' : _aiSynthesis.trim(),
                  style: TextStyle(fontSize: 13.5, height: 1.45, color: Theme.of(context).colorScheme.onSurface),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (_answer != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: HelixTokens.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _answer!.interpretation,
                      style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final it in _answer!.items) ...[
            if (it.layer == Layer.inferred)
              GhostCard(
                liteMode: state.liteVisuals,
                semanticsLabel: 'AI-inferred: ${it.title}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        LayerBadge.inferred(),
                        Text(
                          '${hhmm(it.start.add(offset))}–${hhmm(it.end.add(offset))}',
                          style: const TextStyle(fontSize: 12, color: HelixTokens.inferredGlow),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(it.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Theme.of(context).colorScheme.onSurface)),
                    const SizedBox(height: 4),
                    Text(it.subtitle, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ),
              )
            else
              DepthCard(
                confidence: it.confidence,
                cancelled: it.cancelled,
                liteMode: state.liteVisuals,
                accentColor: _answer!.focus?.id == it.id ? HelixTokens.accent : HelixTokens.evidence,
                semanticsLabel: 'Direct evidence: ${it.title}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: it.id)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        LayerBadge.evidence(),
                        if (_answer!.focus?.id == it.id)
                          const LayerBadge(
                            label: 'BEST MATCH',
                            color: HelixTokens.accent,
                            background: Color(0x2638BDF8),
                          ),
                        Text(
                          '${hhmm(it.start.add(offset))}–${hhmm(it.end.add(offset))}',
                          style: const TextStyle(fontSize: 12, color: HelixTokens.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(it.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Theme.of(context).colorScheme.onSurface)),
                    const SizedBox(height: 2),
                    Text(
                      '${it.subtitle} · Confidence ${(it.confidence * 100).round()}%',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}
