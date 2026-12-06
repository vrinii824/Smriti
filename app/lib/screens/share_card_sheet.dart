import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/smriti_emblem.dart';

/// Viral WhatsApp / IG Story Card Sheet with 2 switchable aesthetic templates
/// (Obsidian Prism & Editorial Cream Strip), zero clipped lines, and zero jargon.
class ShareCardSheet extends StatefulWidget {
  final String dayTitle;
  final List<TimelineItem> items;

  const ShareCardSheet({super.key, required this.dayTitle, required this.items});

  static Future<void> show(
    BuildContext context, {
    required String dayTitle,
    required List<TimelineItem> items,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => ShareCardSheet(dayTitle: dayTitle, items: items),
    );
  }

  @override
  State<ShareCardSheet> createState() => _ShareCardSheetState();
}

class _ShareCardSheetState extends State<ShareCardSheet> {
  bool _editorialCream = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final offset = state.config.utcOffset;
    final verified = widget.items.where((i) => i.layer == Layer.evidence && !i.cancelled).toList();
    final places = (state.result?.events ?? const <Event>[])
        .where((e) => !e.cancelled && e.placeName != null)
        .map((e) => e.placeName!)
        .toSet()
        .length;
    final shareBody = state.buildShareableDayRecap(widget.dayTitle, widget.items);

    final bgColors = _editorialCream
        ? const [Color(0xFFFFFBF4), Color(0xFFF6EFE2), Color(0xFFFDF8EE)]
        : const [Color(0xFF070C1A), Color(0xFF101C36), Color(0xFF091224)];
    final inkPrimary = _editorialCream ? const Color(0xFF111827) : Colors.white;
    final inkMuted = _editorialCream ? const Color(0xFF4B5563) : Colors.white70;
    final accentTime = _editorialCream ? HelixTokens.accentIndigo : HelixTokens.accent;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share Your Story Card',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                      Text(
                        'Ready for WhatsApp, trips & daily recaps.',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Clear 2-segment visual theme switcher (Midnight | Cream)
            Row(
              children: [
                const Icon(Icons.palette_outlined, size: 15, color: HelixTokens.accent),
                const SizedBox(width: 6),
                Text(
                  'Card Style:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Midnight', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  selected: !_editorialCream,
                  onSelected: (_) => setState(() => _editorialCream = false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Cream', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  selected: _editorialCream,
                  onSelected: (_) => setState(() => _editorialCream = true),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Shareable Poster Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: bgColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: _editorialCream
                      ? const Color(0xFFD6C7AE)
                      : HelixTokens.accent.withValues(alpha: 0.45),
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SmritiEmblem(size: 30, showGlow: false),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'S M R I T I',
                              style: TextStyle(
                                color: inkPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2.2,
                              ),
                            ),
                            Text(
                              'Live it once. Recall what really happened.',
                              style: TextStyle(color: inkMuted, fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: HelixTokens.evidence.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(HelixTokens.rPill),
                          border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.55)),
                        ),
                        child: Text(
                          'VERIFIED DAY',
                          style: TextStyle(
                            color: _editorialCream ? const Color(0xFF047857) : HelixTokens.evidenceGlow,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.dayTitle,
                    style: TextStyle(
                      color: inkPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${verified.length} moments · $places ${places == 1 ? 'place' : 'places'} · 100% On-Device',
                    style: TextStyle(color: accentTime, fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  for (final it in verified.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(color: HelixTokens.evidence, shape: BoxShape.circle),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hhmm(it.start.add(offset)),
                            style: TextStyle(color: accentTime, fontSize: 12.2, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              it.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: inkPrimary, fontSize: 13, fontWeight: FontWeight.w700, height: 1.25),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (verified.length > 5)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '+ ${verified.length - 5} more verified moment${verified.length - 5 == 1 ? '' : 's'}',
                        style: TextStyle(color: inkMuted, fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: inkPrimary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shield_rounded, size: 13, color: HelixTokens.evidence),
                        const SizedBox(width: 6),
                        Text(
                          'Woven privately on Smriti · Zero Cloud',
                          style: TextStyle(color: inkMuted, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await state.signals.shareText('${widget.dayTitle} — Smriti Story', shareBody);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share to Friends'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: shareBody));
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Story recap copied — ready to share!')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
