import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/dashed_card.dart';
import '../widgets/layer_badge.dart';
import 'event_detail_screen.dart';

/// Rule-based offline query screen (TF-IDF + day parser) with optional
/// on-device Local LLM grounded summary when a local GGUF model is active.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _ctrl = TextEditingController(text: 'What happened at my college presentation?');
  QueryAnswer? _answer;

  static const _suggestions = [
    'What happened at my college presentation?',
    'Where did I have lunch?',
    'Was gym cancelled?',
    'What happened at Phoenix Mall?',
  ];

  void _runQuery(LifeCacheProvider state, [String? preset]) {
    if (preset != null) _ctrl.text = preset;
    final res = state.result;
    if (res == null || _ctrl.text.trim().isEmpty) return;
    setState(() {
      _answer = answerQuery(res, _ctrl.text.trim(), cfg: state.config);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final offset = state.config.utcOffset;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Ask Your Timeline',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.primaryDark),
        ),
        const SizedBox(height: 4),
        const Text(
          'Offline rule-based TF-IDF search over your experience graph. Every returned item stays explicitly badged DIRECT EVIDENCE or AI-INFERRED.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                onSubmitted: (_) => _runQuery(state),
                decoration: const InputDecoration(
                  hintText: 'Ask about an event, place, or day...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: state.result == null ? null : () => _runQuery(state),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Ask'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final q in _suggestions)
              ActionChip(
                label: Text(q, style: const TextStyle(fontSize: 12)),
                onPressed: state.result == null ? null : () => _runQuery(state, q),
              ),
          ],
        ),
        const SizedBox(height: 16),

        if (_answer != null) ...[
          Card(
            color: const Color(0xFFEFF6FF),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _answer!.interpretation,
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.primaryDark, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final it in _answer!.items) ...[
            if (it.layer == Layer.inferred)
              DashedCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        LayerBadge.inferred(),
                        const Spacer(),
                        Text(
                          '${hhmm(it.start.add(offset))}–${hhmm(it.end.add(offset))}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(it.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(it.subtitle, style: const TextStyle(fontSize: 12.5, color: Color(0xFF78350F))),
                  ],
                ),
              )
            else
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: _answer!.focus?.id == it.id ? AppTheme.primary : const Color(0xFFE2E8F0),
                    width: _answer!.focus?.id == it.id ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: it.id)),
                  ),
                  title: Row(
                    children: [
                      LayerBadge.evidence(),
                      if (_answer!.focus?.id == it.id) ...[
                        const SizedBox(width: 6),
                        const LayerBadge(
                          label: 'BEST MATCH',
                          color: AppTheme.primary,
                          background: Color(0xFFEFF6FF),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        '${hhmm(it.start.add(offset))}–${hhmm(it.end.add(offset))}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          it.title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.primaryDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${it.subtitle} · Confidence ${(it.confidence * 100).round()}%',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}
