import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum ModelTier { fast, balanced, deep }

class LocalModelSpec {
  final String id;
  final ModelTier tier;

  /// Friendly zero-jargon consumer name shown to everyday users.
  final String displayName;
  final String badgeLabel;
  final String consumerSummary;
  final int speedDots;
  final int depthDots;

  /// Technical specification reserved for Judge `i` badges & Evaluator Lab.
  final String technicalName;
  final String quantization;
  final String license;
  final int sizeBytes;
  final String ramHint;
  final String fileName;
  final String downloadUrl;

  const LocalModelSpec({
    required this.id,
    required this.tier,
    required this.displayName,
    required this.badgeLabel,
    required this.consumerSummary,
    required this.speedDots,
    required this.depthDots,
    required this.technicalName,
    required this.quantization,
    required this.license,
    required this.sizeBytes,
    required this.ramHint,
    required this.fileName,
    required this.downloadUrl,
  });

  /// Backward-compatible getter for technical views.
  String get name => technicalName;

  String get sizeLabel {
    final mb = sizeBytes / (1024 * 1024);
    return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(2)} GB' : '${mb.round()} MB';
  }
}

/// Curated open-source offline minds — verified HTTP 200 URLs, Apache-2.0, < 2 GB.
const List<LocalModelSpec> kLocalModels = [
  LocalModelSpec(
    id: 'smollm2-360m-fast',
    tier: ModelTier.fast,
    displayName: 'Smart Mind',
    badgeLabel: 'RECOMMENDED · COMPACT',
    consumerSummary: 'Compact & ultra-fast. Writes warm, grounded answers privately on your phone — even in Airplane Mode.',
    speedDots: 3,
    depthDots: 2,
    technicalName: 'SmolLM2 360M Instruct',
    quantization: 'Q4_K_M (GGUF)',
    license: 'Apache-2.0',
    sizeBytes: 270590880,
    ramHint: '~550 MB RAM · Ultra-Fast',
    fileName: 'SmolLM2-360M-Instruct-Q4_K_M.gguf',
    downloadUrl:
        'https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf',
  ),
  LocalModelSpec(
    id: 'qwen25-0.5b-light',
    tier: ModelTier.balanced,
    displayName: 'Deep Mind',
    badgeLabel: 'BALANCED',
    consumerSummary: 'Connects deeper patterns across full weeks, changing schedules, and travel stories completely offline.',
    speedDots: 2,
    depthDots: 3,
    technicalName: 'Qwen2.5 0.5B Instruct',
    quantization: 'Q4_K_M (GGUF)',
    license: 'Apache-2.0',
    sizeBytes: 491400032,
    ramHint: '~1.0 GB RAM · Balanced',
    fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf',
  ),
  LocalModelSpec(
    id: 'qwen25-1.5b-medium',
    tier: ModelTier.deep,
    displayName: 'Genius Mind',
    badgeLabel: 'FLAGSHIP · 8GB+ RAM',
    consumerSummary: 'Our richest private storyteller for multi-day reflections, nuanced comparisons, and detailed life summaries.',
    speedDots: 1,
    depthDots: 3,
    technicalName: 'Qwen2.5 1.5B Instruct',
    quantization: 'Q4_K_M (GGUF)',
    license: 'Apache-2.0',
    sizeBytes: 1117320736,
    ramHint: '~2.0 GB RAM · Flagship',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf',
  ),
];

/// Manages optional one-time downloads of private Offline Minds and executes
/// real on-device inference via `llamadart` (llama.cpp), alongside an honest,
/// instant zero-download Memory Brain.
class LocalAiProvider extends ChangeNotifier {
  final Dio _dio = Dio(
    BaseOptions(
      followRedirects: true,
      maxRedirects: 8,
      connectTimeout: const Duration(seconds: 25),
      receiveTimeout: const Duration(minutes: 15),
      headers: const {'User-Agent': 'Smriti-Android/4.0'},
    ),
  );

  static const _dlChannel = MethodChannel('com.lifecache/signals');

  final Map<String, bool> _downloaded = {};
  final Map<String, double> _progress = {};
  final Map<String, int> _receivedBytes = {};
  final Map<String, double> _speedMbps = {};
  final Map<String, CancelToken> _cancelTokens = {};
  String? _bgDownloadingId;
  Timer? _bgPollTimer;

  LlamaEngine? _engine;
  String? _activeModelId;
  Future<bool>? _activeLoadFuture;
  bool _loadingModel = false;
  bool _generating = false;
  int _genEpoch = 0;
  double lastTokensPerSec = 0.0;
  String? errorMessage;

  bool isDownloaded(String id) => _downloaded[id] ?? false;
  bool isDownloading(String id) => _cancelTokens.containsKey(id) || _bgDownloadingId == id;
  double downloadProgress(String id) => _progress[id] ?? 0.0;
  int receivedBytes(String id) => _receivedBytes[id] ?? 0;
  double speedMBps(String id) => _speedMbps[id] ?? 0.0;

  String? get activeModelId => _activeModelId;
  bool get isModelLoading => _loadingModel;
  bool get isGenerating => _generating;
  bool get hasActiveModel => _engine != null && _activeModelId != null;

  LocalModelSpec? get activeSpec =>
      _activeModelId == null ? null : kLocalModels.where((m) => m.id == _activeModelId).firstOrNull;

  String get consumerEngineLabel =>
      hasActiveModel ? '${activeSpec!.displayName} · AI (on-device)' : 'Instant Brain · Offline';

  Future<Directory> _modelsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'smriti_minds'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _modelFile(LocalModelSpec spec) async {
    final dir = await _modelsDir();
    return File(p.join(dir.path, spec.fileName));
  }

  Future<File> _activeMindMarkerFile() async {
    final dir = await _modelsDir();
    return File(p.join(dir.path, 'active_mind.txt'));
  }

  /// Waits briefly if a saved AI Brain is currently warming up on app boot.
  Future<void> waitForPendingLoad() async {
    final fut = _activeLoadFuture;
    if (fut != null) {
      try {
        await fut.timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  Future<void> refreshInstalled() async {
    try {
      for (final m in kLocalModels) {
        final f = await _modelFile(m);
        _downloaded[m.id] = await f.exists() && await f.length() > 20 * 1024 * 1024;
      }
      // Auto-restore the user's last activated Offline Mind across app restarts!
      if (_engine == null && !_loadingModel) {
        final marker = await _activeMindMarkerFile();
        if (await marker.exists()) {
          final savedId = (await marker.readAsString()).trim();
          final spec = kLocalModels.where((m) => m.id == savedId).firstOrNull;
          if (spec != null && isDownloaded(spec.id)) {
            unawaited(loadModel(spec));
          }
        }
      }
      // Resume tracking if native Android background ModelDownloadService is running!
      if (Platform.isAndroid) {
        final st = await _dlChannel.invokeMapMethod<String, dynamic>('getModelDownloadState');
        if (st != null && st['state'] == 'downloading') {
          final activeDlId = (st['id'] as String?) ?? '';
          if (activeDlId.isNotEmpty) {
            _bgDownloadingId = activeDlId;
            _applyBgState(st);
            _startBgPoll();
          }
        }
      }
      notifyListeners();
    } catch (_) {
      // Safe fallback in headless unit/widget tests.
    }
  }

  void _applyBgState(Map<String, dynamic> st) {
    final id = (st['id'] as String?) ?? '';
    final state = (st['state'] as String?) ?? 'idle';
    final rec = (st['received'] as num?)?.toInt() ?? 0;
    final tot = (st['total'] as num?)?.toInt() ?? 0;
    final spd = (st['speedMbps'] as num?)?.toDouble() ?? 0.0;
    final err = (st['error'] as String?) ?? '';
    if (id.isEmpty) return;

    if (state == 'downloading') {
      _bgDownloadingId = id;
      _receivedBytes[id] = rec;
      final spec = kLocalModels.where((m) => m.id == id).firstOrNull;
      final denom = tot > 0 ? tot : (spec?.sizeBytes ?? 1);
      _progress[id] = (rec / denom).clamp(0.0, 1.0);
      _speedMbps[id] = spd;
    } else if (state == 'done') {
      _bgDownloadingId = null;
      _bgPollTimer?.cancel();
      _bgPollTimer = null;
      _downloaded[id] = true;
      _progress[id] = 1.0;
      _speedMbps.remove(id);
      errorMessage = null;
    } else if (state == 'cancelled' || state == 'error') {
      _bgDownloadingId = null;
      _bgPollTimer?.cancel();
      _bgPollTimer = null;
      _speedMbps.remove(id);
      if (err.isNotEmpty) errorMessage = err;
    }
  }

  void _startBgPoll() {
    _bgPollTimer?.cancel();
    _bgPollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      try {
        final st = await _dlChannel.invokeMapMethod<String, dynamic>('getModelDownloadState');
        if (st == null) return;
        _applyBgState(st);
        notifyListeners();
      } catch (_) {}
    });
  }

  Future<void> downloadModel(LocalModelSpec spec) async {
    if (isDownloading(spec.id)) return;
    errorMessage = null;
    _progress[spec.id] = 0.0;
    _receivedBytes[spec.id] = 0;
    _speedMbps[spec.id] = 0.0;

    // On Android, delegate to dedicated Foreground Service (`ModelDownloadService`) so
    // downloads continue reliably in the background even if Smriti is minimized or locked!
    if (Platform.isAndroid) {
      try {
        final target = await _modelFile(spec);
        _bgDownloadingId = spec.id;
        notifyListeners();
        final started = await _dlChannel.invokeMethod<bool>('startModelDownload', {
          'id': spec.id,
          'name': spec.displayName,
          'url': spec.downloadUrl,
          'destPath': target.path,
          'sizeBytes': spec.sizeBytes,
        });
        if (started == true) {
          _startBgPoll();
          return;
        }
        _bgDownloadingId = null;
      } catch (_) {
        _bgDownloadingId = null;
      }
    }

    final token = CancelToken();
    _cancelTokens[spec.id] = token;
    notifyListeners();

    final sw = Stopwatch()..start();
    var lastNotifyMs = 0;

    try {
      final target = await _modelFile(spec);
      final part = File('${target.path}.part');
      if (await part.exists()) await part.delete();

      await _dio.download(
        spec.downloadUrl,
        part.path,
        cancelToken: token,
        deleteOnError: true,
        onReceiveProgress: (rec, total) {
          final denom = total > 0 ? total : spec.sizeBytes;
          _receivedBytes[spec.id] = rec;
          _progress[spec.id] = (rec / denom).clamp(0.0, 1.0);
          final elapsedSec = sw.elapsedMilliseconds / 1000.0;
          if (elapsedSec > 0.2) {
            _speedMbps[spec.id] = (rec / (1024 * 1024)) / elapsedSec;
          }
          if (sw.elapsedMilliseconds - lastNotifyMs >= 160 || rec >= denom) {
            lastNotifyMs = sw.elapsedMilliseconds;
            notifyListeners();
          }
        },
      );
      final partLen = await part.length();
      final raf = await part.open();
      final magic = await raf.read(4);
      await raf.close();
      final isGguf = magic.length == 4 &&
          magic[0] == 0x47 &&
          magic[1] == 0x47 &&
          magic[2] == 0x55 &&
          magic[3] == 0x46;
      final sizeOk = partLen >= (spec.sizeBytes * 0.95).round();
      if (!isGguf || !sizeOk) {
        if (await part.exists()) await part.delete();
        errorMessage = 'Download was incomplete or blocked by network proxy. Please retry on Wi-Fi.';
        return;
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      _downloaded[spec.id] = true;
      _progress[spec.id] = 1.0;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        errorMessage = 'Paused download for ${spec.displayName}. You can retry anytime.';
      } else {
        errorMessage =
            'Connect to Wi-Fi or mobile data once to download ${spec.displayName}. After that, it works 100% offline forever!';
      }
    } catch (_) {
      errorMessage = 'Could not finish downloading ${spec.displayName}. Please check storage & connection.';
    } finally {
      _cancelTokens.remove(spec.id);
      _speedMbps.remove(spec.id);
      notifyListeners();
    }
  }

  void cancelDownload(String id) {
    if (_bgDownloadingId == id) {
      _bgDownloadingId = null;
      _bgPollTimer?.cancel();
      _bgPollTimer = null;
      _speedMbps.remove(id);
      unawaited(_dlChannel.invokeMethod<void>('cancelModelDownload', {'id': id}).catchError((_) {}));
      notifyListeners();
    }
    _cancelTokens[id]?.cancel('Cancelled by user');
  }

  Future<void> deleteModel(LocalModelSpec spec) async {
    if (_activeModelId == spec.id) {
      await unloadModel();
    }
    try {
      final f = await _modelFile(spec);
      if (await f.exists()) await f.delete();
      _downloaded[spec.id] = false;
      _progress.remove(spec.id);
      _receivedBytes.remove(spec.id);
    } catch (_) {
      errorMessage = 'Could not remove ${spec.displayName} right now.';
    }
    notifyListeners();
  }

  Future<bool> loadModel(LocalModelSpec spec) async {
    if (!isDownloaded(spec.id)) {
      errorMessage = 'Download ${spec.displayName} first to activate it offline.';
      notifyListeners();
      return false;
    }
    errorMessage = null;
    _loadingModel = true;
    notifyListeners();
    final completer = Completer<bool>();
    _activeLoadFuture = completer.future;
    try {
      await unloadModel(notify: false, clearSaved: false);
      final f = await _modelFile(spec);
      _engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(f.path)),
        params: const ModelParams(contextSize: 2048, numberOfThreads: 4),
      );
      _activeModelId = spec.id;
      try {
        final marker = await _activeMindMarkerFile();
        await marker.writeAsString(spec.id);
      } catch (_) {}
      if (!completer.isCompleted) completer.complete(true);
      return true;
    } catch (e) {
      errorMessage = 'Could not activate ${spec.displayName} on this device ($e). Instant Brain remains ready.';
      _engine = null;
      _activeModelId = null;
      if (!completer.isCompleted) completer.complete(false);
      return false;
    } finally {
      _loadingModel = false;
      _activeLoadFuture = null;
      notifyListeners();
    }
  }

  Future<void> unloadModel({bool notify = true, bool clearSaved = true}) async {
    final old = _engine;
    _engine = null;
    _activeModelId = null;
    if (clearSaved) {
      try {
        final marker = await _activeMindMarkerFile();
        if (await marker.exists()) await marker.delete();
      } catch (_) {}
    }
    if (old != null) {
      try {
        await old.dispose();
      } catch (_) {}
    }
    if (notify) notifyListeners();
  }

  void cancelGeneration() {
    _genEpoch++;
    _generating = false;
    notifyListeners();
  }

  static String _formatLocalDate(DateTime local) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[local.weekday - 1]}, ${local.day} ${mo[local.month - 1]} ${local.year}';
  }

  static bool isLiveLocationQuery(String question) {
    final q = question.toLowerCase().trim();
    return q.contains('where am i') ||
        q.contains('current location') ||
        q.contains('my location') ||
        q.contains('live location') ||
        q.contains('right now') && (q.contains('where') || q.contains('location') || q.contains('kahan') || q.contains('kaha')) ||
        q.contains('abhi kahan') ||
        q.contains('abhi kaha') ||
        q.contains('meri location') ||
        q == 'location' ||
        q == 'location?';
  }

  static bool _isGreetingOrMetaQuery(String q) {
    return RegExp(r'^(hi|hello|hey|yo|namaste|hii+|helo|good morning|good afternoon|good evening|sup|what\s?up)\b')
            .hasMatch(q) ||
        q.contains('who are you') ||
        q.contains('what can you do') ||
        q.contains('how are you') ||
        q == 'help' ||
        (q.length < 36 && (q.contains('so bad') || q.contains('what is happening') || q.contains('i or you')));
  }

  static bool _isDateOrTimeQuery(String q) {
    return q == 'date' ||
        q == 'date?' ||
        q == 'today' ||
        q == 'today?' ||
        q.contains('what date') ||
        q.contains('which date') ||
        q.contains('today\'s date') ||
        q.contains('todays date') ||
        q.contains('what is the date') ||
        q.contains('aaj kya date') ||
        q.contains('aaj konsi date') ||
        q.contains('what day is it');
  }

  static bool _isPhotoContentQuery(String q) {
    final mentionsPhoto = q.contains('photo') || q.contains('picture') || q.contains('pic') || q.contains('image');
    if (!mentionsPhoto) return false;
    return q.contains('seen') ||
        q.contains('see ') ||
        q.contains('see?') ||
        q.contains('about') ||
        q.contains('inside') ||
        q.contains('show') ||
        q.contains('describe') ||
        q.contains('kya hai') ||
        q.contains('look at') ||
        q.contains('what did i take') ||
        q.contains('what photos');
  }

  static bool _isBroadTimelineQuery(String q) {
    return q.contains('summar') ||
        q.contains('recap') ||
        q.contains('overview') ||
        q.contains('my day') ||
        q.contains('today') ||
        q.contains('my week') ||
        q.contains('my trip') ||
        q.contains('what did i do') ||
        q.contains('place') ||
        q.contains('where') ||
        q.contains('visit') ||
        q.contains('conflict') ||
        q.contains('reality check') ||
        q.contains('skip') ||
        q.contains('cancel') ||
        q.contains('inferred') ||
        q.contains('estimated') ||
        q.contains('travel');
  }

  /// Generates a strictly grounded answer separating Verified Moments, Skipped
  /// Plans, and Estimated Bridges.
  /// CRITICAL RULE: Whenever an Offline AI Brain (Smart / Deep / Genius Mind) is
  /// activated, EVERY query — including greetings, date, live GPS, photo OCR &
  /// unmatched queries — runs through the active AI Brain with verified facts
  /// injected so it NEVER silently bypasses to Instant Brain!
  Stream<String> synthesizeAnswer({
    required String question,
    required QueryAnswer answer,
    required EngineConfig cfg,
    EngineResult? result,
    String? liveGpsNote,
  }) async* {
    final myEpoch = ++_genEpoch;
    _generating = true;
    lastTokensPerSec = 0.0;
    notifyListeners();
    try {
      await waitForPendingLoad();
      if (myEpoch != _genEpoch) return;

      final q = question.toLowerCase().trim();
      final groundedFallback = liveGpsNote != null && liveGpsNote.isNotEmpty
          ? liveGpsNote
          : _buildInstantAnswer(
              question: question,
              answer: answer,
              cfg: cfg,
              result: result,
            );

      final engine = _engine;
      if (engine == null) {
        // User has Instant Brain selected (no local GGUF loaded).
        yield groundedFallback;
        return;
      }

      // Active AI Brain IS loaded — inject strictly verified facts (device clock,
      // live GPS fix, ML Kit photo OCR/vision tags, exact match status, full dates!)
      final nowLocal = DateTime.now().toUtc().add(cfg.utcOffset);
      final ctxBuf = StringBuffer()
        ..writeln('CURRENT DEVICE DATE & TIME: ${_formatLocalDate(nowLocal)}, ${hhmm(nowLocal)}');

      if (liveGpsNote != null && liveGpsNote.isNotEmpty) {
        ctxBuf.writeln('LIVE ON-DEVICE GPS STATUS JUST CAPTURED: $liveGpsNote');
      }

      final cancelledTitles = <String>[];

      // Inject real ML Kit OCR & scene vision details for photos whenever present
      final photoSignals = (result?.events ?? const <Event>[])
          .expand((e) => e.evidence)
          .where((s) => s.type == SourceType.photo || s.type == SourceType.screenshot)
          .toList();
      if (photoSignals.isNotEmpty && (_isPhotoContentQuery(q) || photoSignals.any((s) => s.text.contains('Text:') || s.text.contains('Scene:')))) {
        ctxBuf.writeln('ON-DEVICE PHOTO OCR & VISUAL LABELS (${photoSignals.length} photos):');
        for (final pSig in photoSignals.take(6)) {
          final pTime = pSig.tStart.add(cfg.utcOffset);
          ctxBuf.writeln('  * ${_formatLocalDate(pTime)} ${hhmm(pTime)}: ${pSig.text}');
        }
      }

      if (answer.focus == null &&
          liveGpsNote == null &&
          !_isBroadTimelineQuery(q) &&
          !_isGreetingOrMetaQuery(q) &&
          !_isDateOrTimeQuery(q) &&
          !_isPhotoContentQuery(q)) {
        ctxBuf.writeln(
          'MATCH STATUS: No exact record matched "$question" in the user\'s timeline. '
          'Tell the user honestly you could not find "$question" in their saved moments, and mention their latest verified moment below.',
        );
      }

      if (answer.focus != null && !q.contains('summar')) {
        final f = answer.focus!;
        final l0 = f.start.add(cfg.utcOffset);
        final l1 = f.end.add(cfg.utcOffset);
        final dStr = _formatLocalDate(l0);
        if (f.cancelled) {
          cancelledTitles.add(f.title.toLowerCase());
          ctxBuf.writeln('- [SKIPPED — DID NOT HAPPEN] $dStr, ${hhmm(l0)}–${hhmm(l1)}: ${f.title} (cancelled by your message)');
        } else {
          ctxBuf.writeln('- [VERIFIED] $dStr, ${hhmm(l0)}–${hhmm(l1)}: ${f.title}${f.placeName != null ? ' at ${f.placeName}' : ''}');
          for (final s in f.observed.take(6)) {
            if (s.text.trim().isNotEmpty) {
              ctxBuf.writeln('  * ${hhmm(s.tStart.add(cfg.utcOffset))}: ${s.text}');
            }
          }
        }
      }

      final timeline = answer.items.isNotEmpty
          ? answer.items
          : (result != null ? buildTimeline(result) : const <TimelineItem>[]);
      for (final it in timeline.take(10)) {
        final l0 = it.start.add(cfg.utcOffset);
        final l1 = it.end.add(cfg.utcOffset);
        final dStr = _formatLocalDate(l0);
        if (it.cancelled) {
          cancelledTitles.add(it.title.toLowerCase());
          ctxBuf.writeln('- [SKIPPED — DID NOT HAPPEN] $dStr, ${hhmm(l0)}–${hhmm(l1)}: ${it.title}');
        } else if (it.layer == Layer.evidence) {
          ctxBuf.writeln('- [VERIFIED] $dStr, ${hhmm(l0)}–${hhmm(l1)}: ${it.title} (${it.subtitle})');
        } else {
          ctxBuf.writeln('- [ESTIMATED BRIDGE — NOT DIRECTLY RECORDED] $dStr, ${hhmm(l0)}–${hhmm(l1)}: ${it.title}');
        }
      }

      const systemRules =
          'You are Smriti, a warm, strictly factual on-device AI memory companion talking TO the user. '
          'ALWAYS address the user as "you" (NEVER say "I visited" or "I went" — always say "You visited"). '
          'Answer warmly and concisely in 2-3 clear sentences using ONLY the exact dates, live GPS, OCR text, places, and events explicitly listed in VERIFIED CONTEXT. '
          'NEVER invent dates, months, meals (lunch/dinner), historical trivia, or visual guesses not in OCR/Scene labels. '
          'NEVER claim a [SKIPPED — DID NOT HAPPEN] plan occurred — explicitly say it was skipped. '
          'Keep [ESTIMATED BRIDGE] items clearly labeled as estimated.';

      final userPrompt = '''VERIFIED CONTEXT (exact device clock, live GPS, OCR & chronological timeline):
$ctxBuf
USER QUESTION: $question
WARM FACTUAL REPLY TO USER:''';

      final sw = Stopwatch()..start();
      final fullBuf = StringBuffer();
      var approxTokens = 0;
      final session = ChatSession(engine, systemPrompt: systemRules);
      await for (final chunk in session.create(
        [LlamaTextContent(userPrompt)],
        params: const GenerationParams(
          temp: 0.14,
          topK: 16,
          topP: 0.85,
          penalty: 1.15,
          maxTokens: 140,
          stopSequences: ['USER QUESTION:', 'VERIFIED CONTEXT', '\n\nUser:'],
        ),
      )) {
        if (myEpoch != _genEpoch) return;
        final text = chunk.choices.firstOrNull?.delta.content;
        if (text != null && text.isNotEmpty) {
          fullBuf.write(text);
          approxTokens += (text.trim().isEmpty ? 1 : text.trim().split(RegExp(r'\s+')).length);
          final sec = sw.elapsedMilliseconds / 1000.0;
          if (sec > 0.2) lastTokensPerSec = (approxTokens * 1.3) / sec;
          yield text;
        }
      }

      // Post-generation hallucination guard — if Pass 1 slipped, retry ONCE strictly on the SAME active AI Brain!
      final generated = fullBuf.toString().trim();
      if (hasHallucination(
        generated: generated,
        contextText: ctxBuf.toString(),
        cancelledTitles: cancelledTitles,
        question: question,
      )) {
        final retryBuf = StringBuffer();
        final strictSession = ChatSession(
          engine,
          systemPrompt:
              'Rewrite the following verified facts in 2 warm, natural sentences addressing the user as "you". '
              'Keep every date, time, and place 100% identical to the verified facts. Add nothing else.',
        );
        await for (final chunk in strictSession.create(
          [LlamaTextContent('USER ASKED: $question\nVERIFIED FACTS:\n$groundedFallback\nNATURAL REPLY:')],
          params: const GenerationParams(
            temp: 0.0,
            topK: 8,
            topP: 0.80,
            penalty: 1.12,
            maxTokens: 120,
            stopSequences: ['USER ASKED:', 'VERIFIED FACTS:'],
          ),
        )) {
          if (myEpoch != _genEpoch) return;
          final text = chunk.choices.firstOrNull?.delta.content;
          if (text != null && text.isNotEmpty) retryBuf.write(text);
        }
        final retryText = retryBuf.toString().trim();
        final retryClean = retryText.isNotEmpty &&
            !hasHallucination(
              generated: retryText,
              contextText: '$ctxBuf\n$groundedFallback',
              cancelledTitles: cancelledTitles,
              question: question,
            );
        yield '\u0000REPLACE:${retryClean ? retryText : groundedFallback}';
      }
    } catch (_) {
      yield '\u0000REPLACE:${(liveGpsNote != null && liveGpsNote.isNotEmpty) ? liveGpsNote : _buildInstantAnswer(question: question, answer: answer, cfg: cfg, result: result)}';
    } finally {
      if (myEpoch == _genEpoch) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  /// Deterministic hallucination, invented-month, pronoun & photo-lie safety guard
  /// protecting all local weights (SmolLM2 360M, Qwen2.5 0.5B, Qwen2.5 1.5B).
  @visibleForTesting
  static bool hasHallucination({
    required String generated,
    required String contextText,
    required List<String> cancelledTitles,
    String question = '',
  }) {
    final trimmed = generated.trim();
    if (trimmed.length < 10) return true;
    final genLower = trimmed.toLowerCase();
    final qClean = question.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
    final gClean = genLower.replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
    if (qClean.isNotEmpty && (gClean == qClean || (gClean.startsWith(qClean) && gClean.length < qClean.length + 14))) {
      return true;
    }
    final ctxLower = contextText.toLowerCase();

    // Catch first-person confusion ("I visited Pitampura" instead of "You visited Pitampura")
    if (RegExp(r'(^|[.!?]\s+)i\s+(visited|went|took|attended|saw|had|skipped)\b').hasMatch(genLower)) {
      return true;
    }

    // Catch robotic prompt leakage / meta-refusal babble
    const roboticPhrases = [
      'no explicit mentions of',
      'based on the given timeline',
      'the timeline indicates',
      'visually appealing',
      'captured scenes',
      'brief period of observation',
    ];
    if (roboticPhrases.any(genLower.contains)) {
      return true;
    }

    // Catch invented months (e.g. Qwen guessing "May 14th" when May is NOT in context!)
    const months = [
      ('january', 'jan'),
      ('february', 'feb'),
      ('march', 'mar'),
      ('april', 'apr'),
      ('may', 'may'),
      ('june', 'jun'),
      ('july', 'jul'),
      ('august', 'aug'),
      ('september', 'sep'),
      ('october', 'oct'),
      ('november', 'nov'),
      ('december', 'dec'),
    ];
    for (final (fullM, shortM) in months) {
      if (RegExp('\\b($fullM|$shortM)\\b').hasMatch(genLower) &&
          !RegExp('\\b($fullM|$shortM)\\b').hasMatch(ctxLower)) {
        return true;
      }
    }

    const forbiddenIfAbsent = [
      ('dinner', 'dinner'),
      ('lunch', 'lunch'),
      ('brunch', 'brunch'),
      ('breakfast', 'breakfast'),
      ('workout', 'workout'),
      ('exercising', 'exercis'),
    ];
    for (final (word, ctxStem) in forbiddenIfAbsent) {
      if (RegExp('\\b$word\\b').hasMatch(genLower) && !ctxLower.contains(ctxStem)) {
        return true;
      }
    }

    const genericTimeWords = {
      'evening', 'morning', 'afternoon', 'night', 'session', 'today',
      'tonight', 'daily', 'weekly', 'class', 'plan', 'the', 'and', 'for', 'with',
    };
    final ackSkip = genLower.contains('skip') ||
        genLower.contains('cancel') ||
        genLower.contains('didn\'t') ||
        genLower.contains('did not') ||
        genLower.contains('nahi') ||
        genLower.contains('miss');

    for (final ct in cancelledTitles) {
      final keys = RegExp(r'[a-z0-9]+')
          .allMatches(ct.toLowerCase())
          .map((m) => m.group(0)!)
          .where((w) => w.length >= 3 && !genericTimeWords.contains(w))
          .toList();
      if (keys.any((k) => RegExp('\\b$k\\b').hasMatch(genLower)) && !ackSkip) {
        return true;
      }
    }
    return false;
  }

  /// Generates a crisp, strictly factual on-device AI analysis over a SINGLE moment
  /// (whether dropped manually as Voice/Note/Check-In/Doc/Photo OR auto-fetched!).
  /// Uses the active local LLM when loaded (with hallucination guard) or instant factual analysis.
  Stream<String> analyzeSingleMoment({
    required Event ev,
    required EngineConfig cfg,
  }) async* {
    final myEpoch = ++_genEpoch;
    _generating = true;
    notifyListeners();
    try {
      final offset = cfg.utcOffset;
      final l0 = ev.start.add(offset);
      final dateStr = _formatLocalDate(l0);
      final fallback = buildInstantMomentAnalysis(ev, dateStr, offset);
      final engine = _engine;
      if (engine == null) {
        yield fallback;
        return;
      }

      final ctxBuf = StringBuffer()
        ..writeln('DATE: $dateStr, ${hhmm(l0)}–${hhmm(ev.end.add(offset))}')
        ..writeln('MOMENT: ${ev.title}${ev.cancelled ? ' [SKIPPED — DID NOT HAPPEN]' : ''}')
        ..writeln('PLACE: ${ev.placeName ?? 'Not tagged'}')
        ..writeln('PROOF SCORE: ${(ev.confidence * 100).round()}% (${ev.evidence.length} signals)');
      for (final s in ev.evidence.take(8)) {
        ctxBuf.writeln('- [${s.type.name}] ${hhmm(s.tStart.add(offset))}: ${s.text}');
      }

      const sysRules =
          'You are Smriti, an on-device personal memory analyst talking TO the user ("you"). '
          'Write a crisp, insightful 2-sentence analysis summarizing what happened in this specific moment, '
          'highlighting key details (text read via OCR, voice note, document, place, or message) using ONLY the listed facts. '
          'Never invent extra details, dates, meals, or visual guesses not in the record.';

      final prompt = '''RECORD:
$ctxBuf
CONCISE AI ANALYSIS FOR USER:''';

      final full = StringBuffer();
      final session = ChatSession(engine, systemPrompt: sysRules);
      await for (final chunk in session.create(
        [LlamaTextContent(prompt)],
        params: const GenerationParams(
          temp: 0.15,
          topK: 16,
          topP: 0.85,
          penalty: 1.15,
          maxTokens: 110,
          stopSequences: ['RECORD:', '\n\nUser:'],
        ),
      )) {
        if (myEpoch != _genEpoch) return;
        final text = chunk.choices.firstOrNull?.delta.content;
        if (text != null && text.isNotEmpty) {
          full.write(text);
          yield text;
        }
      }

      if (hasHallucination(
        generated: full.toString().trim(),
        contextText: ctxBuf.toString(),
        cancelledTitles: ev.cancelled ? [ev.title.toLowerCase()] : const [],
      )) {
        yield '\u0000REPLACE:$fallback';
      }
    } catch (_) {
      final offset = cfg.utcOffset;
      yield '\u0000REPLACE:${buildInstantMomentAnalysis(ev, _formatLocalDate(ev.start.add(offset)), offset)}';
    } finally {
      if (myEpoch == _genEpoch) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  /// Instant zero-hallucination AI Analysis tailored to ALL 8 signal types (Voice, Note,
  /// Check-In, Document/PDF/PPT, Photo/OCR, Message, Calendar, App Activity).
  static String buildInstantMomentAnalysis(Event ev, String dateStr, Duration offset) {
    final pct = (ev.confidence * 100).round();
    final placeBit = ev.placeName != null ? ' at ${ev.placeName}' : '';
    if (ev.cancelled) {
      return 'Reality Check ($dateStr): Calendar scheduled "${ev.title}"$placeBit, but later evidence confirmed it was skipped.';
    }
    final ocrReads = ev.observed
        .map((e) => e.text)
        .where((t) => t.contains('Reads:') || t.contains('Scene:'))
        .toList();
    if (ocrReads.isNotEmpty) {
      return 'AI Vision ($dateStr$placeBit): ${ocrReads.first}';
    }
    final voice = ev.evidence.where((e) => e.type == SourceType.voiceNote).firstOrNull;
    if (voice != null) {
      return 'AI Voice Note ($dateStr$placeBit): Recorded "${voice.text}" ($pct% heuristic proof) — playable directly on your timeline & searchable in Ask.';
    }
    final doc = ev.evidence.where((e) => e.type == SourceType.document).firstOrNull;
    if (doc != null) {
      return 'AI Document ($dateStr$placeBit): Linked "${doc.text}" — indexed privately on-device; tap to open in your preferred viewer.';
    }
    final msg = ev.evidence.where((e) => e.type == SourceType.message).firstOrNull;
    if (msg != null) {
      final snippet = msg.text.length > 90 ? '${msg.text.substring(0, 90)}…' : msg.text;
      return 'AI Note & Message ($dateStr$placeBit): "$snippet" — cross-checked against your schedule for Reality Checks.';
    }
    final appEv = ev.evidence.where((e) => e.type == SourceType.appActivity).firstOrNull;
    if (appEv != null) {
      return 'AI App Activity ($dateStr): Logged "${appEv.text}" — stitched chronologically with nearby moments.';
    }
    final mediaCnt = ev.evidence.where((e) => e.type == SourceType.photo || e.type == SourceType.screenshot).length;
    if (mediaCnt > 0) {
      return 'AI Photo Cluster ($dateStr$placeBit): Grouped $mediaCnt photo${mediaCnt == 1 ? '' : 's'} ($pct% proof) — tap any thumbnail to zoom & run on-device OCR.';
    }
    if (ev.evidence.any((e) => e.type == SourceType.location)) {
      return 'AI Place Visit ($dateStr): Verified stop${placeBit.isEmpty ? '' : placeBit} ($pct% heuristic proof · ${ev.evidence.length} signal${ev.evidence.length == 1 ? '' : 's'}).';
    }
    return 'AI Schedule & Record ($dateStr$placeBit): "${ev.title}" logged with $pct% heuristic clarity across ${ev.evidence.length} signal${ev.evidence.length == 1 ? '' : 's'}.';
  }

  /// Generates a crisp day or trip story summary with strict grounding & guard.
  Stream<String> summarizeTimeline({
    required String scopeLabel,
    required List<TimelineItem> items,
    required List<Conflict> conflicts,
    required EngineConfig cfg,
  }) async* {
    final myEpoch = ++_genEpoch;
    _generating = true;
    notifyListeners();
    try {
      final fallback = _buildInstantBrief(
        scopeLabel: scopeLabel,
        items: items,
        conflicts: conflicts,
        cfg: cfg,
      );
      final engine = _engine;
      if (engine == null) {
        yield fallback;
        return;
      }

      final buf = StringBuffer();
      final cancelledTitles = <String>[];
      for (final it in items.take(12)) {
        if (it.cancelled) {
          cancelledTitles.add(it.title.toLowerCase());
          buf.writeln('- [SKIPPED — DID NOT HAPPEN] ${hhmm(it.start.add(cfg.utcOffset))} ${it.title}');
        } else if (it.layer == Layer.evidence) {
          buf.writeln('- [VERIFIED] ${hhmm(it.start.add(cfg.utcOffset))} ${it.title}');
        } else {
          buf.writeln('- [ESTIMATED BRIDGE] ${hhmm(it.start.add(cfg.utcOffset))} ${it.title}');
        }
      }
      const sysRules =
          'You are Smriti, a strictly factual on-device memory companion. '
          'Write a warm 2-3 sentence recap using ONLY listed events. '
          'Never invent meals or claim a [SKIPPED — DID NOT HAPPEN] plan occurred.';
      final prompt = '''SCOPE: "$scopeLabel" (${conflicts.length} reality checks)
MOMENTS:
$buf
FACTUAL RECAP:''';

      final full = StringBuffer();
      final session = ChatSession(engine, systemPrompt: sysRules);
      await for (final chunk in session.create(
        [LlamaTextContent(prompt)],
        params: const GenerationParams(
          temp: 0.15,
          topK: 20,
          topP: 0.85,
          penalty: 1.15,
          maxTokens: 130,
          stopSequences: ['MOMENTS:', 'SCOPE:'],
        ),
      )) {
        if (myEpoch != _genEpoch) return;
        final text = chunk.choices.firstOrNull?.delta.content;
        if (text != null && text.isNotEmpty) {
          full.write(text);
          yield text;
        }
      }
      if (hasHallucination(
        generated: full.toString().trim(),
        contextText: buf.toString(),
        cancelledTitles: cancelledTitles,
      )) {
        yield '\u0000REPLACE:$fallback';
      }
    } catch (_) {
      yield _buildInstantBrief(scopeLabel: scopeLabel, items: items, conflicts: conflicts, cfg: cfg);
    } finally {
      if (myEpoch == _genEpoch) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  String _buildInstantAnswer({
    required String question,
    required QueryAnswer answer,
    required EngineConfig cfg,
    EngineResult? result,
  }) {
    final q = question.toLowerCase().trim();
    final offset = cfg.utcOffset;
    final nowLocal = DateTime.now().toUtc().add(offset);
    final events = result?.events ?? const <Event>[];
    final inferred = result?.inferred ?? const <InferredEvent>[];
    final conflicts = result?.conflicts ?? const <Conflict>[];

    if (_isGreetingOrMetaQuery(q)) {
      final latestPlace = events.where((e) => !e.cancelled && e.placeName != null).lastOrNull;
      final placeBit = latestPlace != null
          ? ' Your latest recorded stop is ${latestPlace.placeName} (${hhmm(latestPlace.start.add(offset))}).'
          : '';
      return 'Hey! I\'m Smriti, your private on-device memory assistant. Today is ${_formatLocalDate(nowLocal)}.'
          '$placeBit\n\n'
          'I\'ve woven ${events.length} verified moment${events.length == 1 ? '' : 's'}'
          '${inferred.isNotEmpty ? ' and ${inferred.length} estimated bridge${inferred.length == 1 ? '' : 's'}' : ''} on your phone. '
          'Ask me "Where am I right now?", "Summarize today", or "Places I visited"!';
    }

    if (_isDateOrTimeQuery(q)) {
      final uniqueDays = events
          .map((e) => _formatLocalDate(e.start.add(offset)))
          .toSet()
          .take(5)
          .join(' · ');
      return 'Today is ${_formatLocalDate(nowLocal)} (${hhmm(nowLocal)}).\n\n'
          '${uniqueDays.isNotEmpty ? 'Your saved timeline covers: $uniqueDays.' : 'No moments saved yet — sync your phone to begin your timeline!'}';
    }

    if (_isPhotoContentQuery(q)) {
      final photoEvents = events
          .where((e) => e.evidence.any((s) => s.type == SourceType.photo || s.type == SourceType.screenshot))
          .toList();
      if (photoEvents.isEmpty) {
        return 'I don\'t see any synced photos in your timeline yet. Tap Sync in Vault to weave your last 24h gallery photos with on-device OCR & Vision!';
      }
      final scannedInsights = <String>[];
      for (final ev in photoEvents) {
        final d = _formatLocalDate(ev.start.add(offset));
        for (final s in ev.evidence) {
          if (s.text.contains('Reads:') || s.text.contains('Scene:')) {
            scannedInsights.add('• $d, ${hhmm(s.tStart.add(offset))} — ${s.text}');
          }
        }
      }
      if (scannedInsights.isNotEmpty) {
        return 'Here\'s what Smriti\'s on-device OCR & Vision read and spotted inside your photos:\n\n'
            '${scannedInsights.take(5).join('\n')}\n\n'
            'Tap any Verified Moment card below to open the full-screen photo preview.';
      }
      final summary = photoEvents.take(4).map((e) {
        final cnt = e.evidence.where((s) => s.type == SourceType.photo || s.type == SourceType.screenshot).length;
        final d = _formatLocalDate(e.start.add(offset));
        final p = e.placeName != null ? ' at ${e.placeName}' : '';
        return '• $d, ${hhmm(e.start.add(offset))} — ${e.title} ($cnt photo${cnt == 1 ? '' : 's'}$p)';
      }).join('\n');
      return 'These photos haven\'t been scanned by on-device OCR yet (I never guess what\'s inside unscanned images!). '
          'Metadata recorded:\n\n$summary\n\n'
          'Tap any photo thumbnail on Story to preview & run on-device OCR + Vision right now.';
    }

    if (q.contains('location') ||
        q.contains('where am i') ||
        q.contains('where was i') ||
        q.contains('places') ||
        q.contains('kahan') ||
        q.contains('kidhar')) {
      final located = events.where((e) => !e.cancelled && e.placeName != null).toList();
      if (located.isNotEmpty) {
        final latest = located.last;
        final t0 = hhmm(latest.start.add(offset));
        final t1 = hhmm(latest.end.add(offset));
        final unique = located.map((e) => e.placeName!).toSet().take(5).join(' · ');
        return 'Your latest verified stop was ${latest.placeName} during "${latest.title}" ($t0–$t1, ${(latest.confidence * 100).round()}% verified).\n\n'
            'Places woven into your timeline: $unique.';
      }
    }

    if (q.contains('conflict') ||
        q.contains('contradiction') ||
        q.contains('mismatch') ||
        q.contains('changed') ||
        q.contains('reality check') ||
        q.contains('wrong')) {
      if (conflicts.isEmpty) {
        return 'Everything lines up! Your plans, photos, messages, and places all agree with zero mismatches.';
      }
      final active = conflicts.where((c) => c.userOverride == null).length;
      final preview = conflicts.take(2).map((c) => '• ${c.description}').join('\n');
      return 'Smriti caught ${conflicts.length} Reality Check${conflicts.length == 1 ? '' : 's'} '
          '($active awaiting your call):\n$preview\n\nTap any Reality Check in Galaxy to confirm what really happened.';
    }

    if (q.contains('inferred') || q.contains('estimated') || q.contains('gap') || q.contains('travel') || q.contains('missing')) {
      if (inferred.isEmpty) {
        return 'No estimated bridges were needed — every stretch of your timeline is backed directly by your phone signals.';
      }
      final list = inferred.take(3).map((i) => '• ${i.title} (${(i.confidence * 100).round()}% estimated)').join('\n');
      return 'Smriti filled ${inferred.length} unrecorded gap${inferred.length == 1 ? '' : 's'} separately from your verified moments:\n$list';
    }

    if (q.contains('summar') ||
        q.contains('recap') ||
        q.contains('overview') ||
        q.contains('my day') ||
        q.contains('my week') ||
        q.contains('my trip') ||
        q.contains('what did i do')) {
      final verified = events.where((e) => !e.cancelled).toList();
      final skipped = events.where((e) => e.cancelled).toList();
      if (verified.isNotEmpty) {
        final highlights = verified.take(5).map((e) {
          final place = e.placeName != null && !e.title.toLowerCase().contains(e.placeName!.toLowerCase())
              ? ' · ${e.placeName}'
              : '';
          return '• ${hhmm(e.start.add(offset))} — ${e.title}$place';
        }).join('\n');
        final extra = StringBuffer();
        if (skipped.isNotEmpty) {
          extra.write('\n\nSkipped plan: ${skipped.map((e) => e.title).join(', ')}.');
        }
        if (inferred.isNotEmpty) {
          extra.write('\nEstimated separately: ${inferred.length} unrecorded commute/routine bridge${inferred.length == 1 ? '' : 's'}.');
        }
        return 'Your day in order (${verified.length} verified moments):\n$highlights$extra';
      }
    }

    if (answer.focus != null) {
      final focus = answer.focus!;
      final t0 = hhmm(focus.start.add(offset));
      final t1 = hhmm(focus.end.add(offset));
      final pct = (focus.confidence * 100).round();
      final placeStr = focus.placeName != null ? ' at ${focus.placeName}' : '';
      final buf = StringBuffer();

      final isHinglish = RegExp(r'\b(kya|hua|tha|kahan|kidhar|kab|kaise|mera|gaya|hue)\b').hasMatch(q);

      if (focus.cancelled) {
        if (isHinglish) {
          buf.write('Haan — "${focus.title}" ($t0–$t1$placeStr) cancel ho gaya tha aapke baad ke message ke hisaab se.');
        } else {
          buf.write('Yes — "${focus.title}" ($t0–$t1$placeStr) was marked as skipped based on your later message.');
        }
        return buf.toString().trim();
      } else {
        buf.write('Here\'s what Smriti verified for "${focus.title}" ($t0–$t1$placeStr · $pct% proof):');
        final steps = focus.observed.take(6).toList();
        if (steps.isNotEmpty) {
          buf.write('\n');
          for (final s in steps) {
            buf.write('\n• ${hhmm(s.tStart.add(offset))} — ${s.text}');
          }
        }
      }

      final infItems = answer.items.where((i) => i.layer == Layer.inferred).toList();
      if (infItems.isNotEmpty) {
        final gap = infItems.first;
        buf.write('\n\nEstimated separately (not directly recorded): ${gap.title} '
            '(${hhmm(gap.start.add(offset))}–${hhmm(gap.end.add(offset))}).');
      }
      return buf.toString().trim();
    }

    if (events.isNotEmpty) {
      final latest = events.last;
      final latestDate = _formatLocalDate(latest.start.add(offset));
      return 'I couldn\'t find anything matching "$question" in your saved timeline (${events.length} verified moment${events.length == 1 ? '' : 's'}). '
          'Your latest verified moment is "${latest.title}" on $latestDate at ${hhmm(latest.start.add(offset))}.\n\n'
          'I only answer from verified facts on your phone — try asking "Where am I right now?", "Summarize today", or "Places I visited".';
    }
    return 'Your memory vault is ready — sync your photos & calendar or capture a quick voice note to start asking!';
  }

  String _buildInstantBrief({
    required String scopeLabel,
    required List<TimelineItem> items,
    required List<Conflict> conflicts,
    required EngineConfig cfg,
  }) {
    final ev = items.where((i) => i.layer == Layer.evidence).toList();
    final inf = items.where((i) => i.layer == Layer.inferred).toList();
    final active = conflicts.where((c) => c.userOverride == null).length;
    final top = ev.take(3).map((e) => '${hhmm(e.start.add(cfg.utcOffset))} ${e.title}').join(' · ');

    final parts = <String>[
      'Verified highlights for $scopeLabel: ${ev.length} moment${ev.length == 1 ? '' : 's'}${top.isNotEmpty ? ' ($top)' : ''}.',
      if (inf.isNotEmpty)
        'Smriti also estimated ${inf.length} travel/routine bridge${inf.length == 1 ? '' : 's'} — kept clearly separate from direct proof.'
      else
        'Every period in this window is backed directly by recorded phone signals.',
      if (active > 0)
        '$active plan change${active == 1 ? '' : 's'} spotted in Reality Check — tap to confirm what really happened.'
      else
        'All schedules, places, and messages are consistent.',
    ];
    return parts.join('\n');
  }

  @override
  void dispose() {
    _bgPollTimer?.cancel();
    for (final t in _cancelTokens.values) {
      t.cancel();
    }
    _engine?.dispose();
    super.dispose();
  }
}
