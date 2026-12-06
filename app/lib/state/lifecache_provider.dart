import 'dart:convert';
import 'dart:isolate';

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
  EngineResult? result;
  List<TimelineItem> timeline = const [];
  Map<String, int> dbCounts = const {};
  SignalPermissionStatus permStatus = const SignalPermissionStatus();

  // Voice recording & playback state
  bool isRecordingVoice = false;
  String? playingVoicePath;

  // Benchmark state
  bool benchmarkRunning = false;
  BenchmarkRunData? benchmarkData;

  bool get hasData => activeEvidence.isNotEmpty;
  bool get hasSynthetic => evidence.any((e) => e.synthetic);
  bool get hasReal => evidence.any((e) => !e.synthetic);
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

      seenCinematicIntro = (await _db.getMeta('seen_cinematic_intro')) == 'true';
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

      final savedEvidence = await _db.loadEvidence();
      final savedOverrides = await _db.loadOverrides();
      evidence = savedEvidence;
      overrides = savedOverrides;
      presentationStoryLoaded = evidence.any((e) => e.id == 'pres-0912-arrived');

      // Drain any items shared via Android ACTION_SEND while launching
      final shared = await _signals.drainSharedItems();
      if (shared.isNotEmpty) {
        evidence = [...evidence, ...shared];
        statusMessage = 'Saved ${shared.length} shared item${shared.length == 1 ? '' : 's'} into your Story.';
      }

      if (evidence.isNotEmpty) {
        _recomputeInMemory();
        if (shared.isNotEmpty) await _persist();
      }
      dbCounts = await _db.tableCounts();
      permStatus = await _signals.permissionStatus();
    } catch (e) {
      _dbLoadFailed = true;
      statusMessage = 'Local storage ready.';
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> refreshPermissions() async {
    permStatus = await _signals.permissionStatus();
    notifyListeners();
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

  /// 1-Tap Full Real-Phone Sync (Photos + Screenshots + Calendar + Location + App Usage if enabled).
  Future<String> syncRealPhoneSignals() async {
    loading = true;
    notifyListeners();
    var addedPhotos = 0;
    var addedCal = 0;
    var addedLoc = 0;
    var addedUsage = 0;
    try {
      final existingIds = evidence.map((e) => e.id).toSet();
      final fresh = <Evidence>[];

      final photoRes = await _photoIngestor.importRecentPhotos(limit: 40);
      for (final item in photoRes.items) {
        if (existingIds.add(item.id)) {
          fresh.add(item);
          addedPhotos++;
        }
      }

      final calItems = await _signals.importCalendar();
      for (final item in calItems) {
        if (existingIds.add(item.id)) {
          fresh.add(item);
          addedCal++;
        }
      }

      final locItem = await _signals.captureLocationCheckIn();
      if (locItem != null && existingIds.add(locItem.id)) {
        fresh.add(locItem);
        addedLoc++;
      }

      if (await _signals.hasUsageAccess()) {
        final usageItems = await _signals.importAppUsage();
        for (final item in usageItems) {
          if (existingIds.add(item.id)) {
            fresh.add(item);
            addedUsage++;
          }
        }
      }

      if (fresh.isNotEmpty) {
        evidence = [...evidence, ...fresh];
        _recomputeInMemory();
        await _persist();
      }
      permStatus = await _signals.permissionStatus();
      final total = addedPhotos + addedCal + addedLoc + addedUsage;
      statusMessage = total > 0
          ? 'Synced $total real moment${total == 1 ? '' : 's'} ($addedPhotos photos, $addedCal calendar, $addedLoc place, $addedUsage apps).'
          : 'Your Story is already up to date with your phone.';
      return statusMessage!;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<PhotoImportResult> importDevicePhotos() async {
    loading = true;
    notifyListeners();
    try {
      final res = await _photoIngestor.importRecentPhotos();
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
    // 6-second grace window prevents system pickers (SAF/Share/Permissions) from slamming the vault lock
    if (appLockEnabled && !locked && pausedAt != null && DateTime.now().difference(pausedAt) >= const Duration(seconds: 6)) {
      locked = true;
      notifyListeners();
    }
    drainInboundShares();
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
      await _db.setMeta('seen_cinematic_intro', 'true');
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
