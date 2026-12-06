/// Step 4 — Evidence confidence: "how sure are we that this event really happened?"
///
///   confidence = noisyOR(best prior of each independent source type) × consistency factors
///
///  * Priors encode how strongly a source proves that something OCCURRED
///    (a geotagged photo is strong; a calendar entry only proves it was PLANNED).
///  * Noisy-OR: 1 − Π(1 − pᵢ). Several independent source types corroborate each
///    other; many photos of the same type do not multiply certainty.
///  * Factors: cancelled plan ×0.2, single-item event ×0.85, timestamp uncertainty ×0.95.
///
/// Every factor becomes a [ConfidenceReason] shown in the app ("why this score?").
library;

import 'models.dart';

const Map<SourceType, double> sourcePriors = {
  SourceType.photo: 0.80,
  SourceType.screenshot: 0.55,
  SourceType.location: 0.75,
  SourceType.message: 0.60,
  SourceType.voiceNote: 0.70,
  SourceType.appActivity: 0.45,
  SourceType.document: 0.40,
  SourceType.calendar: 0.40, // planned, not observed
};

/// Bonus prior for a photo that also carries GPS.
const double geotaggedPhotoPrior = 0.90;

double _prior(Evidence e, Set<String> glitchedGeoIds) =>
    (e.type == SourceType.photo && e.geo != null && !glitchedGeoIds.contains(e.id))
        ? geotaggedPhotoPrior
        : sourcePriors[e.type]!;

void scoreEvent(
  Event ev, {
  bool userConfirmed = false,
  Set<String> glitchedGeoIds = const {},
}) {
  ev.reasons.clear();
  if (userConfirmed) {
    ev.confidence = 0.95;
    ev.reasons.add(const ConfidenceReason('You confirmed this event happened (override)', '=0.95'));
    return;
  }

  // Best prior per source type (independent sources only).
  final best = <SourceType, double>{};
  final excludedPhoto = <SourceType>{};
  for (final e in ev.evidence) {
    final p = _prior(e, glitchedGeoIds);
    if (p > (best[e.type] ?? 0)) best[e.type] = p;
    if (e.type == SourceType.photo && glitchedGeoIds.contains(e.id)) {
      excludedPhoto.add(SourceType.photo);
    }
  }
  var miss = 1.0;
  final types = best.keys.toList()..sort((a, b) => a.index - b.index);
  for (final t in types) {
    miss *= (1 - best[t]!);
    final label = t == SourceType.calendar
        ? 'calendar entry (planned, not proof)'
        : (t == SourceType.photo && excludedPhoto.contains(t) && best[t]! < geotaggedPhotoPrior
            ? 'photo (glitched GPS excluded)'
            : _label(t, best[t]!));
    ev.reasons.add(ConfidenceReason(label, '+${best[t]!.toStringAsFixed(2)}'));
  }
  var c = 1 - miss;
  if (types.length > 1) {
    ev.reasons.add(ConfidenceReason('${types.length} independent source types corroborate (noisy-OR)', '→${c.toStringAsFixed(2)}'));
  }

  if (ev.cancelled) {
    c *= 0.2;
    ev.reasons.add(const ConfidenceReason('a message says this plan was cancelled', '×0.20'));
  }
  if (ev.evidence.length == 1) {
    c *= 0.85;
    ev.reasons.add(const ConfidenceReason('only one piece of evidence', '×0.85'));
  }
  if (ev.evidence.any((e) => e.tUncertainty >= const Duration(minutes: 30))) {
    c *= 0.95;
    ev.reasons.add(const ConfidenceReason('some timestamps had no timezone (±30 min)', '×0.95'));
  }
  ev.confidence = c.clamp(0.0, 1.0);
}

String _label(SourceType t, double p) {
  switch (t) {
    case SourceType.photo:
      return p >= geotaggedPhotoPrior ? 'geotagged photo' : 'photo';
    case SourceType.location:
      return 'location fix';
    case SourceType.appActivity:
      return 'app activity';
    case SourceType.voiceNote:
      return 'voice note';
    default:
      return t.name;
  }
}
