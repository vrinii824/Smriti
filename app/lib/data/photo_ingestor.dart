import 'dart:typed_data';

import 'package:lifecache_core/lifecache_core.dart';
import 'package:photo_manager/photo_manager.dart';

import 'signal_bridge.dart';

class PhotoImportResult {
  final bool permissionDenied;
  final List<Evidence> items;
  final String message;
  const PhotoImportResult({
    required this.permissionDenied,
    required this.items,
    required this.message,
  });
}

/// Reads recent device photos & screenshots strictly within the last 24 hours
/// (falling back to 48 hours if 0 photos were taken today — NEVER pulling ancient
/// months!), runs 100% on-device ML Kit OCR + Visual Scene Labeling, caches crisp
/// thumbnails for Story previews, and reverse-geocodes EXIF coordinates.
class PhotoIngestor {
  final SignalBridge _bridge;
  PhotoIngestor([SignalBridge? bridge]) : _bridge = bridge ?? SignalBridge();

  static final Map<String, Uint8List> _thumbCache = {};
  static final Map<String, String> _geoCache = {};

  static Uint8List? cachedThumb(String assetId) => _thumbCache[assetId];

  static void clearCaches() {
    _thumbCache.clear();
    _geoCache.clear();
  }

  static Future<Uint8List?> loadThumbnail(String assetId) async {
    final existing = _thumbCache[assetId];
    if (existing != null) return existing;
    try {
      final entity = await AssetEntity.fromId(assetId);
      if (entity == null) return null;
      final bytes = await entity.thumbnailDataWithSize(const ThumbnailSize(320, 320), quality: 82);
      if (bytes != null) {
        if (_thumbCache.length > 140) _thumbCache.remove(_thumbCache.keys.first);
        _thumbCache[assetId] = bytes;
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Loads a high-resolution preview image for the full-screen Photo Lightbox.
  static Future<Uint8List?> loadFullPreview(String assetId) async {
    try {
      final entity = await AssetEntity.fromId(assetId);
      if (entity == null) return null;
      return await entity.thumbnailDataWithSize(const ThumbnailSize(1400, 1400), quality: 90);
    } catch (_) {
      return loadThumbnail(assetId);
    }
  }

  Future<PhotoImportResult> importRecentPhotos({
    int limit = 24,
    int hoursBack = 24,
    bool enableOcr = true,
  }) async {
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        return const PhotoImportResult(
          permissionDenied: true,
          items: [],
          message: 'Gallery access was skipped. You can grant it anytime from Vault.',
        );
      }

      final now = DateTime.now();
      var cutoff = now.subtract(Duration(hours: hoursBack));
      var assets = await _queryWindow(cutoff: cutoff, now: now, limit: limit);
      var windowLabel = 'last ${hoursBack}h';

      // If zero photos in the last 24h, gently check the last 48h (never jumping months back!)
      if (assets.isEmpty && hoursBack <= 24) {
        cutoff = now.subtract(const Duration(hours: 48));
        assets = await _queryWindow(cutoff: cutoff, now: now, limit: 15);
        windowLabel = 'last 48h';
      }

      if (assets.isEmpty) {
        return const PhotoImportResult(
          permissionDenied: false,
          items: [],
          message: 'No new photos taken in the last 24–48 hours.',
        );
      }

      final out = <Evidence>[];
      var ocrScanned = 0;

      for (final asset in assets) {
        final createdLocal = asset.createDateTime;
        // Hard guard against corrupt ancient or future EXIF dates
        if (createdLocal.isBefore(cutoff) || createdLocal.isAfter(now.add(const Duration(minutes: 15)))) {
          continue;
        }
        final created = createdLocal.toUtc();
        final latLng = await asset.latlngAsync();
        final hasGeo = latLng != null && (latLng.latitude != 0.0 || latLng.longitude != 0.0);
        String? placeName;
        if (hasGeo) {
          final key = '${latLng.latitude.toStringAsFixed(2)},${latLng.longitude.toStringAsFixed(2)}';
          placeName = _geoCache[key];
          if (placeName == null) {
            placeName = await _bridge.reverseGeocode(latLng.latitude, latLng.longitude);
            if (placeName != null && placeName.isNotEmpty) {
              _geoCache[key] = placeName;
            }
          }
        }
        final title = asset.title ?? 'Photo_${asset.id}';
        final isScreenshot = title.toLowerCase().contains('screenshot') ||
            (asset.relativePath?.toLowerCase().contains('screenshot') ?? false);

        // Pre-warm crisp thumbnail for immediate Story preview
        if (out.length < 18 && !_thumbCache.containsKey(asset.id)) {
          final bytes = await asset.thumbnailDataWithSize(const ThumbnailSize(280, 280), quality: 80);
          if (bytes != null) _thumbCache[asset.id] = bytes;
        }

        // Run 100% on-device ML Kit OCR + Visual Scene Labeling only when opt-in OCR is enabled!
        var caption = isScreenshot ? 'Screenshot ($title)' : (placeName != null ? 'Photo at $placeName' : 'Camera Photo');
        if (enableOcr && ocrScanned < 12) {
          final vision = await _bridge.analyzePhoto(asset.id);
          ocrScanned++;
          if (vision.hasInsight) {
            caption = vision.toHumanCaption(isScreenshot: isScreenshot, placeName: placeName);
          }
        }

        out.add(Evidence(
          id: 'media-${asset.id}',
          type: isScreenshot ? SourceType.screenshot : SourceType.photo,
          tStart: created,
          tEnd: created,
          geo: hasGeo ? GeoPoint(latLng.latitude, latLng.longitude) : null,
          placeName: placeName,
          text: caption,
          source: isScreenshot ? 'screenshot' : 'photo',
          provenance: Provenance(
            origin: 'MediaStore+MLKit',
            ref: asset.id,
            clock: ClockKind.utc,
          ),
          synthetic: false,
          mediaPath: asset.id,
        ));
      }

      final shotCount = out.where((e) => e.type == SourceType.screenshot).length;
      final photoCount = out.length - shotCount;
      return PhotoImportResult(
        permissionDenied: false,
        items: out,
        message: out.isEmpty
            ? 'No photos captured in the last 24–48 hours.'
            : 'Synced $photoCount photo${photoCount == 1 ? '' : 's'} & $shotCount screenshot${shotCount == 1 ? '' : 's'} ($windowLabel) with on-device OCR & Vision.',
      );
    } catch (_) {
      return const PhotoImportResult(
        permissionDenied: false,
        items: [],
        message: 'Could not read gallery photos right now.',
      );
    }
  }

  Future<List<AssetEntity>> _queryWindow({
    required DateTime cutoff,
    required DateTime now,
    required int limit,
  }) async {
    final filter = FilterOptionGroup(
      orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      createTimeCond: DateTimeCond(min: cutoff, max: now.add(const Duration(minutes: 15))),
    );
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      onlyAll: true,
      filterOption: filter,
    );
    if (albums.isEmpty) return const [];
    final raw = await albums.first.getAssetListPaged(page: 0, size: limit);
    // Double-sort newest first to guard OEM MediaStore quirks
    final list = List<AssetEntity>.from(raw)
      ..sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    return list;
  }
}
