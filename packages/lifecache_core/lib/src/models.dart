/// Core data model of LifeCache.
///
/// The single most important rule of the engine is encoded here:
/// [Event] objects are built ONLY from [Evidence]; [InferredEvent] objects
/// live in a separate list and are never merged into the evidence layer.
library;

import 'dart:math' as math;

/// The kinds of personal data LifeCache understands.
enum SourceType {
  photo,
  screenshot,
  calendar,
  message,
  appActivity,
  location,
  voiceNote,
  document,
}

/// Which layer a timeline item belongs to. Never mixed.
enum Layer { evidence, inferred }

/// How the timestamp of an evidence item was recorded.
enum ClockKind {
  /// Timestamp is a real instant (UTC or with offset). Trust it.
  utc,

  /// Wall-clock time without a timezone (typical for EXIF DateTimeOriginal).
  /// The normalizer converts it using the device UTC offset and widens
  /// the uncertainty window.
  localNaive,
}

/// A latitude/longitude pair with a haversine distance helper.
class GeoPoint {
  final double lat;
  final double lon;
  const GeoPoint(this.lat, this.lon);

  /// Great-circle distance in metres.
  double distanceTo(GeoPoint o) {
    const r = 6371000.0;
    final dLat = _rad(o.lat - lat);
    final dLon = _rad(o.lon - lon);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(lat)) * math.cos(_rad(o.lat)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(a.toDouble()));
  }

  static double _rad(double d) => d * math.pi / 180.0;

  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon};
  factory GeoPoint.fromJson(Map<String, dynamic> j) =>
      GeoPoint((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());

  @override
  String toString() => '(${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';
}

/// Where an evidence item came from (for tap-through and auditing).
class Provenance {
  /// e.g. "MediaStore", "CalendarContract", "SyntheticPersona(seed=42)".
  final String origin;

  /// Original identifier in that origin (URI, row id, synthetic id).
  final String ref;
  final ClockKind clock;
  const Provenance({required this.origin, required this.ref, this.clock = ClockKind.utc});

  Map<String, dynamic> toJson() => {'origin': origin, 'ref': ref, 'clock': clock.name};
  factory Provenance.fromJson(Map<String, dynamic> j) => Provenance(
        origin: j['origin'] as String,
        ref: j['ref'] as String,
        clock: ClockKind.values.byName(j['clock'] as String),
      );
}

/// One normalized piece of DIRECT EVIDENCE.
class Evidence {
  final String id;
  final SourceType type;
  final DateTime tStart; // always UTC after normalization
  final DateTime tEnd;
  final Duration tUncertainty;
  final GeoPoint? geo;

  /// Speed in m/s when the item is a location fix (used to split stays from trips).
  final double? speedMps;

  /// Human-readable label of the place, if the source provides one.
  final String? placeName;
  final String text;
  final String source;
  final Provenance provenance;
  final bool synthetic;

  /// Optional local file path or MediaStore asset ID for rendering real media
  /// (photo thumbnail, recorded `.m4a` voice clip, or imported PDF/document).
  final String? mediaPath;

  const Evidence({
    required this.id,
    required this.type,
    required this.tStart,
    required this.tEnd,
    this.tUncertainty = Duration.zero,
    this.geo,
    this.speedMps,
    this.placeName,
    this.text = '',
    required this.source,
    required this.provenance,
    this.synthetic = false,
    this.mediaPath,
  });

  bool get isPlanned => type == SourceType.calendar;
  bool get isMoving => (speedMps ?? 0) > 1.0;

  Evidence copyWith({
    DateTime? tStart,
    DateTime? tEnd,
    Duration? tUncertainty,
    GeoPoint? geo,
    bool clearGeo = false,
    String? placeName,
    String? mediaPath,
  }) =>
      Evidence(
        id: id,
        type: type,
        tStart: tStart ?? this.tStart,
        tEnd: tEnd ?? this.tEnd,
        tUncertainty: tUncertainty ?? this.tUncertainty,
        geo: clearGeo ? null : (geo ?? this.geo),
        speedMps: speedMps,
        placeName: placeName ?? this.placeName,
        text: text,
        source: source,
        provenance: provenance,
        synthetic: synthetic,
        mediaPath: mediaPath ?? this.mediaPath,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'tStart': tStart.toIso8601String(),
        'tEnd': tEnd.toIso8601String(),
        'tUncertaintySec': tUncertainty.inSeconds,
        if (geo != null) 'geo': geo!.toJson(),
        if (speedMps != null) 'speedMps': speedMps,
        if (placeName != null) 'placeName': placeName,
        'text': text,
        'source': source,
        'provenance': provenance.toJson(),
        'synthetic': synthetic,
        if (mediaPath != null) 'mediaPath': mediaPath,
      };

  factory Evidence.fromJson(Map<String, dynamic> j) => Evidence(
        id: j['id'] as String,
        type: SourceType.values.byName(j['type'] as String),
        tStart: DateTime.parse(j['tStart'] as String),
        tEnd: DateTime.parse(j['tEnd'] as String),
        tUncertainty: Duration(seconds: j['tUncertaintySec'] as int? ?? 0),
        geo: j['geo'] == null ? null : GeoPoint.fromJson(j['geo'] as Map<String, dynamic>),
        speedMps: (j['speedMps'] as num?)?.toDouble(),
        placeName: j['placeName'] as String?,
        text: j['text'] as String? ?? '',
        source: j['source'] as String,
        provenance: Provenance.fromJson(j['provenance'] as Map<String, dynamic>),
        synthetic: j['synthetic'] as bool? ?? false,
        mediaPath: j['mediaPath'] as String?,
      );
}

/// One line of the "why this confidence?" explanation.
class ConfidenceReason {
  final String label;

  /// Signed effect, e.g. +0.80 for a source prior or x0.8 for a penalty.
  final String effect;
  const ConfidenceReason(this.label, this.effect);
  @override
  String toString() => '$effect  $label';
}

enum EventKind { stay, trip, plannedOnly }

/// A reconstructed event, backed ONLY by evidence.
class Event {
  final String id;
  final EventKind kind;
  final List<Evidence> evidence;
  DateTime start;
  DateTime end;
  GeoPoint? place;
  String? placeName;
  String title;
  double confidence;
  final List<ConfidenceReason> reasons;

  /// Set when a contradiction resolution marks the event as not having happened.
  bool cancelled;

  Event({
    required this.id,
    required this.kind,
    required this.evidence,
    required this.start,
    required this.end,
    this.place,
    this.placeName,
    this.title = '',
    this.confidence = 0,
    List<ConfidenceReason>? reasons,
    this.cancelled = false,
  }) : reasons = reasons ?? [];

  Iterable<Evidence> get observed => evidence.where((e) => !e.isPlanned);
  Iterable<Evidence> get planned => evidence.where((e) => e.isPlanned);
}

enum InferenceKind { travel, routine }

/// A machine-INFERRED event. Separate layer, capped confidence, always has a rationale.
class InferredEvent {
  final String id;
  final InferenceKind kind;
  final DateTime start;
  final DateTime end;
  final String title;
  final String rationale;
  final double confidence;
  final List<String> basedOnEventIds;
  const InferredEvent({
    required this.id,
    required this.kind,
    required this.start,
    required this.end,
    required this.title,
    required this.rationale,
    required this.confidence,
    required this.basedOnEventIds,
  });
}

enum ConflictKind { timeShift, impossibleLocation, cancelled }

/// A detected contradiction between evidence items.
class Conflict {
  final String id;
  final ConflictKind kind;
  final List<String> evidenceIds;
  final String description;
  final String policyApplied;
  String resolution;

  /// Non-null when the user overrode the default resolution.
  String? userOverride;
  Conflict({
    required this.id,
    required this.kind,
    required this.evidenceIds,
    required this.description,
    required this.policyApplied,
    required this.resolution,
    this.userOverride,
  });
}

/// All tunable parameters in one place (documented in docs/HOW_IT_WORKS.md).
class EngineConfig {
  final Duration maxGap;
  final double maxStayDistanceM;
  final Duration calendarAttachTolerance;
  final double minTravelDistanceM;
  final Duration minUnexplainedGap;
  final double inferredConfidenceCap;
  final double impossibleSpeedKmh;
  final Duration timeShiftSearch;
  final Duration localNaiveUncertainty;

  /// Device/user timezone offset. Used to convert naive EXIF times and to
  /// reason about time-of-day (routines). Default: IST (+05:30).
  final Duration utcOffset;
  const EngineConfig({
    this.utcOffset = const Duration(hours: 5, minutes: 30),
    this.maxGap = const Duration(minutes: 30),
    this.maxStayDistanceM = 300,
    this.calendarAttachTolerance = const Duration(minutes: 20),
    this.minTravelDistanceM = 500,
    this.minUnexplainedGap = const Duration(minutes: 5),
    this.inferredConfidenceCap = 0.6,
    this.impossibleSpeedKmh = 150,
    this.timeShiftSearch = const Duration(hours: 4),
    this.localNaiveUncertainty = const Duration(minutes: 30),
  });
}
