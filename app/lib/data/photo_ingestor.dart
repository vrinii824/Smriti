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

/// Reads local device photos & screenshots via Android MediaStore, caches real
/// thumbnails for Story cards, and reverse-geocodes EXIF coordinates into
/// human-friendly place names so users never see raw lat/lng.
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
      final bytes = await entity.thumbnailDataWithSize(const ThumbnailSize(280, 280), quality: 80);
      if (bytes != null) {
        if (_thumbCache.length > 120) _thumbCache.remove(_thumbCache.keys.first);
        _thumbCache[assetId] = bytes;
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<PhotoImportResult> importRecentPhotos({int limit = 50}) async {
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        return const PhotoImportResult(
          permissionDenied: true,
          items: [],
          message: 'Gallery access was skipped. You can grant it anytime from Vault.',
        );
      }

      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
      );
      if (albums.isEmpty) {
        return const PhotoImportResult(
          permissionDenied: false,
          items: [],
          message: 'No photos found on this device yet.',
        );
      }

      final assets = await albums.first.getAssetListPaged(page: 0, size: limit);
      final out = <Evidence>[];
      for (final asset in assets) {
        final created = asset.createDateTime.toUtc();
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
        // Pre-warm thumbnail cache for the newest 18 photos
        if (out.length < 18 && !_thumbCache.containsKey(asset.id)) {
          final bytes = await asset.thumbnailDataWithSize(const ThumbnailSize(240, 240), quality: 78);
          if (bytes != null) _thumbCache[asset.id] = bytes;
        }
        out.add(Evidence(
          id: 'media-${asset.id}',
          type: isScreenshot ? SourceType.screenshot : SourceType.photo,
          tStart: created,
          tEnd: created,
          geo: hasGeo ? GeoPoint(latLng.latitude, latLng.longitude) : null,
          placeName: placeName,
          text: isScreenshot ? 'Screenshot ($title)' : (placeName != null ? 'Photo at $placeName' : 'Camera Photo'),
          source: isScreenshot ? 'screenshot' : 'photo',
          provenance: Provenance(
            origin: 'MediaStore',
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
            ? 'No photos found in your gallery.'
            : 'Synced $photoCount photo${photoCount == 1 ? '' : 's'} & $shotCount screenshot${shotCount == 1 ? '' : 's'} into your Story.',
      );
    } catch (e) {
      return PhotoImportResult(
        permissionDenied: false,
        items: const [],
        message: 'Could not read gallery photos right now.',
      );
    }
  }
}
