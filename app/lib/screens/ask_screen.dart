import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/spotlight_anchors.dart';
import 'event_detail_screen.dart';
import 'models_screen.dart';

class _ChatTurn {
  final GlobalKey key = GlobalKey();
  final String question;
  String reply;
  final QueryAnswer answer;
  String mindLabel;
  bool streaming;

  _ChatTurn({
    required this.question,
    required this.reply,
    required this.answer,
    required this.mindLabel,
    this.streaming = false,
  });
}

/// Tab 2 · ASK — Full-Screen Multi-Turn Conversational Memory Chat.
/// Pins the newest question + Smriti answer cleanly at the top of view (never
/// auto-scrolling past its own prose!), throttles token flushes to 90 ms for
/// 120Hz zero-jank rendering, and splits Verified / Skipped / Estimated drawers.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatTurn> _turns = [];
  StreamSubscription<String>? _sub;
  Timer? _flushTimer;
  String _pendingBuf = '';
  bool _isStreaming = false;

  static const _realPhoneChips = [
    'Where am I right now?',
    'Summarize today',
    'Places I visited',
    'What photos did I take?',
  ];

  static const _presentationChips = [
    'Thursday presentation',
    'Gym cancel hua kya?',
    'Places I visited',
    'Summarize my day',
  ];

  static const _tripChips = [
    'Was scuba cancelled?',
    'Best sunset spot?',
    'Hampi highlights',
    'Summarize my trip',
  ];

  List<String> _chipsFor(LifeCacheProvider state) {
    if (state.showingTripStory) return _tripChips;
    if (state.showingPresentationStory) return _presentationChips;
    return _realPhoneChips;
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    _sub?.cancel();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _stopStreaming(LocalAiProvider ai) {
    _flushTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    ai.cancelGeneration();
    if (!mounted) return;
    setState(() {
      _isStreaming = false;
      if (_turns.isNotEmpty && _turns.last.streaming) {
        final t = _turns.last;
        t.reply = (t.reply + _pendingBuf).trim();
        _pendingBuf = '';
        if (t.reply.isEmpty) t.reply = t.answer.interpretation;
        t.streaming = false;
      }
    });
  }

  void _scrollToTurnTop(_ChatTurn turn) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = turn.key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      } else if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send(LifeCacheProvider state, LocalAiProvider ai, [String? preset]) async {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty || state.result == null) return;
    HapticFeedback.selectionClick();
    state.markJourneyStep('ask');
    _ctrl.clear();
    FocusScope.of(context).unfocus();
    _flushTimer?.cancel();
    _sub?.cancel();
    _pendingBuf = '';
    ai.cancelGeneration();

    // LIVE GPS FETCH: if user asks "Where am I right now?" / "my current location",
    // fetch a real-time active GPS fix first! If an Offline AI Brain is active,
    // pass the live GPS fix INTO the active AI Brain so it NEVER falls back to Instant Brain!
    String? liveGpsNote;
    if (LocalAiProvider.isLiveLocationQuery(q)) {
      final placeholderAns = answerQuery(state.result!, q, cfg: state.config);
      final liveTurn = _ChatTurn(
        question: q,
        reply: 'Fetching your live on-device GPS location…',
        answer: placeholderAns,
        mindLabel: ai.hasActiveModel ? ai.consumerEngineLabel : 'Live GPS · On-Device',
        streaming: true,
      );
      setState(() {
        _isStreaming = true;
        _turns.add(liveTurn);
      });
      _scrollToTurnTop(liveTurn);

      final freshLoc = await state.fetchAndSaveLiveLocation();
      if (!mounted) return;
      final offset = state.config.utcOffset;
      final nowLocal = DateTime.now().toUtc().add(offset);
      final updatedAns = answerQuery(state.result!, 'places', cfg: state.config);
      if (freshLoc != null) {
        final place = freshLoc.placeName ?? 'Current Spot';
        final alwaysOnTip = state.permStatus.backgroundLocation
            ? 'Always-On Timeline is active — your stops and routes are logged automatically.'
            : 'Tip: Enable "Allow all the time" location on Story or Vault so Smriti maintains your full timeline 24/7.';
        liveGpsNote = 'Right now (${hhmm(nowLocal)}), your live on-device GPS places you at $place. '
            'This verified stop was just saved onto your timeline. $alwaysOnTip';
      } else {
        final located = (state.result?.events ?? const <Event>[])
            .where((e) => !e.cancelled && e.placeName != null)
            .toList();
        if (located.isNotEmpty) {
          final last = located.last;
          liveGpsNote = 'Live GPS couldn\'t get a fresh fix right now (check that Location Services are ON). '
              'Your last verified stop on-device was ${last.placeName} at ${hhmm(last.start.add(offset))}.';
        } else {
          liveGpsNote = 'Location permission isn\'t granted yet (or GPS is turned off). '
              'Allow Location in Vault → Places (or enable "Allow all the time" on Story) and ask again!';
        }
      }

      if (!ai.hasActiveModel) {
        setState(() {
          _isStreaming = false;
          _turns[_turns.length - 1] = _ChatTurn(
            question: q,
            reply: liveGpsNote!,
            answer: updatedAns,
            mindLabel: 'Live GPS · Instant Brain',
            streaming: false,
          );
        });
        _scrollToTurnTop(_turns.last);
        return;
      }

      // Active AI Brain IS loaded -> stream its real grounded response using the live GPS fix!
      setState(() {
        _turns[_turns.length - 1] = _ChatTurn(
          question: q,
          reply: '',
          answer: updatedAns,
          mindLabel: ai.consumerEngineLabel,
          streaming: true,
        );
      });
    }

    final ans = answerQuery(state.result!, q, cfg: state.config);
    final _ChatTurn turn;
    if (liveGpsNote != null) {
      turn = _turns.last;
    } else {
      turn = _ChatTurn(
        question: q,
        reply: '',
        answer: ans,
        mindLabel: ai.consumerEngineLabel,
        streaming: true,
      );
      setState(() {
        _isStreaming = true;
        _turns.add(turn);
      });
      _scrollToTurnTop(turn);
    }

    // Throttle token flushes to ~11 Hz so 120Hz SurfaceFlinger never backs up during CPU LLM runs
    _flushTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (!mounted || _pendingBuf.isEmpty) return;
      setState(() {
        turn.reply += _pendingBuf;
        _pendingBuf = '';
      });
    });

    _sub = ai
        .synthesizeAnswer(
          question: q,
          answer: ans,
          cfg: state.config,
          result: state.result,
          liveGpsNote: liveGpsNote,
        )
        .listen(
      (chunk) {
        if (!mounted) return;
        if (chunk.startsWith('\u0000REPLACE:')) {
          _pendingBuf = '';
          setState(() {
            turn.reply = chunk.substring(9);
            turn.mindLabel = ai.hasActiveModel
                ? '${ai.activeSpec!.displayName} · AI (on-device)'
                : 'Instant Brain · Offline';
          });
        } else {
          _pendingBuf += chunk;
        }
      },
      onError: (_) {
        _flushTimer?.cancel();
        if (!mounted) return;
        setState(() {
          _isStreaming = false;
          turn.reply = (turn.reply + _pendingBuf).trim();
          _pendingBuf = '';
          if (turn.reply.isEmpty) turn.reply = turn.answer.interpretation;
          turn.streaming = false;
        });
      },
      onDone: () {
        _flushTimer?.cancel();
        if (!mounted) return;
        setState(() {
          _isStreaming = false;
          turn.reply = (turn.reply + _pendingBuf).trim();
          _pendingBuf = '';
          if (turn.reply.isEmpty) turn.reply = turn.answer.interpretation;
          turn.streaming = false;
        });
        _scrollToTurnTop(turn);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final ai = context.watch<LocalAiProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chips = _chipsFor(state);
    final inferredById = {
      for (final inf in state.result?.inferred ?? const <InferredEvent>[]) inf.id: inf,
    };

    return Column(
      children: [
        // Sleek top Offline Mind selector bar (Zero nerd jargon!)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  key: SpotlightAnchors.askMindPill,
                  borderRadius: BorderRadius.circular(HelixTokens.rPill),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ModelsScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? HelixTokens.bgGlass : Colors.white,
                      borderRadius: BorderRadius.circular(HelixTokens.rPill),
                      border: Border.all(
                        color: ai.hasActiveModel
                            ? HelixTokens.evidence.withValues(alpha: 0.55)
                            : HelixTokens.accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          ai.hasActiveModel ? Icons.auto_awesome_rounded : Icons.bolt_rounded,
                          size: 16,
                          color: ai.hasActiveModel ? HelixTokens.evidenceGlow : HelixTokens.accent,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            ai.consumerEngineLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                          ),
                        ),
                        Text(
                          ai.hasActiveModel ? 'Switch' : 'Upgrade Mind',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: HelixTokens.accent,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.chevron_right_rounded, size: 16, color: HelixTokens.accent),
                      ],
                    ),
                  ),
                ),
              ),
              if (state.showEvaluatorChrome) ...[
                const SizedBox(width: 8),
                const SmritiEvalBadge(topic: SmritiEvalTopic.askMemoryChat),
              ],
            ],
          ),
        ),

        // Chat stream OR warm zero-state with tap-to-ask prompts
        Expanded(
          child: _turns.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                HelixTokens.accent.withValues(alpha: 0.24),
                                HelixTokens.accentIndigo.withValues(alpha: 0.20),
                              ],
                            ),
                            border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.45)),
                          ),
                          child: const Icon(Icons.psychology_alt_rounded, size: 32, color: HelixTokens.accent),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Ask Anything About Your Life',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: cs.onSurface),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ask in English or Hinglish. Every answer runs privately on your phone and keeps Verified Moments separate from Estimated Bridges.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, height: 1.4, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          key: SpotlightAnchors.askChips,
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final q in chips)
                              ActionChip(
                                avatar: const Icon(Icons.auto_awesome_rounded, size: 15, color: HelixTokens.accent),
                                label: Text(q, style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700)),
                                onPressed: state.result == null ? null : () => _send(state, ai, q),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: _turns.length,
                  itemBuilder: (_, i) => _TurnBubble(
                    key: _turns[i].key,
                    turn: _turns[i],
                    utcOffset: state.config.utcOffset,
                    inferredById: inferredById,
                  ),
                ),
        ),

        // Quick horizontal suggestion strip once chatting
        if (_turns.isNotEmpty)
          SizedBox(
            key: SpotlightAnchors.askChips,
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: chips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(chips[i], style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                onPressed: state.result == null ? null : () => _send(state, ai, chips[i]),
              ),
            ),
          ),

        // Bottom composer bar
        SafeArea(
          top: false,
          child: Padding(
            key: SpotlightAnchors.askInputBar,
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(state, ai),
                    decoration: const InputDecoration(
                      hintText: 'Ask about your day or places...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_isStreaming)
                  IconButton.filled(
                    tooltip: 'Stop generating',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: HelixTokens.conflict,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _stopStreaming(ai),
                    icon: const Icon(Icons.stop_rounded, size: 22),
                  )
                else
                  IconButton.filled(
                    tooltip: 'Send question',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: HelixTokens.accent,
                      foregroundColor: HelixTokens.bgVoid,
                    ),
                    onPressed: state.result == null ? null : () => _send(state, ai),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 22),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TurnBubble extends StatefulWidget {
  final _ChatTurn turn;
  final Duration utcOffset;
  final Map<String, InferredEvent> inferredById;

  const _TurnBubble({
    super.key,
    required this.turn,
    required this.utcOffset,
    required this.inferredById,
  });

  @override
  State<_TurnBubble> createState() => _TurnBubbleState();
}

class _TurnBubbleState extends State<_TurnBubble> {
  bool _showAllVerified = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final turn = widget.turn;
    final utcOffset = widget.utcOffset;

    final verified = turn.answer.items
        .where((i) => i.layer == Layer.evidence && !i.cancelled)
        .toList();
    final skipped = turn.answer.items
        .where((i) => i.layer == Layer.evidence && i.cancelled)
        .toList();
    final estimated = turn.answer.items
        .where((i) => i.layer == Layer.inferred)
        .toList();
    final amberInk = isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309);
    final visibleVerified = _showAllVerified ? verified : verified.take(3).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // User bubble
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.80),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [HelixTokens.accentDeep, HelixTokens.accentIndigo],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                turn.question,
                style: const TextStyle(color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w600, height: 1.35),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Smriti assistant bubble
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? HelixTokens.bgGlass : Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 14, color: HelixTokens.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        turn.mindLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: HelixTokens.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: (turn.streaming ? HelixTokens.accent : HelixTokens.evidence).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                      ),
                      child: Text(
                        turn.streaming ? 'Writing...' : 'On-Device · Private',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: turn.streaming ? HelixTokens.accent : HelixTokens.evidence,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  turn.reply.isEmpty ? 'Thinking privately on-device...' : turn.reply,
                  style: TextStyle(fontSize: 13.8, height: 1.45, color: cs.onSurface),
                ),

                // Split Drawer 1: Verified Moments (shows top 3 cleanly + expandable pill!)
                if (verified.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    '✓ VERIFIED MOMENTS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                      color: HelixTokens.evidence,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final it in visibleVerified)
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: it.id)),
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 5),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: HelixTokens.evidence.withValues(alpha: isDark ? 0.12 : 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          children: [
                            Text(
                              hhmm(it.start.add(utcOffset)),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: HelixTokens.evidence),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                it.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurface),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${(it.confidence * 100).round()}%',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HelixTokens.evidence),
                            ),
                            const SizedBox(width: 3),
                            const Icon(Icons.chevron_right_rounded, size: 15, color: HelixTokens.evidence),
                          ],
                        ),
                      ),
                    ),
                  if (verified.length > 3)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                          minimumSize: const Size(0, 26),
                        ),
                        onPressed: () => setState(() => _showAllVerified = !_showAllVerified),
                        child: Text(
                          _showAllVerified ? 'Show fewer' : '+ ${verified.length - 3} more verified moments',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: HelixTokens.evidence),
                        ),
                      ),
                    ),
                ],

                // Split Drawer 2: Skipped Plans (strictly separated in coral + strikethrough)
                if (skipped.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '✕ SKIPPED PLANS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                      color: HelixTokens.conflict,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final it in skipped.take(3))
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: it.id)),
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 5),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: HelixTokens.conflict.withValues(alpha: isDark ? 0.12 : 0.07),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: HelixTokens.conflict.withValues(alpha: 0.38)),
                        ),
                        child: Row(
                          children: [
                            Text(
                              hhmm(it.start.add(utcOffset)),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: HelixTokens.conflict),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                it.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.lineThrough,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Skipped',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: HelixTokens.conflict),
                            ),
                            const SizedBox(width: 3),
                            const Icon(Icons.chevron_right_rounded, size: 15, color: HelixTokens.conflict),
                          ],
                        ),
                      ),
                    ),
                ],

                // Split Drawer 3: Estimated Bridges (clean From -> To route + tappable rationale)
                if (estimated.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '✦ ESTIMATED SEPARATELY (NOT DIRECT PROOF)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                      color: amberInk,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final it in estimated.take(3))
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _showEstimatedRationale(context, it, widget.inferredById[it.id]),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: HelixTokens.inferred.withValues(alpha: isDark ? 0.12 : 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.42)),
                        ),
                        child: Row(
                          children: [
                            Text(
                              hhmm(it.start.add(utcOffset)),
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: amberInk),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                it.title.replaceFirst('Travel: ', ''),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurface),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${(it.confidence * 100).round()}%',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: amberInk),
                            ),
                            const SizedBox(width: 5),
                            Icon(Icons.info_outline_rounded, size: 14, color: amberInk),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEstimatedRationale(
    BuildContext context,
    TimelineItem item,
    InferredEvent? inf,
  ) async {
    final cs = Theme.of(context).colorScheme;
    final pct = (item.confidence * 100).round();
    final t0 = hhmm(item.start.add(widget.utcOffset));
    final t1 = hhmm(item.end.add(widget.utcOffset));
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WHY SMRITI THINKS THIS · $pct%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: HelixTokens.inferred,
                ),
              ),
              const SizedBox(height: 8),
              Text(item.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cs.onSurface)),
              const SizedBox(height: 2),
              Text('$t0 – $t1', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
              Text(
                inf?.rationale ?? item.subtitle,
                style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurface),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: HelixTokens.inferred.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Honesty Promise: Estimated bridges are deduced from surrounding moments and hard-capped at 60%.',
                  style: TextStyle(fontSize: 12, height: 1.38, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
