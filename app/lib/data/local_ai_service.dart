import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum ModelTier { light, medium }

class LocalModelSpec {
  final String id;
  final ModelTier tier;
  final String name;
  final String quantization;
  final String license;
  final int sizeBytes;
  final String ramHint;
  final String summary;
  final String fileName;
  final String downloadUrl;

  const LocalModelSpec({
    required this.id,
    required this.tier,
    required this.name,
    required this.quantization,
    required this.license,
    required this.sizeBytes,
    required this.ramHint,
    required this.summary,
    required this.fileName,
    required this.downloadUrl,
  });

  String get sizeLabel {
    final mb = sizeBytes / (1024 * 1024);
    return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(2)} GB' : '${mb.round()} MB';
  }
}

/// Curated open-source GGUF models — both strictly under 2 GB and Apache-2.0.
const List<LocalModelSpec> kLocalModels = [
  LocalModelSpec(
    id: 'qwen25-0.5b-light',
    tier: ModelTier.light,
    name: 'Qwen2.5 0.5B Instruct',
    quantization: 'Q4_K_M (GGUF)',
    license: 'Apache-2.0',
    sizeBytes: 491400032, // 469 MB verified
    ramHint: '~1 GB RAM · Fast',
    summary: 'Lightweight on-device model for quick timeline Q&A and daily summaries on any modern Android phone.',
    fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf',
  ),
  LocalModelSpec(
    id: 'qwen25-1.5b-medium',
    tier: ModelTier.medium,
    name: 'Qwen2.5 1.5B Instruct',
    quantization: 'Q4_K_M (GGUF)',
    license: 'Apache-2.0',
    sizeBytes: 1117320736, // 1.04 GB verified
    ramHint: '~2 GB RAM · Balanced',
    summary: 'Medium on-device model (<2 GB) with stronger multi-event reasoning, conflict explanation, and rich narratives.',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf',
  ),
];

/// Manages on-demand in-app GGUF downloads (Light & Medium < 2 GB) and runs
/// 100% local offline inference via `llamadart` (llama.cpp).
class LocalAiProvider extends ChangeNotifier {
  final Dio _dio = Dio();

  final Map<String, bool> _downloaded = {};
  final Map<String, double> _progress = {};
  final Map<String, int> _receivedBytes = {};
  final Map<String, CancelToken> _cancelTokens = {};

  LlamaEngine? _engine;
  String? _activeModelId;
  bool _loadingModel = false;
  bool _generating = false;
  String? errorMessage;

  bool isDownloaded(String id) => _downloaded[id] ?? false;
  bool isDownloading(String id) => _cancelTokens.containsKey(id);
  double downloadProgress(String id) => _progress[id] ?? 0.0;
  int receivedBytes(String id) => _receivedBytes[id] ?? 0;

  String? get activeModelId => _activeModelId;
  bool get isModelLoading => _loadingModel;
  bool get isGenerating => _generating;
  bool get hasActiveModel => _engine != null && _activeModelId != null;

  LocalModelSpec? get activeSpec =>
      _activeModelId == null ? null : kLocalModels.where((m) => m.id == _activeModelId).firstOrNull;

  Future<Directory> _modelsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'models'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _modelFile(LocalModelSpec spec) async {
    final dir = await _modelsDir();
    return File(p.join(dir.path, spec.fileName));
  }

  /// Scan local storage for already-downloaded models.
  Future<void> refreshInstalled() async {
    try {
      for (final m in kLocalModels) {
        final f = await _modelFile(m);
        _downloaded[m.id] = await f.exists() && await f.length() > 10 * 1024 * 1024;
      }
      notifyListeners();
    } catch (_) {
      // Ignore in headless widget tests without path_provider platform channel.
    }
  }

  Future<void> downloadModel(LocalModelSpec spec) async {
    if (isDownloading(spec.id)) return;
    errorMessage = null;
    final token = CancelToken();
    _cancelTokens[spec.id] = token;
    _progress[spec.id] = 0.0;
    _receivedBytes[spec.id] = 0;
    notifyListeners();

    try {
      final target = await _modelFile(spec);
      final part = File('${target.path}.part');
      await _dio.download(
        spec.downloadUrl,
        part.path,
        cancelToken: token,
        deleteOnError: true,
        onReceiveProgress: (rec, total) {
          final denom = total > 0 ? total : spec.sizeBytes;
          _receivedBytes[spec.id] = rec;
          _progress[spec.id] = (rec / denom).clamp(0.0, 1.0);
          notifyListeners();
        },
      );
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      _downloaded[spec.id] = true;
      _progress[spec.id] = 1.0;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        errorMessage = 'Download cancelled for ${spec.name}.';
      } else {
        errorMessage = 'Download failed: ${e.message ?? e.type.name}';
      }
    } catch (e) {
      errorMessage = 'Download error: $e';
    } finally {
      _cancelTokens.remove(spec.id);
      notifyListeners();
    }
  }

  void cancelDownload(String id) {
    _cancelTokens[id]?.cancel('User cancelled');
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
    } catch (e) {
      errorMessage = 'Could not delete model: $e';
    }
    notifyListeners();
  }

  Future<void> loadModel(LocalModelSpec spec) async {
    if (!isDownloaded(spec.id)) {
      errorMessage = 'Download ${spec.name} first.';
      notifyListeners();
      return;
    }
    errorMessage = null;
    _loadingModel = true;
    notifyListeners();
    try {
      await unloadModel(notify: false);
      final f = await _modelFile(spec);
      _engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(f.path)),
      );
      _activeModelId = spec.id;
    } catch (e) {
      errorMessage = 'Could not load ${spec.name} on-device: $e';
      _engine = null;
      _activeModelId = null;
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

  /// Streams a grounded on-device answer strictly constrained to the retrieved
  /// DIRECT EVIDENCE and AI-INFERRED timeline items.
  ///
  /// Uses the loaded `llama.cpp` GGUF model (Qwen2.5 0.5B / 1.5B) when active;
  /// otherwise runs a zero-download deterministic on-device conversational +
  /// extractive synthesizer so BOTH specific timeline queries AND everyday
  /// natural messages ("hi", "where is my location", "summarize my week",
  /// "what conflicts do I have") get instant grounded replies (100% offline).
  Stream<String> synthesizeAnswer({
    required String question,
    required QueryAnswer answer,
    required EngineConfig cfg,
    EngineResult? result,
  }) async* {
    _generating = true;
    notifyListeners();
    try {
      final engine = _engine;
      if (engine == null) {
        final text = _buildInstantAnswer(
          question: question,
          answer: answer,
          cfg: cfg,
          result: result,
        );
        for (final word in text.split(' ')) {
          await Future<void>.delayed(const Duration(milliseconds: 12));
          yield '$word ';
        }
        return;
      }

      final ctxBuf = StringBuffer();
      for (final it in answer.items.take(8)) {
        final tag = it.layer == Layer.evidence ? 'DIRECT EVIDENCE' : 'AI-INFERRED';
        final t0 = hhmm(it.start.add(cfg.utcOffset));
        final t1 = hhmm(it.end.add(cfg.utcOffset));
        ctxBuf.writeln('- [$tag] $t0-$t1: ${it.title} (${(it.confidence * 100).round()}%) — ${it.subtitle}');
      }
      final prompt = '''You are LifeCache, a privacy-first on-device assistant.
Answer the user's question in 2-4 crisp sentences using ONLY the timeline items below.
RULES:
1. Never invent facts not listed below.
2. Explicitly distinguish what is DIRECT EVIDENCE vs what is AI-INFERRED.

Timeline context:
$ctxBuf
Question: $question
Answer:''';

      final session = ChatSession(engine);
      await for (final chunk in session.create([LlamaTextContent(prompt)])) {
        final text = chunk.choices.firstOrNull?.delta.content;
        if (text != null && text.isNotEmpty) {
          yield text;
        }
      }
    } catch (e) {
      yield '\n[Local AI error: $e]';
    } finally {
      _generating = false;
      notifyListeners();
    }
  }

  /// Streams a grounded on-device Daily Brief strictly separating verified
  /// DIRECT EVIDENCE events from AI-INFERRED gaps and unresolved conflicts.
  Stream<String> summarizeTimeline({
    required String scopeLabel,
    required List<TimelineItem> items,
    required List<Conflict> conflicts,
    required EngineConfig cfg,
  }) async* {
    _generating = true;
    notifyListeners();
    try {
      final engine = _engine;
      if (engine == null) {
        final text = _buildInstantBrief(
          scopeLabel: scopeLabel,
          items: items,
          conflicts: conflicts,
          cfg: cfg,
        );
        for (final word in text.split(' ')) {
          await Future<void>.delayed(const Duration(milliseconds: 12));
          yield '$word ';
        }
        return;
      }

      final buf = StringBuffer();
      for (final it in items.take(12)) {
        final tag = it.layer == Layer.evidence ? 'EVIDENCE' : 'INFERRED';
        buf.writeln('- [$tag] ${hhmm(it.start.add(cfg.utcOffset))} ${it.title} (${(it.confidence * 100).round()}%)');
      }
      final prompt = '''Summarize "$scopeLabel" in 3 concise bullet points for the user.
RULES: Only use facts below. Clearly label inferred gaps as inferred. Mention conflicts if any (${conflicts.length} detected).

Items:
$buf
Summary:''';

      final session = ChatSession(engine);
      await for (final chunk in session.create([LlamaTextContent(prompt)])) {
        final text = chunk.choices.firstOrNull?.delta.content;
        if (text != null && text.isNotEmpty) yield text;
      }
    } catch (e) {
      yield '\n[Local AI error: $e]';
    } finally {
      _generating = false;
      notifyListeners();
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

    // 1. Conversational greetings / help / identity
    if (RegExp(r'^(hi|hello|hey|yo|namaste|good morning|good evening|sup)\b').hasMatch(q) ||
        q.contains('who are you') ||
        q.contains('what can you do') ||
        q == 'help') {
      final evCount = result?.events.length ?? 0;
      final infCount = result?.inferred.length ?? 0;
      final confCount = result?.conflicts.length ?? 0;
      return 'Hi! I am LifeCache\'s 100% offline Local Engine. I currently track $evCount DIRECT EVIDENCE events, '
          '$infCount AI-INFERRED gaps, and $confCount detected conflicts on-device. '
          'Try asking "Where is my location?", "Summarize my timeline", "What conflicts do I have?", or ask about any place or event!';
    }

    // 2. Location / "Where is my location" / "Where was I" / places visited
    if (q.contains('location') ||
        q.contains('where am i') ||
        q.contains('where was i') ||
        q.contains('my place') ||
        q.contains('places') ||
        q.contains('gps')) {
      final events = result?.events ?? const <Event>[];
      final located = events
          .where((e) => !e.cancelled && (e.placeName != null || e.evidence.any((x) => x.geo != null)))
          .toList();
      if (located.isNotEmpty) {
        final latest = located.last;
        final place = latest.placeName ?? 'Observed GPS point';
        final gpsEv = latest.evidence.where((x) => x.geo != null).firstOrNull;
        final coords = gpsEv?.geo != null ? ' ${gpsEv!.geo}' : '';
        final t0 = hhmm(latest.start.add(offset));
        final t1 = hhmm(latest.end.add(offset));
        final uniquePlaces = located.map((e) => e.placeName).whereType<String>().toSet().take(5).join(', ');
        return 'DIRECT EVIDENCE latest verified location: $place$coords during "${latest.title}" ($t0–$t1, '
            'confidence ${(latest.confidence * 100).round()}%). '
            'Other observed places in your timeline: $uniquePlaces.';
      }
    }

    // 3. Conflicts / contradictions / mismatches
    if (q.contains('conflict') || q.contains('contradiction') || q.contains('mismatch') || q.contains('wrong')) {
      final conflicts = result?.conflicts ?? const <Conflict>[];
      if (conflicts.isEmpty) {
        return 'DIRECT EVIDENCE check: Zero contradictions detected in your current timeline.';
      }
      final active = conflicts.where((c) => c.userOverride == null).length;
      final top = conflicts.take(2).map((c) => c.description).join(' · ');
      return 'Detected ${conflicts.length} conflict(s) ($active active, ${conflicts.length - active} user-overridden). '
          'Top examples: $top. Open the Conflicts tab to inspect before/after times or override any policy.';
    }

    // 4. Inferred gaps / travel / missing periods
    if (q.contains('inferred') || q.contains('gap') || q.contains('travel') || q.contains('missing')) {
      final infs = result?.inferred ?? const <InferredEvent>[];
      if (infs.isEmpty) {
        return 'No AI-INFERRED gaps were needed for your current timeline — all periods are covered by DIRECT EVIDENCE.';
      }
      final top = infs.take(2).map((i) => '${i.title} (${(i.confidence * 100).round()}%)').join(', ');
      return 'AI-INFERRED layer (strictly separate from DIRECT EVIDENCE, capped at 60%): '
          '${infs.length} inferred gap(s) — $top. Tap any dashed amber ghost card on the Timeline to view its full rationale.';
    }

    // 5. Summary / today / recent / latest / schedule / timeline overview
    if (q.contains('summar') ||
        q.contains('overview') ||
        q.contains('today') ||
        q.contains('recent') ||
        q.contains('latest') ||
        q.contains('what did i do') ||
        q.contains('my day') ||
        q.contains('my week') ||
        q.contains('schedule')) {
      final events = result?.events ?? const <Event>[];
      if (events.isNotEmpty) {
        final recent = events.reversed.take(3).toList().reversed;
        final listStr = recent
            .map((e) => '"${e.title}" (${hhmm(e.start.add(offset))}, ${(e.confidence * 100).round()}%)')
            .join(', ');
        return 'DIRECT EVIDENCE summary (${events.length} verified events, ${result?.inferred.length ?? 0} AI-INFERRED gaps, '
            '${result?.conflicts.length ?? 0} conflicts): Recent highlights include $listStr.';
      }
    }

    // 6. Standard TF-IDF grounded retrieval answer
    if (answer.items.isNotEmpty) {
      final evItems = answer.items.where((i) => i.layer == Layer.evidence).toList();
      final infItems = answer.items.where((i) => i.layer == Layer.inferred).toList();
      final TimelineItem focus = answer.items.firstWhere(
        (i) => i.id == answer.focus?.id,
        orElse: () => answer.items.first,
      );
      final t0 = hhmm(focus.start.add(offset));
      final t1 = hhmm(focus.end.add(offset));
      final confPct = (focus.confidence * 100).round();

      final buf = StringBuffer();
      if (focus.cancelled) {
        buf.write('DIRECT EVIDENCE confirms "${focus.title}" ($t0–$t1) was CANCELLED ');
        buf.write('(${focus.subtitle}; confidence $confPct%). ');
      } else if (focus.layer == Layer.evidence) {
        buf.write('DIRECT EVIDENCE best match: "${focus.title}" from $t0 to $t1 ');
        buf.write('(confidence $confPct% — ${focus.subtitle}). ');
      } else {
        buf.write('AI-INFERRED match: "${focus.title}" ($t0–$t1, confidence $confPct%). ');
      }

      if (evItems.length > 1) {
        final others = evItems.where((e) => e.id != focus.id).take(2).map((e) => e.title).join(', ');
        buf.write('Related verified evidence: $others. ');
      }
      if (infItems.isNotEmpty) {
        final gap = infItems.first;
        buf.write('AI-INFERRED context (not direct evidence): ${gap.title} '
            '(${hhmm(gap.start.add(offset))}–${hhmm(gap.end.add(offset))}).');
      }
      return buf.toString().trim();
    }

    // 7. Smart fuzzy fallback across places/evidence when TF-IDF has 0 exact hits
    final events = result?.events ?? const <Event>[];
    final words = q.split(RegExp(r'[^a-z0-9]+')).where((w) => w.length >= 3).toSet();
    final fuzzy = events.where((e) {
      final hay = '${e.title} ${e.placeName ?? ''} ${e.evidence.map((x) => x.text).join(' ')}'.toLowerCase();
      return words.any((w) => hay.contains(w));
    }).toList();
    if (fuzzy.isNotEmpty) {
      final top = fuzzy.first;
      return 'DIRECT EVIDENCE partial match: "${top.title}" at ${top.placeName ?? 'recorded location'} '
          '(${hhmm(top.start.add(offset))}–${hhmm(top.end.add(offset))}, ${(top.confidence * 100).round()}% confidence).';
    }

    final latest = events.isNotEmpty ? events.last : null;
    if (latest != null) {
      return 'I couldn\'t find a direct event matching "$question" in your ${events.length} on-device events. '
          'Your latest verified memory is "${latest.title}" (${latest.placeName ?? 'on-device'}, ${hhmm(latest.start.add(offset))}). '
          'Try asking about your location, conflicts, summary, or any suggested chip above.';
    }
    return 'No events are loaded yet. Switch to Evaluation Mode in Settings or capture a memory with + Add Memory!';
  }

  String _buildInstantBrief({
    required String scopeLabel,
    required List<TimelineItem> items,
    required List<Conflict> conflicts,
    required EngineConfig cfg,
  }) {
    final ev = items.where((i) => i.layer == Layer.evidence).toList();
    final inf = items.where((i) => i.layer == Layer.inferred).toList();
    final activeConflicts = conflicts.where((c) => c.userOverride == null).toList();
    final topHighlights = ev.take(3).map((e) => '${hhmm(e.start.add(cfg.utcOffset))} ${e.title}').join(' · ');

    final buf = StringBuffer();
    buf.write('• DIRECT EVIDENCE ($scopeLabel): ${ev.length} verified event(s)');
    if (topHighlights.isNotEmpty) buf.write(' — $topHighlights');
    buf.write('.\n');
    if (inf.isNotEmpty) {
      buf.write('• AI-INFERRED GAPS: ${inf.length} transition/routine gap(s) bridged (kept strictly separate from evidence).\n');
    } else {
      buf.write('• AI-INFERRED GAPS: No unverified gaps needed for this view.\n');
    }
    if (activeConflicts.isNotEmpty) {
      buf.write('• CONFLICTS: ${activeConflicts.length} active contradiction(s) detected and resolved via trust hierarchy (tap Conflicts tab to override).');
    } else {
      buf.write('• CONFLICTS: All signals are consistent or user-resolved.');
    }
    return buf.toString();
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
