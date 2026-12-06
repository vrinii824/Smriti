import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';

class SignalPermissionStatus {
  final bool calendar;
  final bool mic;
  final bool location;
  final bool usage;
  const SignalPermissionStatus({
    this.calendar = false,
    this.mic = false,
    this.location = false,
    this.usage = false,
  });
}

class VoiceStopResult {
  final String? path;
  final int durationSec;
  final bool exists;
  const VoiceStopResult({this.path, this.durationSec = 0, this.exists = false});
}

class PickedDocResult {
  final String name;
  final String path;
  final String mime;
  const PickedDocResult({required this.name, required this.path, required this.mime});
}

class SignalBridge {
  static const _ch = MethodChannel('com.lifecache/signals');

  void setNativeEventHandlers({
    void Function()? onPlaybackComplete,
    void Function()? onSharedItemReady,
  }) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onPlaybackComplete') onPlaybackComplete?.call();
      if (call.method == 'onSharedItemReady') onSharedItemReady?.call();
    });
  }

  void setPlaybackCompleteHandler(void Function() onComplete) {
    setNativeEventHandlers(onPlaybackComplete: onComplete);
  }

  Future<bool> clearLocalMedia() async {
    try {
      return await _ch.invokeMethod<bool>('clearLocalMedia') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions(List<String> permissions) async {
    try {
      final res = await _ch.invokeMethod<bool>('requestPermissions', {'permissions': permissions});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<SignalPermissionStatus> permissionStatus() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('permissionStatus');
      if (m == null) return const SignalPermissionStatus();
      return SignalPermissionStatus(
        calendar: m['calendar'] == true,
        mic: m['mic'] == true,
        location: m['location'] == true,
        usage: m['usage'] == true,
      );
    } catch (_) {
      return const SignalPermissionStatus();
    }
  }

  Future<List<Evidence>> importCalendar({int daysBack = 14, int daysForward = 3}) async {
    try {
      final ok = await requestPermissions(['android.permission.READ_CALENDAR']);
      if (!ok) return const [];
      final raw = await _ch.invokeListMethod<dynamic>('importCalendar', {
        'daysBack': daysBack,
        'daysForward': daysForward,
      });
      if (raw == null) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String? ?? 'cal-${DateTime.now().millisecondsSinceEpoch}';
        final title = (m['title'] as String? ?? '').trim();
        if (title.isEmpty) continue;
        final t0 = DateTime.fromMillisecondsSinceEpoch((m['startMs'] as num).toInt(), isUtc: true);
        final t1 = DateTime.fromMillisecondsSinceEpoch((m['endMs'] as num).toInt(), isUtc: true);
        out.add(Evidence(
          id: id,
          type: SourceType.calendar,
          tStart: t0,
          tEnd: t1,
          placeName: m['location'] as String?,
          text: title,
          source: 'calendar',
          provenance: Provenance(origin: 'CalendarContract', ref: id, clock: ClockKind.utc),
          synthetic: false,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<Evidence?> captureLocationCheckIn({String? customNote}) async {
    try {
      final ok = await requestPermissions([
        'android.permission.ACCESS_FINE_LOCATION',
        'android.permission.ACCESS_COARSE_LOCATION',
      ]);
      if (!ok) return null;
      final m = await _ch.invokeMapMethod<String, dynamic>('getLocation');
      if (m == null) return null;
      final lat = (m['lat'] as num).toDouble();
      final lon = (m['lon'] as num).toDouble();
      final now = DateTime.now().toUtc();
      final place = (m['placeName'] as String?)?.trim();
      final id = 'loc-${now.millisecondsSinceEpoch}';
      final label = (place != null && place.isNotEmpty) ? place : 'Current Spot';
      return Evidence(
        id: id,
        type: SourceType.location,
        tStart: now,
        tEnd: now,
        geo: GeoPoint(lat, lon),
        speedMps: 0.0,
        placeName: label,
        text: customNote?.trim().isNotEmpty == true ? customNote!.trim() : 'Checked in at $label',
        source: 'gps',
        provenance: Provenance(origin: 'LocationManager', ref: id, clock: ClockKind.utc),
        synthetic: false,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> reverseGeocode(double lat, double lon) async {
    try {
      return await _ch.invokeMethod<String>('reverseGeocode', {'lat': lat, 'lon': lon});
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasUsageAccess() async {
    try {
      return await _ch.invokeMethod<bool>('hasUsageAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openUsageSettings() async {
    try {
      await _ch.invokeMethod<void>('openUsageSettings');
    } catch (_) {}
  }

  Future<List<Evidence>> importAppUsage({int hoursBack = 24}) async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>('importAppUsage', {'hoursBack': hoursBack});
      if (raw == null) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String;
        final appName = m['appName'] as String? ?? 'App';
        final mins = (m['minutes'] as num?)?.toInt() ?? 1;
        final t0 = DateTime.fromMillisecondsSinceEpoch((m['startMs'] as num).toInt(), isUtc: true);
        final t1 = DateTime.fromMillisecondsSinceEpoch((m['endMs'] as num).toInt(), isUtc: true);
        out.add(Evidence(
          id: id,
          type: SourceType.appActivity,
          tStart: t0,
          tEnd: t1,
          text: 'Used $appName ($mins min)',
          source: 'usage_stats',
          provenance: Provenance(origin: 'UsageStats', ref: id, clock: ClockKind.utc),
          synthetic: false,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<String?> startVoiceRecording() async {
    try {
      final ok = await requestPermissions(['android.permission.RECORD_AUDIO']);
      if (!ok) return null;
      return await _ch.invokeMethod<String>('startVoice');
    } catch (_) {
      return null;
    }
  }

  Future<VoiceStopResult> stopVoiceRecording() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('stopVoice');
      if (m == null) return const VoiceStopResult();
      return VoiceStopResult(
        path: m['path'] as String?,
        durationSec: (m['durationSec'] as num?)?.toInt() ?? 0,
        exists: m['exists'] == true,
      );
    } catch (_) {
      return const VoiceStopResult();
    }
  }

  Future<bool> playVoice(String path) async {
    try {
      return await _ch.invokeMethod<bool>('playVoice', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _ch.invokeMethod<void>('stopPlayback');
    } catch (_) {}
  }

  Future<PickedDocResult?> pickDocument() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('pickDocument');
      if (m == null) return null;
      return PickedDocResult(
        name: m['name'] as String? ?? 'Document',
        path: m['path'] as String? ?? '',
        mime: m['mime'] as String? ?? 'application/octet-stream',
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<Evidence>> drainSharedItems() async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>('drainSharedItems');
      if (raw == null || raw.isEmpty) return const [];
      final now = DateTime.now().toUtc();
      final out = <Evidence>[];
      var i = 0;
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final kind = m['kind'] as String? ?? 'text';
        final txt = (m['text'] as String? ?? 'Shared moment').trim();
        final path = m['path'] as String?;
        final id = 'share-${now.millisecondsSinceEpoch}-${i++}';
        final type = kind == 'image'
            ? SourceType.photo
            : (kind == 'document' ? SourceType.document : SourceType.message);
        out.add(Evidence(
          id: id,
          type: type,
          tStart: now,
          tEnd: now,
          text: txt,
          source: 'share_intent',
          provenance: Provenance(origin: 'ShareIntent', ref: id, clock: ClockKind.utc),
          synthetic: false,
          mediaPath: path,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> shareText(String title, String body) async {
    try {
      await _ch.invokeMethod<void>('shareText', {'title': title, 'body': body});
    } catch (_) {}
  }
}
