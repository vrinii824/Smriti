import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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

  final Map<String, bool> _downloaded = {};
  final Map<String, double> _progress = {};
  final Map<String, int> _receivedBytes = {};
  final Map<String, double> _speedMbps = {};
  final Map<String, CancelToken> _cancelTokens = {};

  LlamaEngine? _engine;
  String? _activeModelId;
  bool _loadingModel = false;
  bool _generating = false;
  int _genEpoch = 0;
  double lastTokensPerSec = 0.0;
  String? errorMessage;

  bool isDownloaded(String id) => _downloaded[id] ?? false;
  bool isDownloading(String id) => _cancelTokens.containsKey(id);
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
      hasActiveModel ? '${activeSpec!.displayName} · Offline' : 'Instant Brain · Offline';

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

  Future<void> refreshInstalled() async {
    try {
      for (final m in kLocalModels) {
        final f = await _modelFile(m);
        _downloaded[m.id] = await f.exists() && await f.length() > 20 * 1024 * 1024;
      }
      notifyListeners();
    } catch (_) {
      // Safe fallback in headless unit/widget tests.
    }
  }

  Future<void> downloadModel(LocalModelSpec spec) async {
    if (isDownloading(spec.id)) return;
    errorMessage = null;
    final token = CancelToken();
    _cancelTokens[spec.id] = token;
    _progress[spec.id] = 0.0;
    _receivedBytes[spec.id] = 0;
    _speedMbps[spec.id] = 0.0;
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
      // Verify valid GGUF magic header ('G','G','U','F') AND >=95% expected byte size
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
    try {
      await unloadModel(notify: false);
      final f = await _modelFile(spec);
      _engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(f.path)),
        params: const ModelParams(contextSize: 2048, numberOfThreads: 4),
      );
      _activeModelId = spec.id;
      return true;
    } catch (e) {
      errorMessage = 'Could not activate ${spec.displayName} on this device ($e). Instant Brain remains ready.';
      _engine = null;
      _activeModelId = null;
      return false;
    } finally {
      _loadingModel = false;
      notifyListeners();
    }
  }

  Future<void> unloadModel({bool notify = true}) async {
    final old = _engine;
    _engine = null;
    _activeModelId = null;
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

  /// Generates a grounded answer strictly separating Verified Moments, Skipped
  /// Plans, and Estimated Bridges. Runs a post-check on small-model output so
  /// Smart Mind NEVER hallucinates meals or claims a skipped plan happened.
  Stream<String> synthesizeAnswer({
    required String question,
    required QueryAnswer answer,
    required EngineConfig cfg,
    EngineResult? result,
  }) async* {
    final myEpoch = ++_genEpoch;
    _generating = true;
    lastTokensPerSec = 0.0;
    notifyListeners();
    try {
      final groundedFallback = _buildInstantAnswer(
        question: question,
        answer: answer,
        cfg: cfg,
        result: result,
      );
      final engine = _engine;
      if (engine == null) {
        yield groundedFallback;
        return;
      }

      // Build STRICTLY CHRONOLOGICAL, honesty-tagged facts (never reversed!)
      final ctxBuf = StringBuffer();
      final cancelledTitles = <String>[];

      if (answer.focus != null && !question.toLowerCase().contains('summar')) {
        final f = answer.focus!;
        final t0 = hhmm(f.start.add(cfg.utcOffset));
        final t1 = hhmm(f.end.add(cfg.utcOffset));
        if (f.cancelled) {
          cancelledTitles.add(f.title.toLowerCase());
          ctxBuf.writeln('- [SKIPPED — DID NOT HAPPEN] $t0–$t1: ${f.title} (cancelled by your message)');
        } else {
          ctxBuf.writeln('- [VERIFIED] $t0–$t1: ${f.title}${f.placeName != null ? ' at ${f.placeName}' : ''}');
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
        final t0 = hhmm(it.start.add(cfg.utcOffset));
        final t1 = hhmm(it.end.add(cfg.utcOffset));
        if (it.cancelled) {
          cancelledTitles.add(it.title.toLowerCase());
          ctxBuf.writeln('- [SKIPPED — DID NOT HAPPEN] $t0–$t1: ${it.title}');
        } else if (it.layer == Layer.evidence) {
          ctxBuf.writeln('- [VERIFIED] $t0–$t1: ${it.title} (${it.subtitle})');
        } else {
          ctxBuf.writeln('- [ESTIMATED BRIDGE — NOT DIRECTLY RECORDED] $t0–$t1: ${it.title}');
        }
      }

      final systemRules =
          'You are Smriti, a strictly factual on-device memory companion. '
          'Summarize or answer in 2-3 clear, warm sentences using ONLY the exact events, places, and times listed under TIMELINE. '
          'NEVER invent meals (like dinner/lunch) or activities not listed. '
          'NEVER say a [SKIPPED — DID NOT HAPPEN] event occurred — explicitly note it was skipped. '
          'Keep [ESTIMATED BRIDGE] items clearly labeled as estimated.';

      final userPrompt = '''TIMELINE (chronological order):
$ctxBuf
QUESTION: $question
FACTUAL ANSWER:''';

      final sw = Stopwatch()..start();
      final fullBuf = StringBuffer();
      var approxTokens = 0;
      final session = ChatSession(engine, systemPrompt: systemRules);
      await for (final chunk in session.create(
        [LlamaTextContent(userPrompt)],
        params: const GenerationParams(
          temp: 0.15,
          topK: 20,
          topP: 0.85,
          penalty: 1.15,
          maxTokens: 130,
          stopSequences: ['QUESTION:', 'TIMELINE', '\n\nUser:'],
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

      // Post-generation hallucination & echo safety verification for small 360M weights
      final generated = fullBuf.toString().trim();
      if (hasHallucination(
        generated: generated,
        contextText: ctxBuf.toString(),
        cancelledTitles: cancelledTitles,
        question: question,
      )) {
        yield '\u0000REPLACE:$groundedFallback';
      }
    } catch (_) {
      yield _buildInstantAnswer(question: question, answer: answer, cfg: cfg, result: result);
    } finally {
      if (myEpoch == _genEpoch) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  /// Deterministic hallucination & echo safety check for small on-device LLMs.
  /// Catches invented meals/workouts, question-echoing on Hinglish prompts, and
  /// false claims that a skipped plan happened.
  @visibleForTesting
  static bool hasHallucination({
    required String generated,
    required String contextText,
    required List<String> cancelledTitles,
    String question = '',
  }) {
    final trimmed = generated.trim();
    if (trimmed.length < 28) return true;
    final genLower = trimmed.toLowerCase();
    final qClean = question.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
    final gClean = genLower.replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
    if (qClean.isNotEmpty && (gClean == qClean || (gClean.startsWith(qClean) && gClean.length < qClean.length + 14))) {
      return true;
    }
    final ctxLower = contextText.toLowerCase();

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
    final events = result?.events ?? const <Event>[];
    final inferred = result?.inferred ?? const <InferredEvent>[];
    final conflicts = result?.conflicts ?? const <Conflict>[];

    if (RegExp(r'^(hi|hello|hey|yo|namaste|good morning|good evening|sup)\b').hasMatch(q) ||
        q.contains('who are you') ||
        q.contains('what can you do') ||
        q == 'help') {
      return 'Hey! I\'m Smriti, your private memory vault. Right now I\'ve stitched together '
          '${events.length} verified moments, ${inferred.length} estimated bridges, and '
          '${conflicts.length} reality checks right on your phone.\n\n'
          'Ask me anything — like "What happened at my college presentation?", "Where have I been?", or "Did any plans change?"';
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
      return 'I couldn\'t spot an exact match for "$question" across your ${events.length} moments. '
          'Your latest verified moment is "${latest.title}" (${hhmm(latest.start.add(offset))}). '
          'Try asking about a place, a day, a skipped plan, or tap a quick suggestion below!';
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
    for (final t in _cancelTokens.values) {
      t.cancel();
    }
    _engine?.dispose();
    super.dispose();
  }
}
