import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../../data/photo_ingestor.dart';
import '../../state/lifecache_provider.dart';
import '../theme/tokens.dart';

/// Displays real MediaStore or local-file photo thumbnails inside Story & Detail cards.
/// Every thumbnail is tappable to open the full-screen pinch-to-zoom Photo Preview
/// Lightbox complete with on-device ML Kit OCR text & Smriti AI Vision commentary!
class EvidencePhotoStrip extends StatelessWidget {
  final List<Evidence> photoItems;
  final String? momentTitle;
  const EvidencePhotoStrip({super.key, required this.photoItems, this.momentTitle});

  @override
  Widget build(BuildContext context) {
    final allMedia = photoItems
        .where((e) => (e.type == SourceType.photo || e.type == SourceType.screenshot) && e.mediaPath != null)
        .toList();
    if (allMedia.isEmpty) return const SizedBox.shrink();

    final visible = allMedia.take(4).toList();
    final extra = allMedia.length - visible.length;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 82,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: visible.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (ctx, i) => _ThumbTile(
            evidence: visible[i],
            extraOverlay: (i == visible.length - 1 && extra > 0) ? '+$extra' : null,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(ctx, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  builder: (_) => PhotoPreviewLightbox(
                    items: allMedia,
                    initialIndex: i,
                    momentTitle: momentTitle ?? 'Photo Memory',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ThumbTile extends StatefulWidget {
  final Evidence evidence;
  final String? extraOverlay;
  final VoidCallback onTap;
  const _ThumbTile({required this.evidence, this.extraOverlay, required this.onTap});

  @override
  State<_ThumbTile> createState() => _ThumbTileState();
}

class _ThumbTileState extends State<_ThumbTile> {
  Uint8List? _bytes;
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mp = widget.evidence.mediaPath;
    if (mp == null || mp.isEmpty) return;
    if (mp.startsWith('/') || mp.contains('\\')) {
      final f = File(mp);
      if (await f.exists() && mounted) {
        setState(() => _file = f);
      }
      return;
    }
    final cached = PhotoIngestor.cachedThumb(mp);
    if (cached != null) {
      _bytes = cached;
      return;
    }
    final loaded = await PhotoIngestor.loadThumbnail(mp);
    if (loaded != null && mounted) {
      setState(() => _bytes = loaded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isShot = widget.evidence.type == SourceType.screenshot;
    final hasOcr = widget.evidence.text.contains('Reads:') || widget.evidence.text.contains('Scene:');
    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            color: HelixTokens.bgSurface,
            border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.35)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_bytes != null)
                Image.memory(_bytes!, fit: BoxFit.cover)
              else if (_file != null)
                Image.file(_file!, fit: BoxFit.cover)
              else
                Center(
                  child: Icon(
                    isShot ? Icons.screenshot_rounded : Icons.photo_rounded,
                    size: 24,
                    color: HelixTokens.accent,
                  ),
                ),
              if (widget.extraOverlay != null)
                Container(
                  color: Colors.black.withValues(alpha: 0.56),
                  alignment: Alignment.center,
                  child: Text(
                    widget.extraOverlay!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                )
              else ...[
                if (hasOcr)
                  Positioned(
                    left: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: HelixTokens.evidence.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Text(
                        'AI OCR',
                        style: TextStyle(fontSize: 7.8, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ),
                  ),
                if (isShot)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.74),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('SHOT', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-Screen Interactive Photo Preview Lightbox with Pinch-to-Zoom, Swipe,
/// Date/Time/Place header, and Live On-Device ML Kit OCR + Smriti AI Commentary!
class PhotoPreviewLightbox extends StatefulWidget {
  final List<Evidence> items;
  final int initialIndex;
  final String momentTitle;

  const PhotoPreviewLightbox({
    super.key,
    required this.items,
    required this.initialIndex,
    required this.momentTitle,
  });

  @override
  State<PhotoPreviewLightbox> createState() => _PhotoPreviewLightboxState();
}

class _PhotoPreviewLightboxState extends State<PhotoPreviewLightbox> {
  late final PageController _pageCtrl;
  late int _idx;
  final Map<String, Uint8List?> _fullCache = {};
  final Map<String, String> _liveVisionCaptions = {};
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _idx = widget.initialIndex.clamp(0, widget.items.length - 1);
    _pageCtrl = PageController(initialPage: _idx);
    _loadImageFor(_idx);
  }

  Future<void> _loadImageFor(int i) async {
    if (i < 0 || i >= widget.items.length) return;
    final mp = widget.items[i].mediaPath;
    if (mp == null || mp.isEmpty || _fullCache.containsKey(mp)) return;
    if (mp.startsWith('/') || mp.contains('\\')) {
      final f = File(mp);
      if (await f.exists()) {
        final b = await f.readAsBytes();
        if (mounted) setState(() => _fullCache[mp] = b);
      }
      return;
    }
    final bytes = await PhotoIngestor.loadFullPreview(mp);
    if (mounted) setState(() => _fullCache[mp] = bytes ?? PhotoIngestor.cachedThumb(mp));
  }

  Future<void> _scanCurrentWithOcr(Evidence item) async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final caption = await context.read<LifeCacheProvider>().runVisionOcrOnEvidence(item);
      if (mounted) {
        if (caption != null && caption.isNotEmpty) {
          setState(() => _liveVisionCaptions[item.id] = caption);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Scanned on-device — no readable text or new labels found.')),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  String _formatDate(DateTime local) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[local.weekday - 1]} ${local.day} ${mo[local.month - 1]} ${local.year}';
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final item = widget.items[_idx];
    final local = item.tStart.add(state.config.utcOffset);
    final caption = _liveVisionCaptions[item.id] ?? item.text;
    final hasVision = caption.contains('Reads:') || caption.contains('Scene:');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.momentTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
            ),
            Text(
              '${_formatDate(local)} · ${hhmm(local)} · Photo ${_idx + 1} of ${widget.items.length}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: widget.items.length,
              onPageChanged: (i) {
                setState(() => _idx = i);
                _loadImageFor(i);
              },
              itemBuilder: (_, i) {
                final ev = widget.items[i];
                final mp = ev.mediaPath;
                final bytes = mp != null ? (_fullCache[mp] ?? PhotoIngestor.cachedThumb(mp)) : null;
                if (bytes == null) {
                  return const Center(
                    child: CircularProgressIndicator(color: HelixTokens.accent, strokeWidth: 2),
                  );
                }
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                );
              },
            ),
          ),

          // Bottom AI Vision & On-Device OCR Commentary Dock
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1224),
                border: Border(top: BorderSide(color: HelixTokens.accent.withValues(alpha: 0.35))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 16, color: HelixTokens.evidenceGlow),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'SMRITI ON-DEVICE AI VISION & OCR',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                            color: HelixTokens.evidenceGlow,
                          ),
                        ),
                      ),
                      if (hasVision)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: caption));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Extracted photo text copied!')),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_rounded, size: 14, color: HelixTokens.accent),
                          label: const Text('Copy', style: TextStyle(fontSize: 11.5, color: HelixTokens.accent)),
                        )
                      else
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: _scanning ? null : () => _scanCurrentWithOcr(item),
                          icon: _scanning
                              ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.document_scanner_rounded, size: 15),
                          label: Text(_scanning ? 'Scanning…' : 'Scan OCR & Vision', style: const TextStyle(fontSize: 11.5)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasVision
                        ? caption
                        : 'Captured on ${_formatDate(local)} at ${hhmm(local)}'
                            '${item.placeName != null ? ' · ${item.placeName}' : ''}. '
                            'Tap "Scan OCR & Vision" to read text & identify objects offline!',
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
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

/// Interactive voice playback strip shown on Story cards with recorded `.m4a` clips.
class VoiceNotePlayBar extends StatelessWidget {
  final String label;
  final bool isPlaying;
  final VoidCallback onToggle;

  const VoiceNotePlayBar({
    super.key,
    required this.label,
    required this.isPlaying,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: HelixTokens.accentIndigo.withValues(alpha: isDark ? 0.20 : 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HelixTokens.accentIndigo.withValues(alpha: 0.42)),
          ),
          child: Row(
            children: [
              Icon(
                isPlaying ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded,
                color: HelixTokens.accent,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isPlaying ? 'Playing...' : 'Play Voice',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HelixTokens.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
