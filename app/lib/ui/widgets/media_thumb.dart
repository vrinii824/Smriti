import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';

import '../../data/photo_ingestor.dart';
import '../theme/tokens.dart';

/// Displays real MediaStore or local-file photo thumbnails inside Story cards,
/// falling back to a sleek visual placeholder for sample stories.
class EvidencePhotoStrip extends StatelessWidget {
  final List<Evidence> photoItems;
  const EvidencePhotoStrip({super.key, required this.photoItems});

  @override
  Widget build(BuildContext context) {
    final realMedia = photoItems
        .where((e) => (e.type == SourceType.photo || e.type == SourceType.screenshot) && e.mediaPath != null)
        .take(4)
        .toList();
    if (realMedia.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 68,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: realMedia.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => _ThumbTile(evidence: realMedia[i]),
        ),
      ),
    );
  }
}

class _ThumbTile extends StatefulWidget {
  final Evidence evidence;
  const _ThumbTile({required this.evidence});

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
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: HelixTokens.bgSurface,
          border: Border.all(color: HelixTokens.borderGlass),
          borderRadius: BorderRadius.circular(12),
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
                  size: 22,
                  color: HelixTokens.accent,
                ),
              ),
            if (isShot)
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text('SHOT', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
          ],
        ),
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
