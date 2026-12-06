import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';

class SignalPermissionStatus {
  final bool calendar;
  final bool mic;
  final bool location;
  final bool backgroundLocation;
  final bool usage;
  final bool notifications;
  final bool allFiles;
  final bool sms;
  final bool audio;
  const SignalPermissionStatus({
    this.calendar = false,
    this.mic = false,
    this.location = false,
    this.backgroundLocation = false,
    this.usage = false,
    this.notifications = false,
    this.allFiles = false,
    this.sms = false,
    this.audio = false,
  });
}

class BackgroundCaptureState {
  final bool bgLocation;
  final bool bgPhotos;
  final bool bgOcr;
  final bool paused;
  final bool serviceRunning;
  final bool newPhotosDetected;
  const BackgroundCaptureState({
    this.bgLocation = false,
    this.bgPhotos = false,
    this.bgOcr = true,
    this.paused = false,
    this.serviceRunning = false,
    this.newPhotosDetected = false,
  });

  bool get anyCaptureEnabled => bgLocation || bgPhotos;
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

class PhotoVisionResult {
  final String ocrText;
  final List<String> labels;
  const PhotoVisionResult({this.ocrText = '', this.labels = const []});

  bool get hasInsight => ocrText.isNotEmpty || labels.isNotEmpty;

  String toHumanCaption({required bool isScreenshot, String? placeName}) {
    final parts = <String>[];
    if (ocrText.isNotEmpty) {
      final snippet = ocrText.length > 96 ? '${ocrText.substring(0, 96)}…' : ocrText;
      parts.add('Reads: "$snippet"');
    }
    if (labels.isNotEmpty) {
      parts.add('Scene: ${labels.take(3).join(', ')}');
    }
    if (parts.isNotEmpty) {
      final base = parts.join(' · ');
      return placeName != null ? '$base ($placeName)' : base;
    }
    if (isScreenshot) return 'Screenshot captured';
    return placeName != null ? 'Photo at $placeName' : 'Camera Photo';
  }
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
        backgroundLocation: m['backgroundLocation'] == true,
        usage: m['usage'] == true,
        notifications: m['notifications'] == true,
        allFiles: m['allFiles'] == true,
        sms: m['sms'] == true,
        audio: m['audio'] == true,
      );
    } catch (_) {
      return const SignalPermissionStatus();
    }
  }

  Future<List<Evidence>> importCalendar({int daysBack = 1, int daysForward = 1}) async {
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

  Future<Evidence?> captureLocationCheckIn({String? customNote, bool preferFresh = true}) async {
    try {
      final ok = await requestPermissions([
        'android.permission.ACCESS_FINE_LOCATION',
        'android.permission.ACCESS_COARSE_LOCATION',
      ]);
      if (!ok) return null;
      final m = await _ch.invokeMapMethod<String, dynamic>('getLocation', {'preferFresh': preferFresh});
      if (m == null) return null;
      final lat = (m['lat'] as num).toDouble();
      final lon = (m['lon'] as num).toDouble();
      final fixMs = (m['timeMs'] as num?)?.toInt();
      final now = DateTime.now().toUtc();
      final fixTime = fixMs != null
          ? DateTime.fromMillisecondsSinceEpoch(fixMs, isUtc: true)
          : now;
      // Use current time for active check-in unless fix is reasonably recent
      final stamp = now.difference(fixTime).inMinutes.abs() <= 5 ? fixTime : now;
      final place = (m['placeName'] as String?)?.trim();
      final id = 'loc-${stamp.millisecondsSinceEpoch}';
      final label = (place != null && place.isNotEmpty) ? place : 'Current Spot';
      return Evidence(
        id: id,
        type: SourceType.location,
        tStart: stamp,
        tEnd: stamp,
        geo: GeoPoint(lat, lon),
        speedMps: 0.0,
        placeName: label,
        text: customNote?.trim().isNotEmpty == true ? customNote!.trim() : 'Visited $label',
        source: 'gps',
        provenance: Provenance(origin: 'LocationManager', ref: id, clock: ClockKind.utc),
        synthetic: false,
      );
    } catch (_) {
      return null;
    }
  }

  /// Requests Android "Allow all the time" background location permission so
  /// Smriti maintains an automatic Google-Maps-style timeline even while closed.
  Future<bool> requestBackgroundLocation() async {
    try {
      return await _ch.invokeMethod<bool>('requestBackgroundLocation') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startBackgroundTracking() async {
    try {
      return await _ch.invokeMethod<bool>('startBackgroundTracking') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAppSettings() async {
    try {
      await _ch.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  Future<List<Evidence>> drainBackgroundVisits() async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>('drainBackgroundVisits');
      if (raw == null || raw.isEmpty) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final lat = (m['lat'] as num).toDouble();
        final lon = (m['lon'] as num).toDouble();
        final ms = (m['timeMs'] as num).toInt();
        final t = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
        final place = (m['placeName'] as String?)?.trim();
        final label = (place != null && place.isNotEmpty) ? place : 'Recorded Stop';
        final id = (m['id'] as String?)?.isNotEmpty == true ? m['id'] as String : 'bg-loc-$ms';
        out.add(Evidence(
          id: id,
          type: SourceType.location,
          tStart: t,
          tEnd: t,
          geo: GeoPoint(lat, lon),
          speedMps: (m['speed'] as num?)?.toDouble() ?? 0.0,
          placeName: label,
          text: 'Visited $label',
          source: 'bg_gps',
          provenance: Provenance(origin: 'AlwaysOnTimeline', ref: id, clock: ClockKind.utc),
          synthetic: false,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<String?> reverseGeocode(double lat, double lon) async {
    try {
      return await _ch.invokeMethod<String>('reverseGeocode', {'lat': lat, 'lon': lon});
    } catch (_) {
      return null;
    }
  }

  /// Runs 100% on-device Google ML Kit OCR + Visual Scene Labeling on a photo/screenshot.
  Future<PhotoVisionResult> analyzePhoto(String mediaPath) async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('analyzePhoto', {'mediaPath': mediaPath});
      if (m == null) return const PhotoVisionResult();
      final ocr = (m['ocrText'] as String?)?.trim() ?? '';
      final rawLabels = (m['labels'] as List?) ?? const [];
      final labels = rawLabels.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
      return PhotoVisionResult(ocrText: ocr, labels: labels);
    } catch (_) {
      return const PhotoVisionResult();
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
        final secs = (m['seconds'] as num?)?.toInt() ?? 0;
        final mins = (m['minutes'] as num?)?.toInt() ?? 0;
        final durLabel = mins >= 1 ? '$mins min' : '${secs > 0 ? secs : 15}s';
        final t0 = DateTime.fromMillisecondsSinceEpoch((m['startMs'] as num).toInt(), isUtc: true);
        final t1 = DateTime.fromMillisecondsSinceEpoch((m['endMs'] as num).toInt(), isUtc: true);
        out.add(Evidence(
          id: id,
          type: SourceType.appActivity,
          tStart: t0,
          tEnd: t1,
          text: 'Opened $appName ($durLabel)',
          source: 'usage_stats',
          provenance: Provenance(origin: 'UsageEvents', ref: id, clock: ClockKind.utc),
          synthetic: false,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> hasAllFilesAccess() async {
    try {
      return await _ch.invokeMethod<bool>('hasAllFilesAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAllFilesAccessSettings() async {
    try {
      await _ch.invokeMethod<void>('openAllFilesAccessSettings');
    } catch (_) {}
  }

  /// Auto-scans recent PDFs, PPTs, PPTXs, DOCXs, XLSXs & TXTs from WhatsApp,
  /// Downloads, Documents & File Manager (last 7 days).
  Future<List<Evidence>> importRecentDocuments({int hoursBack = 168}) async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>('importRecentDocuments', {'hoursBack': hoursBack});
      if (raw == null) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String;
        final name = (m['name'] as String? ?? 'Document').trim();
        final ext = (m['ext'] as String? ?? 'DOC').trim();
        final folder = (m['sourceFolder'] as String? ?? '').trim();
        final t = DateTime.fromMillisecondsSinceEpoch((m['timeMs'] as num).toInt(), isUtc: true);
        final uri = m['uri'] as String?;
        final label = folder.isNotEmpty && folder != 'Files'
            ? '$ext ($folder): $name'
            : '$ext: $name';
        out.add(Evidence(
          id: id,
          type: SourceType.document,
          tStart: t,
          tEnd: t,
          text: label,
          source: folder.toLowerCase().contains('whatsapp') ? 'whatsapp_docs' : 'device_docs',
          provenance: Provenance(origin: 'DeviceDocuments', ref: id, clock: ClockKind.utc),
          synthetic: false,
          mediaPath: uri,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Auto-scans recent phone voice recordings (WhatsApp Voice Notes .opus, OnePlus Recorder,
  /// Telegram Voice & MediaStore.Audio) from the last 7 days.
  Future<List<Evidence>> importRecentVoiceNotes({int hoursBack = 168}) async {
    try {
      await requestPermissions(['android.permission.READ_MEDIA_AUDIO']);
      final raw = await _ch.invokeListMethod<dynamic>('importRecentVoiceNotes', {'hoursBack': hoursBack});
      if (raw == null) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String;
        final name = (m['name'] as String? ?? 'Voice Recording').trim();
        final sec = (m['durationSec'] as num?)?.toInt() ?? 5;
        final t = DateTime.fromMillisecondsSinceEpoch((m['timeMs'] as num).toInt(), isUtc: true);
        final uri = m['uri'] as String?;
        out.add(Evidence(
          id: id,
          type: SourceType.voiceNote,
          tStart: t,
          tEnd: t.add(Duration(seconds: sec)),
          text: '$name (${sec}s)',
          source: name.toLowerCase().contains('whatsapp') ? 'whatsapp_voice' : 'device_voice',
          provenance: Provenance(origin: 'DeviceVoiceNotes', ref: id, clock: ClockKind.utc),
          synthetic: false,
          mediaPath: uri,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Reads real personal SMS inbox & sent messages (last 72h, OTP/bank spam filtered).
  Future<List<Evidence>> importRecentSms({int hoursBack = 72}) async {
    try {
      final ok = await requestPermissions(['android.permission.READ_SMS']);
      if (!ok) return const [];
      final raw = await _ch.invokeListMethod<dynamic>('importRecentSms', {'hoursBack': hoursBack});
      if (raw == null || raw.isEmpty) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String;
        final txt = (m['text'] as String? ?? '').trim();
        if (txt.isEmpty) continue;
        final t = DateTime.fromMillisecondsSinceEpoch((m['timeMs'] as num).toInt(), isUtc: true);
        out.add(Evidence(
          id: id,
          type: SourceType.message,
          tStart: t,
          tEnd: t,
          text: txt,
          source: 'sms',
          provenance: Provenance(origin: 'AndroidSms', ref: id, clock: ClockKind.utc),
          synthetic: false,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> hasNotificationAccess() async {
    try {
      return await _ch.invokeMethod<bool>('hasNotificationAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNotificationSettings() async {
    try {
      await _ch.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  Future<List<Evidence>> drainCapturedMessages() async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>('drainCapturedMessages');
      if (raw == null || raw.isEmpty) return const [];
      final out = <Evidence>[];
      for (final item in raw) {
        final m = Map<String, dynamic>.from(item as Map);
        final id = m['id'] as String;
        final txt = (m['text'] as String? ?? '').trim();
        if (txt.isEmpty) continue;
        final t = DateTime.fromMillisecondsSinceEpoch((m['timeMs'] as num).toInt(), isUtc: true);
        out.add(Evidence(
          id: id,
          type: SourceType.message,
          tStart: t,
          tEnd: t,
          text: txt,
          source: 'notification_listener',
          provenance: Provenance(origin: 'NotificationListener', ref: id, clock: ClockKind.utc),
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

  Future<bool> sharePngBytes(Uint8List pngBytes, {required String title, required String caption}) async {
    try {
      return await _ch.invokeMethod<bool>('sharePngBytes', {
            'bytes': pngBytes,
            'title': title,
            'caption': caption,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openDocument(String path) async {
    try {
      return await _ch.invokeMethod<bool>('openDocument', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> pickJsonText() async {
    try {
      return await _ch.invokeMethod<String>('pickJsonText');
    } catch (_) {
      return null;
    }
  }

  Future<BackgroundCaptureState> configureBackgroundCapture({
    required bool bgLocation,
    required bool bgPhotos,
    required bool bgOcr,
    required bool paused,
  }) async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('configureBackgroundCapture', {
        'bgLocation': bgLocation,
        'bgPhotos': bgPhotos,
        'bgOcr': bgOcr,
        'paused': paused,
      });
      if (m != null) return _parseBgState(m);
    } catch (_) {}
    return BackgroundCaptureState(
      bgLocation: bgLocation,
      bgPhotos: bgPhotos,
      bgOcr: bgOcr,
      paused: paused,
      serviceRunning: (bgLocation || bgPhotos) && !paused,
    );
  }

  Future<BackgroundCaptureState> getBackgroundCaptureState() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('getBackgroundCaptureState');
      if (m != null) return _parseBgState(m);
    } catch (_) {}
    return const BackgroundCaptureState();
  }

  Future<void> clearNewPhotosFlag() async {
    try {
      await _ch.invokeMethod<void>('clearNewPhotosFlag');
    } catch (_) {}
  }

  BackgroundCaptureState _parseBgState(Map<String, dynamic> m) => BackgroundCaptureState(
        bgLocation: m['bgLocation'] == true,
        bgPhotos: m['bgPhotos'] == true,
        bgOcr: m['bgOcr'] == null ? true : m['bgOcr'] == true,
        paused: m['paused'] == true,
        serviceRunning: m['serviceRunning'] == true,
        newPhotosDetected: m['newPhotosDetected'] == true,
      );
}
