import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/depth_card.dart';
import '../ui/widgets/ghost_card.dart';
import 'event_detail_screen.dart';

/// Compulsory Feature #2 — 14-Day Daily Recap.
/// Inspect any of the past 14 days (or active story days) with clear events count,
/// places visited, total distance (km), and strict Evidence vs Inference separation.
class DailyRecapScreen extends StatefulWidget {
  const DailyRecapScreen({super.key});

  @override
  State<DailyRecapScreen> createState() => _DailyRecapScreenState();
}

class _DailyRecapScreenState extends State<DailyRecapScreen> {
  DateTime? _selectedDay;

  List<DateTime> _build14Days(LifeCacheProvider state) {
    final offset = state.config.utcOffset;
    final nowLocal = DateTime.now().toUtc().add(offset);
    final today = DateTime.utc(nowLocal.year, nowLocal.month, nowLocal.day);

    final set = <DateTime>{};
    for (var i = 0; i < 14; i++) {
      set.add(today.subtract(Duration(days: i)));
    }
    // Also include any loaded story days (e.g. Presentation Day / 7-Day Trip) so judges can inspect them!
    for (final ev in state.result?.events ?? const <Event>[]) {
      final l = ev.start.add(offset);
      set.add(DateTime.utc(l.year, l.month, l.day));
    }
    final list = set.toList()..sort((a, b) => b.compareTo(a)); // newest first
    return list;
  }

  String _dayChipLabel(DateTime d) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[d.weekday - 1]} ${d.day} ${mo[d.month - 1]}';
  }

  String _buildRecapText(DailyRecapSummary recap, Duration offset) {
    final buf = StringBuffer()
      ..writeln('Smriti Daily Recap — ${_dayChipLabel(recap.localDay)}')
      ..writeln(
        '${recap.verifiedEvents.length} verified events · ${recap.places.length} places · '
        '${recap.distanceKm.toStringAsFixed(1)} km',
      )
      ..writeln();
    if (recap.verifiedEvents.isNotEmpty) {
      buf.writeln('DIRECT EVIDENCE (Verified):');
      for (final ev in recap.verifiedEvents) {
        final t0 = hhmm(ev.start.add(offset));
        final t1 = hhmm(ev.end.add(offset));
        final place = ev.placeName != null ? ' @ ${ev.placeName}' : '';
        buf.writeln('  ✓ $t0–$t1 · ${ev.title}$place (${(ev.confidence * 100).round()}%)');
      }
      buf.writeln();
    }
    if (recap.estimatedGaps.isNotEmpty) {
      buf.writeln('INFERRED GAPS (Estimated ≤60%):');
      for (final inf in recap.estimatedGaps) {
        final t0 = hhmm(inf.start.add(offset));
        final t1 = hhmm(inf.end.add(offset));
        buf.writeln('  ✦ $t0–$t1 · ${inf.title} (${(inf.confidence * 100).round()}% estimated)');
      }
      buf.writeln();
    }
    if (recap.skippedEvents.isNotEmpty) {
      buf.writeln('SKIPPED PLANS:');
      for (final sk in recap.skippedEvents) {
        buf.writeln('  ✕ ${hhmm(sk.start.add(offset))} · ${sk.title}');
      }
    }
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final offset = state.config.utcOffset;
    final days = _build14Days(state);

    // Pick first day that has data by default, else today
    final activeDay = (_selectedDay != null && days.contains(_selectedDay))
        ? _selectedDay!
        : days.firstWhere(
            (d) => state.buildDailyRecap(d).verifiedEvents.isNotEmpty,
            orElse: () => days.first,
          );
    final recap = state.buildDailyRecap(activeDay);

    return Scaffold(
      appBar: AppBar(
        title: const Text('14-Day Daily Recap'),
        actions: [
          IconButton(
            tooltip: 'Copy Recap',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              final text = _buildRecapText(recap, offset);
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Daily Recap copied to clipboard!')),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Share Recap',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              state.signals.shareText(
                'Smriti Daily Recap · ${_dayChipLabel(activeDay)}',
                _buildRecapText(recap, offset),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // 14-Day horizontal date selector strip
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final d = days[i];
                final hasAny = state.buildDailyRecap(d).verifiedEvents.isNotEmpty;
                return ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasAny) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(color: HelixTokens.evidenceGlow, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        _dayChipLabel(d),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  selected: d == activeDay,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedDay = d);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Hero Summary Metrics Card (Events · Places · Distance km)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: isDark
                    ? const [Color(0xFF0E1B36), Color(0xFF0A1224)]
                    : const [Color(0xFFEEF5FF), Color(0xFFFFFFFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dayChipLabel(activeDay),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cs.onSurface),
                ),
                const SizedBox(height: 3),
                Text(
                  'Every line below separates Direct Evidence from Inferred Gaps.',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _metricBox(context, '${recap.verifiedEvents.length}', 'Events', HelixTokens.evidence),
                    const SizedBox(width: 8),
                    _metricBox(context, '${recap.places.length}', 'Places', HelixTokens.accent),
                    const SizedBox(width: 8),
                    _metricBox(context, '${recap.distanceKm.toStringAsFixed(1)} km', 'Distance', HelixTokens.inferred),
                  ],
                ),
                if (recap.places.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in recap.places)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: HelixTokens.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.place_rounded, size: 12.5, color: HelixTokens.accent),
                              const SizedBox(width: 4),
                              Text(p, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: cs.onSurface)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (recap.verifiedEvents.isEmpty && recap.estimatedGaps.isEmpty && recap.skippedEvents.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.calendar_today_outlined, size: 38, color: cs.onSurfaceVariant),
                  const SizedBox(height: 10),
                  Text(
                    'No moments recorded on ${_dayChipLabel(activeDay)}.',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap a day with an emerald dot above, or sync/record new moments.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else ...[
            // SECTION 1: DIRECT EVIDENCE
            Text(
              '✓ DIRECT EVIDENCE (${recap.verifiedEvents.length})',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
                color: HelixTokens.evidence,
              ),
            ),
            const SizedBox(height: 8),
            for (final ev in recap.verifiedEvents) ...[
              DepthCard(
                confidence: ev.confidence,
                liteMode: state.liteVisuals,
                semanticsLabel: 'Verified moment ${ev.title}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: ev.id)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${hhmm(ev.start.add(offset))} – ${hhmm(ev.end.add(offset))}'
                            '${ev.placeName != null ? ' · ${ev.placeName}' : ''}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HelixTokens.evidence),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ev.title,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(ev.confidence * 100).round()}%',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: HelixTokens.evidence),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

            // SECTION 2: INFERRED GAPS (STRICTLY SEPARATE)
            if (recap.estimatedGaps.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '✦ INFERRED GAPS — ESTIMATES ONLY (${recap.estimatedGaps.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309),
                ),
              ),
              const SizedBox(height: 8),
              for (final inf in recap.estimatedGaps) ...[
                GhostCard(
                  liteMode: state.liteVisuals,
                  semanticsLabel: 'Inferred gap ${inf.title}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${hhmm(inf.start.add(offset))} – ${hhmm(inf.end.add(offset))} · ${inf.kind.name.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                          Text(
                            '${(inf.confidence * 100).round()}% est.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(inf.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: cs.onSurface)),
                      const SizedBox(height: 2),
                      Text(inf.rationale, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],

            if (recap.skippedEvents.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '✕ SKIPPED / CANCELLED PLANS (${recap.skippedEvents.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: HelixTokens.conflict,
                ),
              ),
              const SizedBox(height: 8),
              for (final sk in recap.skippedEvents)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_busy_rounded, color: HelixTokens.conflict),
                    title: Text(
                      sk.title,
                      style: const TextStyle(decoration: TextDecoration.lineThrough, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${hhmm(sk.start.add(offset))} · Cancelled by later evidence'),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _metricBox(BuildContext context, String value, String label, Color color) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
