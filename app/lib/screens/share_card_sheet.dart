import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/smriti_emblem.dart';

enum _PosterStyle { midnight, cream, aurora }

/// Viral WhatsApp / Instagram Story Poster Sheet with 3 luxury templates
/// (Midnight, Cream, Aurora Prism), real 3x high-res PNG capture via Android
/// FileProvider, and instant clipboard / text fallback.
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
  _PosterStyle _style = _PosterStyle.midnight;
  final GlobalKey _posterKey = GlobalKey();
  bool _capturing = false;

  Future<void> _sharePosterPng(LifeCacheProvider state, String shareBody) async {
    if (_capturing) return;
    HapticFeedback.mediumImpact();
    setState(() => _capturing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final img = await boundary.toImage(pixelRatio: 3.0);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        if (data != null) {
          final bytes = data.buffer.asUint8List();
          final ok = await state.signals.sharePngBytes(
            bytes,
            title: '${widget.dayTitle} — Smriti Story',
            caption: shareBody,
          );
          if (ok) {
            if (mounted) Navigator.of(context).pop();
            return;
          }
        }
      }
    } catch (_) {
      // Fall through cleanly to native text share if image capture is unavailable (e.g. headless test).
    } finally {
      if (mounted) setState(() => _capturing = false);
    }

    await state.signals.shareText('${widget.dayTitle} — Smriti Story', shareBody);
    if (mounted) Navigator.of(context).pop();
  }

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
    final starCount = verified.where((i) => state.isFavorite(i.id)).length;

    final isLight = _style == _PosterStyle.cream;
    final bgColors = switch (_style) {
      _PosterStyle.midnight => const [Color(0xFF070C1A), Color(0xFF101C36), Color(0xFF091224)],
      _PosterStyle.cream => const [Color(0xFFFFFBF4), Color(0xFFF6EFE2), Color(0xFFFDF8EE)],
      _PosterStyle.aurora => const [Color(0xFF0B1026), Color(0xFF1A1542), Color(0xFF0A2736)],
    };
    final borderColor = switch (_style) {
      _PosterStyle.midnight => HelixTokens.accent.withValues(alpha: 0.45),
      _PosterStyle.cream => const Color(0xFFD6C7AE),
      _PosterStyle.aurora => const Color(0xFF67E8F9).withValues(alpha: 0.58),
    };
    final inkPrimary = isLight ? const Color(0xFF111827) : Colors.white;
    final inkMuted = isLight ? const Color(0xFF4B5563) : Colors.white70;
    final accentTime = switch (_style) {
      _PosterStyle.midnight => HelixTokens.accent,
      _PosterStyle.cream => HelixTokens.accentIndigo,
      _PosterStyle.aurora => const Color(0xFF67E8F9),
    };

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
                        'Share Your Story Poster',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                      Text(
                        'Shares as a crisp high-res image for WhatsApp, IG & friends.',
                        style: TextStyle(fontSize: 12.2, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 3-style luxury theme switcher (Midnight | Cream | Aurora)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.palette_outlined, size: 15, color: HelixTokens.accent),
                    const SizedBox(width: 5),
                    Text(
                      'Style:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Midnight', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  selected: _style == _PosterStyle.midnight,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _style = _PosterStyle.midnight);
                  },
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Cream', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  selected: _style == _PosterStyle.cream,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _style = _PosterStyle.cream);
                  },
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('✦ Aurora', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  selected: _style == _PosterStyle.aurora,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _style = _PosterStyle.aurora);
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Capturable High-Res Poster Card
            RepaintBoundary(
              key: _posterKey,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: bgColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: borderColor, width: 1.5),
                ),
                child: Stack(
                  children: [
                    if (_style == _PosterStyle.aurora) ...[
                      Positioned(
                        top: -48,
                        right: -36,
                        child: Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFF818CF8).withValues(alpha: 0.36),
                                const Color(0xFF818CF8).withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -54,
                        left: -26,
                        child: Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                HelixTokens.evidence.withValues(alpha: 0.30),
                                HelixTokens.evidence.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const SmritiEmblem(size: 32, showGlow: false),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'S M R I T I',
                                      style: TextStyle(
                                        color: inkPrimary,
                                        fontSize: 12.2,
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
                                    color: isLight ? const Color(0xFF047857) : HelixTokens.evidenceGlow,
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
                            '${verified.length} moments · $places ${places == 1 ? 'place' : 'places'}'
                            '${starCount > 0 ? ' · ★ $starCount highlight${starCount == 1 ? '' : 's'}' : ''}'
                            ' · 100% On-Device',
                            style: TextStyle(color: accentTime, fontSize: 11.8, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 14),
                          for (final it in verified.take(5)) ...[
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
                                      decoration: BoxDecoration(
                                        color: state.isFavorite(it.id)
                                            ? const Color(0xFFFBBF24)
                                            : HelixTokens.evidence,
                                        shape: BoxShape.circle,
                                      ),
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
                                      '${state.isFavorite(it.id) ? '★ ' : ''}${it.title}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: inkPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
                              color: inkPrimary.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.shield_rounded, size: 13, color: HelixTokens.evidence),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Woven privately on Smriti · Zero Cloud',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: inkMuted, fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _capturing ? null : () => _sharePosterPng(state, shareBody),
                    icon: _capturing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.image_rounded, size: 18),
                    label: Text(
                      _capturing ? 'Preparing…' : 'Share PNG',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    await Clipboard.setData(ClipboardData(text: shareBody));
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Story recap copied — ready to share!')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy Text'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
