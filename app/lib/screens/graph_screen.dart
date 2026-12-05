import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/orbit_graph.dart';
import '../widgets/layer_badge.dart';

/// 3D Orbit Experience Graph screen.
/// Displays solid glowing Evidence orbs, cyan Place rings, and hollow amber
/// Inferred rings projected from 3D Memory Helix coordinates (auto-rotates + drag).
class GraphScreen extends StatefulWidget {
  const GraphScreen({super.key});

  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  int _dayIndex = 1;

  DateTime _localDay(DateTime utc, Duration offset) {
    final l = utc.add(offset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    if (res == null || res.events.isEmpty) {
      return const Center(child: Text('Load data to visualize the 3D Experience Graph.'));
    }

    final offset = state.config.utcOffset;
    final days = res.events.map((e) => _localDay(e.start, offset)).toSet().toList()..sort();
    final idx = _dayIndex.clamp(0, days.length - 1);
    final selectedDay = days[idx];

    final dayEvents = res.events.where((e) => _localDay(e.start, offset) == selectedDay).toList();
    final dayEventIds = dayEvents.map((e) => e.id).toSet();
    final dayInferred = res.inferred
        .where((inf) => _localDay(inf.start, offset) == selectedDay || inf.basedOnEventIds.any(dayEventIds.contains))
        .toList();
    final places = dayEvents.map((e) => e.placeName).whereType<String>().toSet().toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('3D Memory Helix Graph', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Text(
                    '${res.graph.nodes.length} nodes · drag to orbit',
                    style: const TextStyle(fontSize: 11.5, color: HelixTokens.accent),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: days.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final d = days[i];
                    return ChoiceChip(
                      label: Text('Day ${i + 1} (${d.day}/${d.month})'),
                      selected: i == idx,
                      onSelected: (_) => setState(() => _dayIndex = i),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  LayerBadge.evidence(),
                  LayerBadge.inferred(),
                  const LayerBadge(
                    label: 'PLACE RING',
                    color: HelixTokens.accent,
                    background: Color(0x2638BDF8),
                    icon: Icons.place_outlined,
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: OrbitGraph(
            events: dayEvents,
            inferred: dayInferred,
            places: places,
            utcOffset: offset,
            liteMode: state.liteVisuals,
          ),
        ),
      ],
    );
  }
}
