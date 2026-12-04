import 'package:lifecache_core/lifecache_core.dart';
import 'package:photo_manager/photo_manager.dart';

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

/// Reads local device photos (including iPhone JPEGs with EXIF dragged onto the
/// Android Emulator) via Android MediaStore (`photo_manager`).
/// Never uploads anything; sets `synthetic: false` and `provenance: MediaStore`.
class PhotoIngestor {
  Future<PhotoImportResult> importRecentPhotos({int limit = 60}) async {
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        return const PhotoImportResult(
          permissionDenied: true,
          items: [],
          message: 'Photo permission denied. LifeCache still works fully with the SYNTHETIC demo persona.',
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
          message: 'No photos found on device. Drag JPEG photos onto the emulator and try again.',
        );
      }

      final assets = await albums.first.getAssetListPaged(page: 0, size: limit);
      final out = <Evidence>[];
      for (final asset in assets) {
        final created = asset.createDateTime.toUtc();
        final latLng = await asset.latlngAsync();
        final hasGeo = latLng != null && (latLng.latitude != 0.0 || latLng.longitude != 0.0);
        final title = asset.title ?? 'IMG_${asset.id}.jpg';
        final isScreenshot = title.toLowerCase().contains('screenshot') ||
            (asset.relativePath?.toLowerCase().contains('screenshot') ?? false);
        out.add(Evidence(
          id: 'media-${asset.id}',
          type: isScreenshot ? SourceType.screenshot : SourceType.photo,
          tStart: created,
          tEnd: created,
          geo: hasGeo ? GeoPoint(latLng.latitude, latLng.longitude) : null,
          text: title,
          source: isScreenshot ? 'screenshot' : 'photo',
          provenance: Provenance(
            origin: 'MediaStore',
            ref: asset.id,
            clock: ClockKind.utc,
          ),
          synthetic: false,
        ));
      }

      return PhotoImportResult(
        permissionDenied: false,
        items: out,
        message: out.isEmpty
            ? 'No photos found in MediaStore.'
            : 'Imported ${out.length} real photo${out.length == 1 ? '' : 's'} '
                '(${out.where((e) => e.geo != null).length} geotagged) from MediaStore.',
      );
    } catch (e) {
      return PhotoImportResult(
        permissionDenied: false,
        items: const [],
        message: 'Could not read device photos: $e',
      );
    }
  }
}
