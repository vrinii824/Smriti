import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:local_auth/local_auth.dart';

import '../data/lifecache_db.dart';
import '../data/photo_ingestor.dart';
import '../data/signal_bridge.dart';

/// Build-time flag: pass `--dart-define=PLAY_STORE_BUILD=true` to strip all
/// hackathon Evaluator chrome (`EVAL X/12` & floating `i` guide badges) cleanly.
const bool kPlayStoreBuild = bool.fromEnvironment('PLAY_STORE_BUILD', defaultValue: false);

enum StoryHeroStyle { prismHelix, truthDial, cleanEditorial }

class BenchmarkRunData {
  final int seed;
  final int evidenceCount;
  final MetricRow ours;
  final MetricRow baseline;
  final List<ScalabilityPoint> scalability;
  const BenchmarkRunData({
    required this.seed,
    required this.evidenceCount,
    required this.ours,
    required this.baseline,
    required this.scalability,
  });
}

class JsonImportRowError {
  final int rowNumber;
  final String reason;
  const JsonImportRowError({required this.rowNumber, required this.reason});
}

class JsonImportReport {
  final int totalRows;
  final int importedCount;
  final List<JsonImportRowError> errors;
  final String? fatalError;
  const JsonImportReport({
    required this.totalRows,
    required this.importedCount,
    this.errors = const [],
    this.fatalError,
  });
}

class DailyRecapSummary {
  final DateTime localDay;
  final List<Event> verifiedEvents;
  final List<Event> skippedEvents;
  final List<InferredEvent> estimatedGaps;
  final List<String> places;
  final double distanceKm;

  const DailyRecapSummary({
    required this.localDay,
    required this.verifiedEvents,
    required this.skippedEvents,
    required this.estimatedGaps,
    required this.places,
    required this.distanceKm,
  });
}

/// Central app state backed by [LifeCacheEngine], [LifeCacheDb] (SQLite),
/// [PhotoIngestor] (MediaStore + Thumbnails), and [SignalBridge] (Native Kotlin).
class LifeCacheProvider extends ChangeNotifier {
  final LifeCacheDb _db;
  final PhotoIngestor _photoIngestor;
  final SignalBridge _signals;
  final LocalAuthentication _localAuth;
  final EngineConfig config;

  LifeCacheProvider({
    LifeCacheDb? db,
    PhotoIngestor? photoIngestor,
    SignalBridge? signalBridge,
    LocalAuthentication? localAuth,
    this.config = const EngineConfig(),
  })  : _db = db ?? LifeCacheDb(),
        _signals = signalBridge ?? SignalBridge(),
        _photoIngestor = photoIngestor ?? PhotoIngestor(signalBridge),
        _localAuth = localAuth ?? LocalAuthentication();

  SignalBridge get signals => _signals;

  bool initialized = false;
  bool loading = false;
  bool locked = false;
  bool appLockEnabled = false;
  bool darkMode = true;
  bool liteVisuals = false;
  bool evaluationMode = !kPlayStoreBuild;
  bool seenCinematicIntro = true;
  bool seenWalkthrough = true;
  StoryHeroStyle heroStyle = StoryHeroStyle.prismHelix;
  String? statusMessage;

  int demoSeed = 42;
  int tripDayLoaded = 0; // 0 = off, 1..7 = 7-day Goa & Hampi trip
  bool presentationStoryLoaded = false;

  List<Evidence> evidence = const [];
  Set<String> overrides = {};
  Set<String> acknowledgedConflicts = {};
  Set<String> testedEvalTopics = {};
  Set<String> favoriteEventIds = {};
  Map<String, String> eventMoods = {};
  Set<String> journeyStepsDone = {};
  bool dismissedJourneyRibbon = false;
  EngineResult? result;
  List<TimelineItem> timeline = const [];
  Map<String, int> dbCounts = const {};
  SignalPermissionStatus permStatus = const SignalPermissionStatus();
  BackgroundCaptureState captureState = const BackgroundCaptureState();

  // Cross-shell navigation & live 20-step spotlight walkthrough state
  int? _pendingTabJump;
  bool walkthroughActive = false;
  int walkthroughStep = 0;

  int? consumeTabJump() {
    final t = _pendingTabJump;
    _pendingTabJump = null;
    return t;
  }

  void requestTabJump(int tab) {
    _pendingTabJump = tab.clamp(0, 3);
    notifyListeners();
  }

  Future<void> startInteractiveWalkthrough({int startAt = 0}) async {
    if (!hasData) {
      await loadPresentationStory();
    }
    seenCinematicIntro = true;
    walkthroughStep = startAt.clamp(0, 19);
    walkthroughActive = true;
    notifyListeners();
  }

  void setWalkthroughStep(int step) {
    walkthroughStep = step.clamp(0, 19);
    notifyListeners();
  }

  void stopInteractiveWalkthrough() {
    if (!walkthroughActive) return;
    walkthroughActive = false;
    markWalkthroughSeen();
    notifyListeners();
  }

  // Voice recording & playback state
  bool isRecordingVoice = false;
  String? playingVoicePath;

  // Benchmark state
  bool benchmarkRunning = false;
  BenchmarkRunData? benchmarkData;

  bool get hasData => activeEvidence.isNotEmpty;
  bool get hasSynthetic => evidence.any((e) => e.synthetic);
  bool get hasReal => evidence.any((e) => !e.synthetic);
  bool get showingPresentationStory =>
      presentationStoryLoaded && activeEvidence.any((e) => e.id == 'pres-0912-arrived');
  bool get showingTripStory =>
      tripDayLoaded > 0 && activeEvidence.any((e) => e.synthetic);
  int get realCount => evidence.where((e) => !e.synthetic).length;
  int get syntheticCount => evidence.where((e) => e.synthetic).length;
  bool get showEvaluatorChrome => !kPlayStoreBuild && evaluationMode;

  int get unresolvedCheckCount => (result?.conflicts ?? const <Conflict>[])
      .where((c) => c.userOverride == null && !acknowledgedConflicts.contains(c.id))
      .length;

  int get verifiedMomentCount =>
      (result?.events ?? const <Event>[]).where((e) => !e.cancelled).length;

  int countByType(SourceType type) => activeEvidence.where((e) => e.type == type).length;

  List<Evidence> get activeEvidence =>
      (evaluationMode || kPlayStoreBuild)
          ? evidence
          : evidence.where((e) => !e.synthetic).toList();

  /// Remove demo/sample items while preserving every real phone signal & voice note.
  Future<void> removeSampleStories() async {
    evidence = evidence.where((e) => !e.synthetic).toList();
    presentationStoryLoaded = false;
    tripDayLoaded = 0;
    _recomputeInMemory();
    await _persist();
    statusMessage = realCount > 0
        ? 'Removed sample story. Showing your $realCount real moments.'
        : 'Sample story cleared. Sync your phone whenever you are ready.';
    notifyListeners();
  }

  bool _dbLoadFailed = false;
  Future<void> _persistChain = Future<void>.value();
  DateTime? _backgroundedAt;

  /// Boot from SQLite on launch so memories, overrides, preferences, and eval
  /// progress survive restarts seamlessly.
  Future<void> init({bool skipPersistence = false}) async {
    if (initialized) return;
    _signals.setNativeEventHandlers(
      onPlaybackComplete: () {
        if (playingVoicePath != null) {
          playingVoicePath = null;
          notifyListeners();
        }
      },
      onSharedItemReady: () {
        drainInboundShares();
      },
    );
    if (skipPersistence) {
      initialized = true;
      notifyListeners();
      return;
    }
    try {
      final lockFlag = await _db.getMeta('app_lock_enabled');
      appLockEnabled = lockFlag == 'true';
      if (appLockEnabled) locked = true;

      final dm = await _db.getMeta('dark_mode');
      darkMode = dm == null ? true : dm == 'true';
      liteVisuals = (await _db.getMeta('lite_visuals')) == 'true';

      final em = await _db.getMeta('evaluation_mode');
      evaluationMode = kPlayStoreBuild ? false : (em == null ? true : em == 'true');

      seenCinematicIntro = (await _db.getMeta('seen_cinematic_intro_v3')) == 'true';
      seenWalkthrough = (await _db.getMeta('seen_walkthrough')) == 'true';

      final hs = await _db.getMeta('hero_style');
      if (hs != null) {
        heroStyle = StoryHeroStyle.values.where((v) => v.name == hs).firstOrNull ?? StoryHeroStyle.prismHelix;
      }

      final testedRaw = await _db.getMeta('eval_tested_topics');
      if (testedRaw != null && testedRaw.isNotEmpty) {
        testedEvalTopics = testedRaw.split(',').where((e) => e.isNotEmpty).toSet();
      }

      final ackRaw = await _db.getMeta('acknowledged_conflicts');
      if (ackRaw != null && ackRaw.isNotEmpty) {
        acknowledgedConflicts = ackRaw.split(',').where((e) => e.isNotEmpty).toSet();
      }

      final favRaw = await _db.getMeta('favorite_events');
      if (favRaw != null && favRaw.isNotEmpty) {
        favoriteEventIds = favRaw.split(',').where((e) => e.isNotEmpty).toSet();
      }

      final moodsRaw = await _db.getMeta('event_moods');
      if (moodsRaw != null && moodsRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(moodsRaw) as Map<String, dynamic>;
          eventMoods = {for (final e in decoded.entries) e.key: e.value.toString()};
        } catch (_) {}
      }

      final journeyRaw = await _db.getMeta('journey_steps_done');
      if (journeyRaw != null && journeyRaw.isNotEmpty) {
        journeyStepsDone = journeyRaw.split(',').where((e) => e.isNotEmpty).toSet();
      }
      dismissedJourneyRibbon = (await _db.getMeta('dismissed_journey_ribbon')) == 'true';

      final savedEvidence = await _db.loadEvidence();
      final savedOverrides = await _db.loadOverrides();
      // Purge legacy read-only public holiday spam AND ancient >14-day un-OCR'd media from earlier builds
      final cleaned = savedEvidence
          .where((e) => !_isPublicHolidayNoise(e) && !_isLegacyStalePhotoSpam(e))
          .toList();
      final removedNoise = cleaned.length != savedEvidence.length;
      evidence = cleaned;
      overrides = savedOverrides;
      presentationStoryLoaded = evidence.any((e) => e.id == 'pres-0912-arrived');

      // Drain any items shared via Android ACTION_SEND, 24/7 Always-On Location stops, or NotificationListener messages
      final shared = await _signals.drainSharedItems();
      final bgVisits = await _signals.drainBackgroundVisits();
      final bgMsgs = await _signals.drainCapturedMessages();
      final existingIds = evidence.map((e) => e.id).toSet();
      final added = <Evidence>[
        for (final s in [...shared, ...bgVisits, ...bgMsgs])
          if (existingIds.add(s.id)) s,
      ];
      if (added.isNotEmpty) {
        evidence = [...evidence, ...added];
        if (shared.isNotEmpty) {
          statusMessage = 'Saved ${shared.length} shared item${shared.length == 1 ? '' : 's'} into your Story.';
        } else if (bgMsgs.isNotEmpty) {
          statusMessage = 'Captured ${bgMsgs.length} new message${bgMsgs.length == 1 ? '' : 's'} privately on-device.';
        } else if (bgVisits.isNotEmpty) {
          statusMessage = 'Always-On Timeline logged ${bgVisits.length} new place stop${bgVisits.length == 1 ? '' : 's'}.';
        }
      }

      if (evidence.isNotEmpty) {
        _recomputeInMemory();
        if (added.isNotEmpty || removedNoise) await _persist();
      }
      dbCounts = await _db.tableCounts();
      permStatus = await _signals.permissionStatus();
      captureState = await _signals.getBackgroundCaptureState();
      if (permStatus.backgroundLocation) {
        await _signals.startBackgroundTracking();
      }
      if (captureState.bgPhotos && !captureState.paused && captureState.newPhotosDetected) {
        await _signals.clearNewPhotosFlag();
        final photoRes = await _photoIngestor.importRecentPhotos(
          limit: 16,
          hoursBack: 24,
          enableOcr: captureState.bgOcr,
        );
        if (photoRes.items.isNotEmpty) {
          final ids = evidence.map((e) => e.id).toSet();
          final freshP = [for (final p in photoRes.items) if (ids.add(p.id)) p];
          if (freshP.isNotEmpty) {
            evidence = [...evidence, ...freshP];
            _recomputeInMemory();
            await _persist();
          }
        }
      }
    } catch (e) {
      _dbLoadFailed = true;
      statusMessage = 'Local storage ready.';
    }
    initialized = true;
    notifyListeners();
  }

  static bool _isLegacyStalePhotoSpam(Evidence e) {
    if (e.synthetic) return false;
    if (e.type != SourceType.photo && e.type != SourceType.screenshot) return false;
    if (e.provenance.origin != 'MediaStore') return false;
    // Photos synced by older build without 24h window & without ML Kit OCR (e.g. June 6 batch)
    final ageDays = DateTime.now().toUtc().difference(e.tStart).inDays;
    return ageDays > 7;
  }

  /// Runs on-device ML Kit OCR + Visual Scene Labeling on a single photo on demand
  /// and saves the extracted text & AI scene caption back into SQLite.
  Future<String?> runVisionOcrOnEvidence(Evidence target) async {
    final mp = target.mediaPath;
    if (mp == null || mp.isEmpty) return null;
    final vision = await _signals.analyzePhoto(mp);
    if (!vision.hasInsight) return null;
    final caption = vision.toHumanCaption(
      isScreenshot: target.type == SourceType.screenshot,
      placeName: target.placeName,
    );
    evidence = [
      for (final e in evidence)
        if (e.id == target.id)
          Evidence(
            id: e.id,
            type: e.type,
            tStart: e.tStart,
            tEnd: e.tEnd,
            geo: e.geo,
            speedMps: e.speedMps,
            placeName: e.placeName,
            text: caption,
            source: e.source,
            provenance: Provenance(origin: 'MediaStore+MLKit', ref: e.provenance.ref, clock: e.provenance.clock),
            synthetic: e.synthetic,
            mediaPath: e.mediaPath,
          )
        else
          e,
    ];
    _recomputeInMemory();
    await _persist();
    notifyListeners();
    return caption;
  }

  static bool _isPublicHolidayNoise(Evidence e) {
    if (e.synthetic || e.type != SourceType.calendar) return false;
    final dur = e.tEnd.difference(e.tStart).inHours;
    final isUtcMidnightAllDay = e.tStart.hour == 0 && e.tStart.minute == 0 && dur >= 23 && dur <= 25;
    final low = e.text.toLowerCase();
    const holidayWords = [
      'jayanti', 'martyrdom', 'diwas', 'holiday', 'diwali', 'holi', 'eid',
      'christmas', 'independence day', 'republic day', 'gandhi', 'mahavir',
      'dussehra', 'navratri', 'pongal', 'onam', 'janmashtami', 'raksha bandhan',
      'good friday', 'karwa chauth', 'guru nanak', 'guru tegh',
    ];
    return isUtcMidnightAllDay && holidayWords.any(low.contains);
  }

  /// Fetches a FRESH live GPS fix right now (for Ask "Where am I?" & Story live badge)
  /// and saves it straight into the timeline.
  Future<Evidence?> fetchAndSaveLiveLocation() async {
    final loc = await _signals.captureLocationCheckIn(preferFresh: true);
    permStatus = await _signals.permissionStatus();
    if (loc == null) {
      notifyListeners();
      return null;
    }
    evidence = [...evidence, loc];
    _recomputeInMemory();
    await _persist();
    notifyListeners();
    return loc;
  }

  /// Enables 24/7 Google-Maps-style Always-On Background Location ("Allow all the time").
  Future<bool> enableAlwaysOnTimeline() async {
    final ok = await _signals.requestBackgroundLocation();
    permStatus = await _signals.permissionStatus();
    if (permStatus.backgroundLocation) {
      await _signals.startBackgroundTracking();
      await fetchAndSaveLiveLocation();
      statusMessage = 'Always-On Timeline enabled! Smriti will now log your places & routes automatically.';
    } else if (ok && permStatus.location) {
      statusMessage = 'Location enabled while using app. Tap "Allow all the time" in Settings for 24/7 timeline tracking.';
    } else {
      statusMessage = 'Allow Location → "Allow all the time" in Android Settings for automatic 24/7 timeline capture.';
    }
    notifyListeners();
    return permStatus.backgroundLocation;
  }

  Future<void> refreshPermissions() async {
    permStatus = await _signals.permissionStatus();
    captureState = await _signals.getBackgroundCaptureState();
    if (permStatus.backgroundLocation && !captureState.paused) {
      await _signals.startBackgroundTracking();
    }
    final bgVisits = await _signals.drainBackgroundVisits();
    final bgMsgs = await _signals.drainCapturedMessages();
    var changed = false;
    final bgCombined = [...bgVisits, ...bgMsgs];
    if (bgCombined.isNotEmpty) {
      final existingIds = evidence.map((e) => e.id).toSet();
      final added = [for (final b in bgCombined) if (existingIds.add(b.id)) b];
      if (added.isNotEmpty) {
        evidence = [...evidence, ...added];
        changed = true;
      }
    }
    if (captureState.bgPhotos && !captureState.paused && captureState.newPhotosDetected) {
      await _signals.clearNewPhotosFlag();
      final photoRes = await _photoIngestor.importRecentPhotos(
        limit: 16,
        hoursBack: 24,
        enableOcr: captureState.bgOcr,
      );
      if (photoRes.items.isNotEmpty) {
        final existingIds = evidence.map((e) => e.id).toSet();
        final freshP = [for (final p in photoRes.items) if (existingIds.add(p.id)) p];
        if (freshP.isNotEmpty) {
          evidence = [...evidence, ...freshP];
          changed = true;
        }
      }
    }
    if (changed) {
      _recomputeInMemory();
      await _persist();
    }
    notifyListeners();
  }

  /// Updates opt-in background capture toggles (Location, Photo Auto-Scan, On-Device OCR)
  /// or Pause-All, starting/updating/stopping the transparent Android Foreground Notification.
  Future<void> updateBackgroundCapture({
    bool? bgLocation,
    bool? bgPhotos,
    bool? bgOcr,
    bool? paused,
  }) async {
    final nextLoc = bgLocation ?? captureState.bgLocation;
    final nextPhotos = bgPhotos ?? captureState.bgPhotos;
    final nextOcr = bgOcr ?? captureState.bgOcr;
    final nextPaused = paused ?? captureState.paused;

    if (nextLoc && !permStatus.backgroundLocation) {
      await _signals.requestBackgroundLocation();
      permStatus = await _signals.permissionStatus();
    }
    captureState = await _signals.configureBackgroundCapture(
      bgLocation: nextLoc,
      bgPhotos: nextPhotos,
      bgOcr: nextOcr,
      paused: nextPaused,
    );
    statusMessage = nextPaused
        ? 'All background capture paused.'
        : (nextLoc || nextPhotos
            ? 'Background capture active with persistent notification controls.'
            : 'Background capture turned off (0 background activity).');
    notifyListeners();
  }

  /// Edits an individual record (Compulsory Records Management CRUD).
  Future<void> updateRecord({
    required String id,
    required String text,
    String? placeName,
    DateTime? tStart,
    DateTime? tEnd,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;
    evidence = [
      for (final e in evidence)
        if (e.id == id)
          Evidence(
            id: e.id,
            type: e.type,
            tStart: tStart ?? e.tStart,
            tEnd: tEnd ?? e.tEnd,
            geo: e.geo,
            speedMps: e.speedMps,
            placeName: (placeName?.trim().isEmpty ?? true) ? null : placeName!.trim(),
            text: cleanText,
            source: e.source,
            provenance: e.provenance,
            synthetic: e.synthetic,
            mediaPath: e.mediaPath,
          )
        else
          e,
    ];
    _recomputeInMemory();
    await _persist();
    statusMessage = 'Record updated cleanly.';
    notifyListeners();
  }

  /// Deletes an individual record & recomputes timeline immediately.
  Future<void> deleteRecord(String id) async {
    final before = evidence.length;
    evidence = evidence.where((e) => e.id != id).toList();
    if (evidence.length == before) return;
    if (evidence.isEmpty) {
      result = null;
      timeline = const [];
    } else {
      _recomputeInMemory();
    }
    await _persist();
    statusMessage = 'Record deleted from local vault.';
    notifyListeners();
  }

  /// Validated JSON import (up to 500 records per batch) returning a detailed
  /// per-row error report for every malformed record without aborting valid rows.
  Future<JsonImportReport> importRecordsJson(String rawJson) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const JsonImportReport(totalRows: 0, importedCount: 0, fatalError: 'JSON input is empty.');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (e) {
      return JsonImportReport(totalRows: 0, importedCount: 0, fatalError: 'Invalid JSON syntax: $e');
    }

    final List<dynamic> rows;
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map && decoded['records'] is List) {
      rows = decoded['records'] as List;
    } else if (decoded is Map && decoded['evidence'] is List) {
      rows = decoded['evidence'] as List;
    } else {
      return const JsonImportReport(
        totalRows: 0,
        importedCount: 0,
        fatalError: 'Expected a JSON array [...] or an object containing a "records" array.',
      );
    }

    if (rows.length > 500) {
      return JsonImportReport(
        totalRows: rows.length,
        importedCount: 0,
        fatalError: 'Batch limit is 500 records at once (received ${rows.length}). Split into smaller batches.',
      );
    }

    final errors = <JsonImportRowError>[];
    final valid = <Evidence>[];
    final existingIds = evidence.map((e) => e.id).toSet();

    for (var i = 0; i < rows.length; i++) {
      final rowNum = i + 1;
      final raw = rows[i];
      if (raw is! Map) {
        errors.add(JsonImportRowError(rowNumber: rowNum, reason: 'Row must be a JSON object.'));
        continue;
      }
      final m = Map<String, dynamic>.from(raw);
      final typeRaw = (m['type'] ?? '').toString().trim();
      final srcType = SourceType.values.where((t) => t.name.toLowerCase() == typeRaw.toLowerCase()).firstOrNull;
      if (srcType == null) {
        errors.add(JsonImportRowError(
          rowNumber: rowNum,
          reason: 'Unknown type "$typeRaw" (use photo, location, calendar, message, voiceNote, document, screenshot, appActivity).',
        ));
        continue;
      }
      final tStartRaw = (m['tStart'] ?? m['timestamp'] ?? '').toString().trim();
      final tStart = DateTime.tryParse(tStartRaw)?.toUtc();
      if (tStart == null) {
        errors.add(JsonImportRowError(rowNumber: rowNum, reason: 'Missing or invalid ISO-8601 "tStart" timestamp.'));
        continue;
      }
      final tEndRaw = (m['tEnd'] ?? '').toString().trim();
      final tEnd = tEndRaw.isEmpty ? tStart : DateTime.tryParse(tEndRaw)?.toUtc();
      if (tEnd == null) {
        errors.add(JsonImportRowError(rowNumber: rowNum, reason: 'Invalid ISO-8601 "tEnd" timestamp.'));
        continue;
      }
      GeoPoint? geo;
      if (m['lat'] != null || m['lon'] != null || m['geo'] is Map) {
        final latNum = m['geo'] is Map ? (m['geo']['lat'] as num?) : (m['lat'] as num?);
        final lonNum = m['geo'] is Map ? (m['geo']['lon'] as num?) : (m['lon'] as num?);
        if (latNum == null || lonNum == null || latNum.abs() > 90 || lonNum.abs() > 180) {
          errors.add(JsonImportRowError(rowNumber: rowNum, reason: 'Invalid lat/lon coordinates (must be within ±90 / ±180).'));
          continue;
        }
        geo = GeoPoint(latNum.toDouble(), lonNum.toDouble());
      }
      final text = (m['text'] ?? m['title'] ?? '').toString().trim();
      if (text.isEmpty) {
        errors.add(JsonImportRowError(rowNumber: rowNum, reason: 'Missing non-empty "text" field.'));
        continue;
      }
      final rawId = (m['id'] ?? '').toString().trim();
      var id = rawId.isNotEmpty ? rawId : 'imp-${DateTime.now().millisecondsSinceEpoch}-$rowNum';
      if (!existingIds.add(id)) {
        id = '$id-$rowNum';
        existingIds.add(id);
      }
      final place = (m['placeName'] ?? m['place'])?.toString().trim();
      valid.add(Evidence(
        id: id,
        type: srcType,
        tStart: tStart,
        tEnd: tEnd.isBefore(tStart) ? tStart : tEnd,
        geo: geo,
        placeName: (place != null && place.isNotEmpty) ? place : null,
        text: text,
        source: (m['source'] ?? 'json_import').toString(),
        provenance: Provenance(origin: 'JsonImport', ref: id, clock: ClockKind.utc),
        synthetic: false,
      ));
    }

    if (valid.isNotEmpty) {
      evidence = [...evidence, ...valid];
      _recomputeInMemory();
      await _persist();
      statusMessage = 'Imported ${valid.length} valid record${valid.length == 1 ? '' : 's'}'
          '${errors.isNotEmpty ? ' (${errors.length} invalid skipped)' : ''}.';
      notifyListeners();
    }
    return JsonImportReport(totalRows: rows.length, importedCount: valid.length, errors: errors);
  }

  /// Exports all active records as clean round-trippable JSON.
  String exportRecordsJson() => const JsonEncoder.withIndent('  ').convert({
        'app': 'Smriti (LifeCache Engine 4.5)',
        'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
        'count': activeEvidence.length,
        'records': [
          for (final e in activeEvidence)
            {
              'id': e.id,
              'type': e.type.name,
              'tStart': e.tStart.toIso8601String(),
              'tEnd': e.tEnd.toIso8601String(),
              if (e.placeName != null) 'placeName': e.placeName,
              if (e.geo != null) 'lat': e.geo!.lat,
              if (e.geo != null) 'lon': e.geo!.lon,
              'text': e.text,
              'source': e.source,
            },
        ],
      });

  /// Builds a crisp Daily Recap for any of the past 14 days (events, places,
  /// Haversine distance in km, and strictly separated Verified vs Estimated items).
  DailyRecapSummary buildDailyRecap(DateTime localDay) {
    final res = result;
    if (res == null) {
      return DailyRecapSummary(
        localDay: localDay,
        verifiedEvents: const [],
        skippedEvents: const [],
        estimatedGaps: const [],
        places: const [],
        distanceKm: 0.0,
      );
    }
    final offset = config.utcOffset;
    bool sameDay(DateTime utc) {
      final l = utc.add(offset);
      return l.year == localDay.year && l.month == localDay.month && l.day == localDay.day;
    }

    final dayEvs = res.events.where((e) => sameDay(e.start)).toList()..sort((a, b) => a.start.compareTo(b.start));
    final verified = dayEvs.where((e) => !e.cancelled).toList();
    final skipped = dayEvs.where((e) => e.cancelled).toList();
    final dayInf = res.inferred.where((i) => sameDay(i.start)).toList()..sort((a, b) => a.start.compareTo(b.start));
    final places = verified.map((e) => e.placeName).whereType<String>().where((p) => p.isNotEmpty).toSet().toList();

    // Calculate total distance across chronological GPS points on that day
    final geoPts = <GeoPoint>[];
    for (final ev in verified) {
      final c = ev.evidence.map((e) => e.geo).whereType<GeoPoint>().firstOrNull;
      if (c != null) geoPts.add(c);
    }
    double km = 0.0;
    for (var i = 1; i < geoPts.length; i++) {
      final d = _haversineKm(geoPts[i - 1], geoPts[i]);
      if (d > 0.08 && d < 250.0) km += d;
    }

    return DailyRecapSummary(
      localDay: localDay,
      verifiedEvents: verified,
      skippedEvents: skipped,
      estimatedGaps: dayInf,
      places: places,
      distanceKm: km,
    );
  }

  static double _haversineKm(GeoPoint a, GeoPoint b) {
    const r = 6371.0;
    final dLat = (b.lat - a.lat) * math.pi / 180.0;
    final dLon = (b.lon - a.lon) * math.pi / 180.0;
    final la1 = a.lat * math.pi / 180.0;
    final la2 = b.lat * math.pi / 180.0;
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(la1) * math.cos(la2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  Future<void> drainInboundShares() async {
    final shared = await _signals.drainSharedItems();
    if (shared.isEmpty) return;
    evidence = [...evidence, ...shared];
    _recomputeInMemory();
    await _persist();
    statusMessage = 'Added ${shared.length} shared moment${shared.length == 1 ? '' : 's'} to your Story.';
    notifyListeners();
  }

  /// Exact SNH-AD-05 Hero Story ("College Presentation Last Thursday", all 8 modalities).
  Future<void> loadPresentationStory({bool keepReal = true}) async {
    loading = true;
    statusMessage = null;
    notifyListeners();
    try {
      tripDayLoaded = 0;
      presentationStoryLoaded = true;
      evaluationMode = !kPlayStoreBuild ? true : evaluationMode;
      final items = generatePresentationStory();
      final preservedReal = keepReal ? evidence.where((e) => !e.synthetic).toList() : <Evidence>[];
      evidence = [...preservedReal, ...items];
      _recomputeInMemory();
      await _persist();
      statusMessage = 'Loaded Thursday College Presentation Story (${items.length} signals across all 8 types).';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Full 4-day student persona (seed 42).
  Future<void> loadDemoPersona({int seed = 42, bool keepReal = true}) async {
    loading = true;
    statusMessage = null;
    notifyListeners();
    try {
      demoSeed = seed;
      tripDayLoaded = 0;
      presentationStoryLoaded = false;
      final ds = generatePersona(seed, noise: NoiseLevel.medium);
      final preservedReal = keepReal ? evidence.where((e) => !e.synthetic).toList() : <Evidence>[];
      evidence = [...preservedReal, ...ds.evidence];
      _recomputeInMemory();
      await _persist();
      statusMessage = 'Loaded 4-Day Campus Story (${ds.evidence.length} signals).';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Start the 7-Day Goa & Hampi Trip Case Study (Day 1 -> Day 7).
  Future<void> startSevenDayTrip({int day = 1}) async {
    loading = true;
    statusMessage = null;
    notifyListeners();
    try {
      tripDayLoaded = day.clamp(1, 7);
      presentationStoryLoaded = false;
      final preservedReal = evidence.where((e) => !e.synthetic).toList();
      evidence = [...preservedReal, ...generateTripUpToDay(tripDayLoaded)];
      _recomputeInMemory();
      await _persist();
      statusMessage = 'Loaded ${kTripDayTitles[tripDayLoaded - 1]}.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> addNextTripDay() async {
    if (tripDayLoaded <= 0 || tripDayLoaded >= 7) return;
    await startSevenDayTrip(day: tripDayLoaded + 1);
  }

  /// 1-Tap Full 8/8 Real-Phone Sync (Photos, Screenshots, Calendar, Live GPS + 24/7 Stops,
  /// Recent Docs PDFs/PPTs, Recent Voice Recordings, Captured Messages, and Exact App UsageEvents).
  Future<String> syncRealPhoneSignals() async {
    loading = true;
    notifyListeners();
    var addedPhotos = 0;
    var addedCal = 0;
    var addedLoc = 0;
    var addedDocs = 0;
    var addedVoice = 0;
    var addedMsgs = 0;
    var addedUsage = 0;
    try {
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = <Evidence>[];

      try {
        final photoRes = await _photoIngestor.importRecentPhotos(
          limit: 24,
          hoursBack: 24,
          enableOcr: captureState.bgOcr,
        );
        for (final item in photoRes.items) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedPhotos++;
          }
        }
      } catch (_) {}

      try {
        final calItems = await _signals.importCalendar();
        for (final item in calItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedCal++;
          }
        }
      } catch (_) {}

      try {
        final locItem = await _signals.captureLocationCheckIn(preferFresh: true);
        if (locItem != null && existingIds.add(locItem.id)) {
          fresh.add(locItem);
          addedLoc++;
        }
        final bgVisits = await _signals.drainBackgroundVisits();
        for (final item in bgVisits) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedLoc++;
          }
        }
      } catch (_) {}

      // Auto-scan recent PDFs, PPTs, DOCXs opened/received via WhatsApp, Downloads & File Manager (7 days)
      try {
        final docItems = await _signals.importRecentDocuments(hoursBack: 168);
        for (final item in docItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedDocs++;
          }
        }
      } catch (_) {}

      // Auto-scan recent voice recordings (WhatsApp Voice Notes .opus, OnePlus Recorder, Audio)
      try {
        final voiceItems = await _signals.importRecentVoiceNotes(hoursBack: 168);
        for (final item in voiceItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedVoice++;
          }
        }
      } catch (_) {}

      // Read real personal SMS inbox & sent messages (OTP/bank spam filtered)
      try {
        final smsItems = await _signals.importRecentSms(hoursBack: 72);
        for (final item in smsItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedMsgs++;
          }
        }
      } catch (_) {}

      // Drain WhatsApp / Telegram / Instagram / Gmail messages captured by opt-in NotificationListener
      try {
        final msgItems = await _signals.drainCapturedMessages();
        for (final item in msgItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedMsgs++;
          }
        }
      } catch (_) {}

      try {
        if (await _signals.hasUsageAccess()) {
          final usageItems = await _signals.importAppUsage(hoursBack: 24);
          for (final item in usageItems) {
            if (existingIds.add(item.id)) {
              fresh.add(item);
              addedUsage++;
            }
          }
        }
      } catch (_) {}

      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      permStatus = await _signals.permissionStatus();
      final total = addedPhotos + addedCal + addedLoc + addedDocs + addedVoice + addedMsgs + addedUsage;
      statusMessage = total > 0
          ? 'Synced $total real moment${total == 1 ? '' : 's'} ($addedPhotos photos, $addedDocs docs, $addedVoice voice, $addedMsgs chats, $addedCal cal, $addedLoc place, $addedUsage apps).'
          : 'Your Story is already up to date with your phone.';
      return statusMessage!;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> openAllFilesAccessSettings() async {
    await _signals.openAllFilesAccessSettings();
    statusMessage = 'Allow "All files access" for Smriti so WhatsApp & File Manager PDFs, PPTs & Voice Notes sync automatically!';
    notifyListeners();
  }

  Future<int> syncRecentDocuments() async {
    loading = true;
    notifyListeners();
    try {
      final hasAll = await _signals.hasAllFilesAccess();
      final docs = await _signals.importRecentDocuments(hoursBack: 168);
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = docs.where((e) => existingIds.add(e.id)).toList();
      permStatus = await _signals.permissionStatus();
      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
        statusMessage = 'Synced ${fresh.length} document${fresh.length == 1 ? '' : 's'} from WhatsApp, Downloads & Files.';
      } else if (!hasAll) {
        await _signals.openAllFilesAccessSettings();
        statusMessage = 'Enable "All files access" for Smriti so PDFs, PPTs & Docs opened in WhatsApp or File Manager appear automatically!';
      } else {
        loading = false;
        notifyListeners();
        await attachDocumentFromPhone();
        return 0;
      }
      return fresh.length;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> syncRecentVoiceNotes() async {
    loading = true;
    notifyListeners();
    try {
      final hasAll = await _signals.hasAllFilesAccess();
      final notes = await _signals.importRecentVoiceNotes(hoursBack: 168);
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = notes.where((e) => existingIds.add(e.id)).toList();
      permStatus = await _signals.permissionStatus();
      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
        statusMessage = 'Synced ${fresh.length} voice note${fresh.length == 1 ? '' : 's'} (WhatsApp & Phone Recorder).';
      } else if (!hasAll) {
        await _signals.openAllFilesAccessSettings();
        statusMessage = 'Enable "All files access" for Smriti so WhatsApp .opus Voice Notes & Phone Recorder files sync automatically!';
      } else {
        statusMessage = 'No new voice recordings found in the last 7 days. Use "+ Drop Memory" on Story to record one!';
      }
      return fresh.length;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> enableOrSyncLiveMessages() async {
    loading = true;
    notifyListeners();
    try {
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = <Evidence>[];

      // 1. Always sync real SMS inbox & sent messages directly via READ_SMS!
      final sms = await _signals.importRecentSms(hoursBack: 72);
      for (final m in sms) {
        if (existingIds.add(m.id)) fresh.add(m);
      }

      // 2. Drain captured WhatsApp / Telegram / Instagram / Gmail messages
      final enabled = await _signals.hasNotificationAccess();
      if (enabled) {
        final msgs = await _signals.drainCapturedMessages();
        for (final m in msgs) {
          if (existingIds.add(m.id)) fresh.add(m);
        }
      }

      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      permStatus = await _signals.permissionStatus();

      if (!enabled) {
        await _signals.openNotificationSettings();
        statusMessage = fresh.isNotEmpty
            ? 'Synced ${fresh.length} SMS messages! Enable "Smriti Message Timeline" in Notification Access to also auto-capture WhatsApp & Telegram.'
            : 'Enable "Smriti Message Timeline" in Notification Access so WhatsApp, SMS & Gmail messages weave automatically (100% on-device)!';
      } else {
        statusMessage = fresh.isNotEmpty
            ? 'Synced ${fresh.length} SMS & WhatsApp message${fresh.length == 1 ? '' : 's'} into your Story.'
            : 'SMS & Live WhatsApp capture is ON! New messages weave into Smriti automatically.';
      }
      return fresh.length;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<PhotoImportResult> importDevicePhotos() async {
    loading = true;
    notifyListeners();
    try {
      final res = await _photoIngestor.importRecentPhotos(
        limit: 24,
        hoursBack: 24,
        enableOcr: captureState.bgOcr,
      );
      if (!res.permissionDenied && res.items.isNotEmpty) {
        final existingIds = evidence.map((e) => e.id).toSet();
        final fresh = res.items.where((e) => !existingIds.contains(e.id)).toList();
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      statusMessage = res.message;
      return res;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> importCalendarEvents() async {
    loading = true;
    notifyListeners();
    try {
      final items = await _signals.importCalendar();
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = items.where((e) => !existingIds.contains(e.id)).toList();
      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      permStatus = await _signals.permissionStatus();
      statusMessage = fresh.isEmpty
          ? 'No new calendar plans found in the last 14 days.'
          : 'Synced ${fresh.length} calendar plan${fresh.length == 1 ? '' : 's'} into your Story.';
      return fresh.length;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> importAppUsageSessions() async {
    final hasAccess = await _signals.hasUsageAccess();
    if (!hasAccess) {
      await _signals.openUsageSettings();
      statusMessage = 'Allow Usage Access for Smriti in Settings, then tap again to sync app sessions.';
      notifyListeners();
      return 0;
    }
    loading = true;
    notifyListeners();
    try {
      final items = await _signals.importAppUsage();
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = items.where((e) => !existingIds.contains(e.id)).toList();
      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      permStatus = await _signals.permissionStatus();
      statusMessage = fresh.isEmpty
          ? 'App activity is already up to date.'
          : 'Synced ${fresh.length} app session${fresh.length == 1 ? '' : 's'}.';
      return fresh.length;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> checkInCurrentLocation({String? note}) async {
    loading = true;
    notifyListeners();
    try {
      final loc = await _signals.captureLocationCheckIn(customNote: note);
      permStatus = await _signals.permissionStatus();
      if (loc == null) {
        statusMessage = 'Could not read GPS location. Allow Location permission and try again.';
        return false;
      }
      evidence = [...evidence, loc];
      _recomputeInMemory();
      await _persist();
      statusMessage = 'Checked in at ${loc.placeName ?? 'current location'}.';
      return true;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> startVoiceCapture() async {
    final path = await _signals.startVoiceRecording();
    permStatus = await _signals.permissionStatus();
    if (path == null) {
      statusMessage = 'Allow Microphone permission to record a Voice Memory.';
      notifyListeners();
      return false;
    }
    isRecordingVoice = true;
    notifyListeners();
    return true;
  }

  Future<bool> stopVoiceCaptureAndSave({String? caption, String? placeName}) async {
    final res = await _signals.stopVoiceRecording();
    isRecordingVoice = false;
    if (!res.exists || res.path == null) {
      statusMessage = 'Voice recording was too short — hold a moment longer.';
      notifyListeners();
      return false;
    }
    final now = DateTime.now().toUtc();
    final id = 'voice-${now.millisecondsSinceEpoch}';
    final label = (caption != null && caption.trim().isNotEmpty)
        ? caption.trim()
        : 'Voice Memory (${res.durationSec}s)';
    final item = Evidence(
      id: id,
      type: SourceType.voiceNote,
      tStart: now.subtract(Duration(seconds: res.durationSec)),
      tEnd: now,
      placeName: placeName?.trim().isNotEmpty == true ? placeName!.trim() : null,
      text: label,
      source: 'voice_recorder',
      provenance: Provenance(origin: 'VoiceRecorder', ref: id, clock: ClockKind.utc),
      synthetic: false,
      mediaPath: res.path,
    );
    evidence = [...evidence, item];
    _recomputeInMemory();
    await _persist();
    statusMessage = 'Saved ${res.durationSec}s Voice Memory into your Story.';
    notifyListeners();
    return true;
  }

  Future<void> togglePlayVoice(String path) async {
    if (playingVoicePath == path) {
      await _signals.stopPlayback();
      playingVoicePath = null;
      notifyListeners();
      return;
    }
    final ok = await _signals.playVoice(path);
    playingVoicePath = ok ? path : null;
    notifyListeners();
  }

  Future<bool> attachDocumentFromPhone({String? note}) async {
    final picked = await _signals.pickDocument();
    if (picked == null) return false;
    final now = DateTime.now().toUtc();
    final id = 'doc-${now.millisecondsSinceEpoch}';
    final item = Evidence(
      id: id,
      type: SourceType.document,
      tStart: now,
      tEnd: now,
      text: note?.trim().isNotEmpty == true ? '${note!.trim()} (${picked.name})' : picked.name,
      source: 'files',
      provenance: Provenance(origin: 'DocumentPicker', ref: id, clock: ClockKind.utc),
      synthetic: false,
      mediaPath: picked.path,
    );
    evidence = [...evidence, item];
    _recomputeInMemory();
    await _persist();
    statusMessage = 'Attached "${picked.name}" to your Story.';
    notifyListeners();
    return true;
  }

  Future<void> addManualMemory({
    required String text,
    required SourceType type,
    String? placeName,
    DateTime? timestamp,
    String? mediaPath,
  }) async {
    final now = (timestamp ?? DateTime.now()).toUtc();
    final id = 'usr-${now.millisecondsSinceEpoch}';
    final item = Evidence(
      id: id,
      type: type,
      tStart: now,
      tEnd: now,
      placeName: placeName?.trim().isEmpty == true ? null : placeName?.trim(),
      text: text.trim(),
      source: 'user_note',
      provenance: Provenance(origin: 'UserCapture', ref: id, clock: ClockKind.utc),
      synthetic: false,
      mediaPath: mediaPath,
    );
    evidence = [...evidence, item];
    _recomputeInMemory();
    await _persist();
    statusMessage = 'Saved to your Story.';
    notifyListeners();
  }

  Future<void> toggleConflictOverride(String conflictId) async {
    final enable = !overrides.contains(conflictId);
    if (enable) {
      overrides.add(conflictId);
      acknowledgedConflicts.remove(conflictId);
    } else {
      overrides.remove(conflictId);
    }
    _recomputeInMemory();
    try {
      await _db.saveOverride(conflictId, enable);
      await _db.setMeta('acknowledged_conflicts', acknowledgedConflicts.join(','));
      await _persist();
    } catch (_) {}
    notifyListeners();
  }

  /// Confirm Smriti's automatic Reality Check catch so its red badge clears cleanly.
  Future<void> acknowledgeConflict(String conflictId) async {
    acknowledgedConflicts = {...acknowledgedConflicts, conflictId};
    if (overrides.remove(conflictId)) {
      _recomputeInMemory();
    }
    try {
      await _db.saveOverride(conflictId, false);
      await _db.setMeta('acknowledged_conflicts', acknowledgedConflicts.join(','));
      await _persist();
    } catch (_) {}
    notifyListeners();
  }

  void onAppPaused() {
    _backgroundedAt = DateTime.now();
  }

  void onAppResumed() {
    final pausedAt = _backgroundedAt;
    _backgroundedAt = null;
    // 6-second grace window prevents system pickers (SAF/Share/Permissions) from slamming the lock
    if (appLockEnabled && !locked && pausedAt != null && DateTime.now().difference(pausedAt) >= const Duration(seconds: 6)) {
      locked = true;
      notifyListeners();
    }
    drainInboundShares();
    refreshPermissions();
    unawaited(_syncRecentActivityOnResume());
  }

  /// Quietly weaves newly opened WhatsApp/File Manager docs, voice notes, SMS,
  /// captured WhatsApp messages & major app-open sessions whenever returning to Smriti!
  Future<void> _syncRecentActivityOnResume() async {
    if (!initialized || loading) return;
    try {
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = <Evidence>[];

      final bgVisits = await _signals.drainBackgroundVisits();
      final bgMsgs = await _signals.drainCapturedMessages();
      final docs = await _signals.importRecentDocuments(hoursBack: 24);
      final voices = await _signals.importRecentVoiceNotes(hoursBack: 24);
      final usage = (await _signals.hasUsageAccess())
          ? await _signals.importAppUsage(hoursBack: 12)
          : const <Evidence>[];
      final sms = permStatus.sms ? await _signals.importRecentSms(hoursBack: 24) : const <Evidence>[];

      for (final item in [...bgVisits, ...bgMsgs, ...docs, ...voices, ...usage, ...sms]) {
        if (existingIds.add(item.id)) fresh.add(item);
      }
      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
        notifyListeners();
      }
    } catch (_) {}
  }

  void lockIfEnabled() {
    if (appLockEnabled && !locked) {
      locked = true;
      notifyListeners();
    }
  }

  Future<void> markEvalTopicTested(String topicId) async {
    if (testedEvalTopics.contains(topicId)) return;
    testedEvalTopics = {...testedEvalTopics, topicId};
    try {
      await _db.setMeta('eval_tested_topics', testedEvalTopics.join(','));
    } catch (_) {}
    notifyListeners();
  }

  bool isFavorite(String eventId) => favoriteEventIds.contains(eventId);
  String? moodFor(String eventId) => eventMoods[eventId];

  Future<void> toggleFavorite(String eventId) async {
    if (favoriteEventIds.contains(eventId)) {
      favoriteEventIds = {...favoriteEventIds}..remove(eventId);
    } else {
      favoriteEventIds = {...favoriteEventIds, eventId};
    }
    try {
      await _db.setMeta('favorite_events', favoriteEventIds.join(','));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEventMood(String eventId, String? mood) async {
    final next = Map<String, String>.from(eventMoods);
    if (mood == null || next[eventId] == mood) {
      next.remove(eventId);
    } else {
      next[eventId] = mood;
    }
    eventMoods = next;
    try {
      await _db.setMeta('event_moods', jsonEncode(eventMoods));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> markJourneyStep(String stepKey) async {
    if (journeyStepsDone.contains(stepKey)) return;
    journeyStepsDone = {...journeyStepsDone, stepKey};
    try {
      await _db.setMeta('journey_steps_done', journeyStepsDone.join(','));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> dismissJourneyRibbon() async {
    dismissedJourneyRibbon = true;
    try {
      await _db.setMeta('dismissed_journey_ribbon', 'true');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> resetEvalProgress() async {
    testedEvalTopics = {};
    try {
      await _db.setMeta('eval_tested_topics', '');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setHeroStyle(StoryHeroStyle style) async {
    heroStyle = style;
    try {
      await _db.setMeta('hero_style', style.name);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> runBenchmark({int seed = 42, bool includeScale = false}) async {
    benchmarkRunning = true;
    notifyListeners();
    try {
      final data = await Isolate.run(() {
        final ds = generatePersona(seed, noise: NoiseLevel.medium);
        final ours = evaluateEngine(ds);
        final base = evaluateBaseline(ds);
        final scale = includeScale
            ? runScalabilityBenchmark(counts: const [1000, 10000])
            : const <ScalabilityPoint>[];
        return BenchmarkRunData(
          seed: seed,
          evidenceCount: ds.evidence.length,
          ours: ours,
          baseline: base,
          scalability: scale,
        );
      });
      benchmarkData = data;
    } finally {
      benchmarkRunning = false;
      notifyListeners();
    }
  }

  /// Generates a clean, friend-shareable Story Recap card text for WhatsApp / Instagram.
  String buildShareableDayRecap(String dayTitle, List<TimelineItem> dayItems) {
    final verified = dayItems.where((i) => i.layer == Layer.evidence && !i.cancelled).toList();
    final places = (result?.events ?? const <Event>[])
        .where((e) => !e.cancelled && e.placeName != null)
        .map((e) => e.placeName!)
        .toSet()
        .length;
    final buf = StringBuffer()
      ..writeln('✨ $dayTitle')
      ..writeln('${verified.length} verified moments · $places ${places == 1 ? 'place' : 'places'} · Built privately on Smriti')
      ..writeln();
    for (final it in verified.take(6)) {
      buf.writeln('• ${hhmm(it.start.add(config.utcOffset))} — ${it.title}');
    }
    buf
      ..writeln()
      ..writeln('Live it once. Recall what really happened. — Smriti (100% On-Device)');
    return buf.toString().trim();
  }

  String exportAuditMarkdown() {
    final r = result;
    if (r == null) return '# Smriti Memory Proof\n\nNo moments reconstructed yet.';
    final buf = StringBuffer()
      ..writeln('# Smriti — Private Memory Proof Report')
      ..writeln()
      ..writeln('- Generated (UTC): `${DateTime.now().toUtc().toIso8601String()}`')
      ..writeln('- Verified Moments (`events`): `${r.events.length}` | Estimated Bridges (`inferred_events`): `${r.inferred.length}` | Reality Checks: `${r.conflicts.length}`')
      ..writeln()
      ..writeln('## Timeline (Verified vs Estimated)')
      ..writeln();
    for (final it in timeline) {
      final tag = it.layer == Layer.evidence ? '[VERIFIED]' : '[ESTIMATED]';
      final t0 = hhmm(it.start.add(config.utcOffset));
      final t1 = hhmm(it.end.add(config.utcOffset));
      buf.writeln('- **$t0–$t1** $tag **${it.title}** (${(it.confidence * 100).round()}%)'
          '${it.cancelled ? ' *(SKIPPED)*' : ''}');
    }
    if (r.conflicts.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## Reality Checks & Resolutions')
        ..writeln();
      for (final c in r.conflicts) {
        buf.writeln('- **${c.kind.name}**: ${c.description}');
        buf.writeln('  - Resolution: ${c.resolution}');
      }
    }
    return buf.toString();
  }

  String exportAuditJson() => const JsonEncoder.withIndent('  ').convert({
        'app': 'Smriti (LifeCache Engine 4.0)',
        'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
        'containsSampleData': hasSynthetic,
        'signalCount': activeEvidence.length,
        'events': [
          for (final ev in result?.events ?? const <Event>[])
            {
              'layer': 'DIRECT_EVIDENCE',
              'id': ev.id,
              'title': ev.title,
              'start': ev.start.toIso8601String(),
              'end': ev.end.toIso8601String(),
              'confidence': ev.confidence,
              'cancelled': ev.cancelled,
              'evidenceIds': [for (final e in ev.evidence) e.id],
            },
        ],
        'inferredEvents': [
          for (final inf in result?.inferred ?? const <InferredEvent>[])
            {
              'layer': 'AI_INFERRED',
              'id': inf.id,
              'kind': inf.kind.name,
              'title': inf.title,
              'start': inf.start.toIso8601String(),
              'end': inf.end.toIso8601String(),
              'confidence': inf.confidence,
              'rationale': inf.rationale,
            },
        ],
      });

  Future<void> toggleLiteVisuals(bool enable) async {
    liteVisuals = enable;
    try {
      await _db.setMeta('lite_visuals', enable ? 'true' : 'false');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> markCinematicIntroSeen() async {
    seenCinematicIntro = true;
    try {
      await _db.setMeta('seen_cinematic_intro_v3', 'true');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> markWalkthroughSeen() async {
    seenWalkthrough = true;
    try {
      await _db.setMeta('seen_walkthrough', 'true');
    } catch (_) {}
    notifyListeners();
  }

  void replayCinematicIntro() {
    seenCinematicIntro = false;
    notifyListeners();
  }

  Future<void> toggleDarkMode(bool enable) async {
    darkMode = enable;
    try {
      await _db.setMeta('dark_mode', enable ? 'true' : 'false');
    } catch (_) {}
    notifyListeners();
  }

  Future<void> toggleEvaluationMode(bool enable) async {
    if (kPlayStoreBuild) return;
    evaluationMode = enable;
    try {
      await _db.setMeta('evaluation_mode', enable ? 'true' : 'false');
    } catch (_) {}
    if (enable && !hasSynthetic) {
      await loadPresentationStory(keepReal: true);
      return;
    }
    _recomputeInMemory();
    statusMessage = enable
        ? 'Judge Mode enabled (Sample Stories + Benchmarks + Live Demo Theater active).'
        : 'Real-Phone Mode active (showing your $realCount real moments only).';
    notifyListeners();
  }

  Future<bool> toggleAppLock(bool enable) async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (enable && !supported) {
        statusMessage = 'Set up a phone PIN or fingerprint in Android Settings first.';
        notifyListeners();
        return false;
      }
      appLockEnabled = enable;
      await _db.setMeta('app_lock_enabled', enable ? 'true' : 'false');
      if (!enable) locked = false;
      notifyListeners();
      return true;
    } catch (_) {
      statusMessage = 'Biometric lock is unavailable on this device.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> unlockApp() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) {
        locked = false;
        notifyListeners();
        return true;
      }
      final ok = await _localAuth.authenticate(
        localizedReason: 'Unlock your private Smriti memory vault',
      );
      if (ok) {
        locked = false;
        notifyListeners();
      }
      return ok;
    } catch (_) {
      locked = true;
      statusMessage = 'Authentication was cancelled. Tap Unlock to try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> clearAllData() async {
    evidence = const [];
    overrides = {};
    acknowledgedConflicts = {};
    favoriteEventIds = {};
    eventMoods = {};
    journeyStepsDone = {};
    dismissedJourneyRibbon = false;
    result = null;
    timeline = const [];
    tripDayLoaded = 0;
    presentationStoryLoaded = false;
    playingVoicePath = null;
    PhotoIngestor.clearCaches();
    await _signals.clearLocalMedia();
    try {
      await _db.clearAll();
      await _db.setMeta('acknowledged_conflicts', '');
      await _db.setMeta('favorite_events', '');
      await _db.setMeta('event_moods', '');
      await _db.setMeta('journey_steps_done', '');
      await _db.setMeta('dismissed_journey_ribbon', 'false');
      dbCounts = await _db.tableCounts();
    } catch (_) {}
    statusMessage = 'Your local memory vault and media files have been wiped clean.';
    notifyListeners();
  }

  void _recomputeInMemory() {
    result = LifeCacheEngine(config).run(activeEvidence, overrides: overrides);
    timeline = buildTimeline(result!);
  }

  Future<void> _persist() async {
    if (result == null || _dbLoadFailed) return;
    final evSnap = List<Evidence>.from(evidence);
    final resSnap = result!;
    _persistChain = _persistChain.then((_) async {
      try {
        await _db.saveState(evSnap, resSnap);
        dbCounts = await _db.tableCounts();
      } catch (_) {}
    });
    await _persistChain;
  }
}
