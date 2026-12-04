/// SYNTHETIC persona generator with ground truth.
///
/// Produces a few days in the life of a fictional student ("Aarav", Pune) as
/// raw [Evidence], plus the hidden ground truth needed to score the engine:
///  * which true event each evidence item belongs to (or noise),
///  * which events were DROPPED (all their evidence deleted) → inference targets,
///  * which contradictions were INJECTED → detector targets,
///  * which planned events did NOT occur → confidence calibration.
///
/// Fully deterministic per seed (custom RNG). Everything it creates is marked
/// `synthetic: true` and the origin is "SyntheticPersona(seed=N)".
library;

import 'models.dart';
import 'util.dart';

class Place {
  final String name;
  final GeoPoint geo;
  const Place(this.name, this.geo);
}

class Places {
  static const hostel = Place('Hostel Block C', GeoPoint(18.5204, 73.8567));
  static const main = Place('Main Building', GeoPoint(18.5310, 73.8446));
  static const seminar = Place('Seminar Hall', GeoPoint(18.5345, 73.8470));
  static const library = Place('Central Library', GeoPoint(18.5280, 73.8420));
  static const canteen = Place('Canteen', GeoPoint(18.5262, 73.8490));
  static const cafe = Place('Chai Point FC Road', GeoPoint(18.5236, 73.8410));
  static const mall = Place('Phoenix Mall', GeoPoint(18.5590, 73.9300));
  static const gym = Place('FitZone Gym', GeoPoint(18.5180, 73.8610));
}

enum GtKind { stay, trip, plannedOnly }

class GtEvent {
  final String id;
  final String title;
  final GtKind kind;
  final DateTime start;
  final DateTime end;
  final String? placeName;
  final bool occurred;
  bool dropped;
  final bool routine;

  /// Whether a dropped event is structurally inferable from surrounding
  /// stays/routines (travel gap >500m or recurring routine gap).
  /// Inference recall is evaluated ONLY over inferable dropped events.
  final bool inferable;
  GtEvent({
    required this.id,
    required this.title,
    required this.kind,
    required this.start,
    required this.end,
    this.placeName,
    this.occurred = true,
    this.dropped = false,
    this.routine = false,
    this.inferable = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'placeName': placeName,
        'occurred': occurred,
        'dropped': dropped,
        'routine': routine,
        'inferable': inferable,
      };
}

class GtContradiction {
  final ConflictKind kind;
  final List<String> evidenceIds;
  const GtContradiction(this.kind, this.evidenceIds);
  Map<String, dynamic> toJson() => {'kind': kind.name, 'evidenceIds': evidenceIds};
}

class SyntheticDataset {
  final int seed;
  final List<Evidence> evidence;
  final List<GtEvent> gtEvents;

  /// evidence id → ground-truth event id (null = noise).
  final Map<String, String?> label;
  final List<GtContradiction> contradictions;
  const SyntheticDataset(this.seed, this.evidence, this.gtEvents, this.label, this.contradictions);

  Map<String, dynamic> toJson() => {
        'synthetic': true,
        'seed': seed,
        'evidence': [for (final e in evidence) e.toJson()],
        'groundTruth': {
          'events': [for (final g in gtEvents) g.toJson()],
          'label': label,
          'contradictions': [for (final c in contradictions) c.toJson()],
        },
      };
}

class NoiseLevel {
  final double tripDropP;
  final double routineDropP;
  final double naiveClockP;
  final double gpsSigmaM;
  final int noiseItemsMin, noiseItemsMax;
  final String name;
  const NoiseLevel(this.name, this.tripDropP, this.routineDropP, this.naiveClockP, this.gpsSigmaM,
      this.noiseItemsMin, this.noiseItemsMax);

  static const low = NoiseLevel('low', 0.15, 0.6, 0.15, 15, 1, 3);
  static const medium = NoiseLevel('medium', 0.30, 0.8, 0.30, 30, 3, 6);
  static const high = NoiseLevel('high', 0.45, 1.0, 0.50, 60, 6, 10);
  static const all = [low, medium, high];
}

/// Internal plan of one stay.
class _Stay {
  final String title;
  final Place place;
  final int startMin, endMin; // local minutes of day
  final List<String> messages;
  final List<String> apps;
  final String? calendarTitle;
  final String? calendarPlace;
  final bool routine;
  final bool voiceNote;
  final int photos;
  _Stay(this.title, this.place, this.startMin, this.endMin,
      {this.messages = const [],
      this.apps = const [],
      this.calendarTitle,
      this.calendarPlace,
      this.routine = false,
      this.voiceNote = false,
      this.photos = 1});
}

const _lectures = [
  'Data Structures lecture',
  'Operating Systems lecture',
  'DBMS lecture',
  'Computer Networks lecture',
  'Compiler Design lecture',
];

/// Base date of the persona (local, Monday).
final DateTime _base = DateTime.utc(2026, 11, 30);

SyntheticDataset generatePersona(int seed, {NoiseLevel noise = NoiseLevel.medium}) {
  final rng = SeededRng(seed * 7919 + 17);
  final cfg = const EngineConfig();
  final origin = 'SyntheticPersona(seed=$seed)';
  final evidence = <Evidence>[];
  final gt = <GtEvent>[];
  final label = <String, String?>{};
  final contradictions = <GtContradiction>[];
  var seq = 0;
  var gtSeq = 0;
  final nDays = 3 + rng.nextInt(3);

  DateTime at(int day, int minute) =>
      _base.add(Duration(days: day, minutes: minute)).subtract(cfg.utcOffset); // → UTC

  GeoPoint jitter(GeoPoint g) {
    final dLat = rng.gaussian() * noise.gpsSigmaM / 111000.0;
    final dLon = rng.gaussian() * noise.gpsSigmaM / 105000.0;
    return GeoPoint(g.lat + dLat, g.lon + dLon);
  }

  String addEv({
    required SourceType type,
    required DateTime t,
    Duration dur = Duration.zero,
    GeoPoint? geo,
    double? speed,
    String? placeName,
    String text = '',
    String? gtId,
    ClockKind clock = ClockKind.utc,
  }) {
    final id = 'syn-${seed.toString().padLeft(3, '0')}-${(seq++).toString().padLeft(4, '0')}';
    // A naive clock stores local wall time as if it were UTC (EXIF behaviour).
    final shift = clock == ClockKind.localNaive ? cfg.utcOffset : Duration.zero;
    evidence.add(Evidence(
      id: id,
      type: type,
      tStart: t.add(shift),
      tEnd: t.add(dur).add(shift),
      geo: geo,
      speedMps: speed,
      placeName: placeName,
      text: text,
      source: type.name,
      provenance: Provenance(origin: origin, ref: id, clock: clock),
      synthetic: true,
    ));
    label[id] = gtId;
    return id;
  }

  // ---------------------------------------------------------------- day plans
  // Always pick an even day for the cancelled gym session so every seed has one.
  final cancelGymDay = rng.nextInt((nDays + 1) ~/ 2) * 2;
  final skipClubDay = rng.chance(0.6) ? rng.nextInt(nDays) : -1;
  int routineDropDay = -1;
  if (rng.chance(noise.routineDropP)) routineDropDay = 1 + rng.nextInt(nDays - 1);
  final calendarIds = <String, String>{}; // gtEventId → calendar evidence id

  for (var day = 0; day < nDays; day++) {
    int j(int m) => m + rng.nextInt(15) - 7; // ±7 min jitter
    final stays = <_Stay>[
      _Stay('Morning at hostel', Places.hostel, j(450), j(500),
          apps: ['YouTube Music · 20 min', 'Instagram · 6 min'], routine: true, photos: 0),
      _Stay(_lectures[day % _lectures.length], Places.main, j(540), j(630),
          messages: ['anyone has notes for ${_lectures[day % _lectures.length].split(' ').first} lecture?'],
          calendarTitle: _lectures[day % _lectures.length],
          calendarPlace: 'Main Building',
          photos: 2),
      _Stay('Study at library', Places.library, j(645), j(750),
          apps: ['Notion · 48 min', 'Chrome · 25 min'], messages: ['in the library till lunch'], photos: 0),
      _Stay('Lunch at canteen', Places.canteen, j(780), j(820),
          messages: ['canteen? thali today'], routine: true, photos: 1),
    ];

    // Afternoon / evening variants (day 1 is always the presentation day).
    var hostelReturn = 1200;
    switch (day % 4) {
      case 0:
        stays.add(_Stay('Networks lab', Places.main, j(870), j(990),
            messages: ['lab record submission today'], calendarTitle: 'Networks lab', calendarPlace: 'Main Building'));
      case 1:
        stays.add(_Stay('Final-year project presentation', Places.seminar, j(845), j(910),
            messages: ['presentation went well!! sir liked the demo', 'thanks for coming to the presentation'],
            calendarTitle: 'Final-year project presentation',
            calendarPlace: 'Seminar Hall',
            voiceNote: true,
            photos: 3));
      case 2:
        stays.add(_Stay('Chai with friends', Places.cafe, j(960), j(1050),
            messages: ['chai at FC road?', 'reached chai point'], photos: 2));
      case 3:
        stays.add(_Stay('Movie at Phoenix Mall', Places.mall, j(1020), j(1170),
            messages: ['movie tickets booked for 5:30'], apps: ['BookMyShow · 4 min'], photos: 2));
        hostelReturn = 1230;
    }
    final gymDay = day.isEven;
    final gymCancelled = gymDay && day == cancelGymDay;
    if (gymDay && !gymCancelled && day % 4 != 3) {
      stays.add(_Stay('Gym session', Places.gym, j(1110), j(1170),
          apps: ['Strava · 50 min'], calendarTitle: 'Gym session', calendarPlace: 'FitZone Gym', photos: 0));
    }
    stays.add(_Stay('Evening at hostel', Places.hostel, j(hostelReturn + 20), j(1350),
        apps: ['Netflix · 45 min', 'WhatsApp · 12 min'], routine: true, photos: 0));
    stays.sort((a, b) => a.startMin.compareTo(b.startMin));

    // --- materialize stays and trips -----------------------------------
    for (var s = 0; s < stays.length; s++) {
      final st = stays[s];
      // Trip from previous stay if far enough apart.
      if (s > 0) {
        final prev = stays[s - 1];
        final d = prev.place.geo.distanceTo(st.place.geo);
        if (d > cfg.minTravelDistanceM) {
          final tripId = 'gt-${gtSeq++}';
          // Realistic travel time (city ~15 km/h, longer trips ~25 km/h), at least 4 min,
          // ending when the next stay starts.
          final gapMin = st.startMin - prev.endMin;
          final travelMin = (d / (d < 3000 ? 4.0 : 7.0) / 60).ceil().clamp(4, gapMin < 4 ? 4 : gapMin);
          final t1 = at(day, st.startMin), t0 = t1.subtract(Duration(minutes: travelMin));
          final drop = rng.chance(noise.tripDropP);
          gt.add(GtEvent(
              id: tripId,
              title: 'Trip to ${st.place.name}',
              kind: GtKind.trip,
              start: t0,
              end: t1,
              dropped: drop,
              inferable: drop && (st.startMin - prev.endMin) >= cfg.minUnexplainedGap.inMinutes));
          if (!drop) {
            final total = t1.difference(t0).inSeconds;
            final speed = d / total;
            final step = total < 720 ? total ~/ 3 : 240; // at least 2 fixes per trip
            for (var k = 1; k * step < total; k++) {
              final f = k * step / total;
              final g = GeoPoint(prev.place.geo.lat + (st.place.geo.lat - prev.place.geo.lat) * f,
                  prev.place.geo.lon + (st.place.geo.lon - prev.place.geo.lon) * f);
              addEv(
                  type: SourceType.location,
                  t: t0.add(Duration(seconds: k * step)),
                  geo: jitter(g),
                  speed: speed * rng.range(0.8, 1.2),
                  gtId: tripId);
            }
          }
        }
      }

      final gid = 'gt-${gtSeq++}';
      final t0 = at(day, st.startMin), t1 = at(day, st.endMin);
      final drop = st.routine && st.title.startsWith('Lunch') && day == routineDropDay;
      gt.add(GtEvent(
          id: gid,
          title: st.title,
          kind: GtKind.stay,
          start: t0,
          end: t1,
          placeName: st.place.name,
          dropped: drop,
          routine: st.routine,
          inferable: drop && st.routine && nDays >= 3));

      // Calendar entry (planned). Kept even when the stay was dropped — plans exist regardless.
      if (st.calendarTitle != null) {
        final calId = addEv(
            type: SourceType.calendar,
            t: at(day, (st.startMin / 15).round() * 15),
            dur: Duration(minutes: ((st.endMin - st.startMin) / 15).round() * 15),
            placeName: st.calendarPlace,
            text: st.calendarTitle!,
            gtId: gid);
        calendarIds[gid] = calId;
      }
      if (drop) continue;

      final dur = t1.difference(t0).inSeconds;
      DateTime inside() => t0.add(Duration(seconds: (rng.next() * dur).floor()));
      var count = 0;
      // Stationary location fixes about every 20 min, each kept with p=0.7.
      for (var k = 0; k * 1200 < dur; k++) {
        if (!rng.chance(0.7)) continue;
        addEv(
            type: SourceType.location,
            t: t0.add(Duration(seconds: k * 1200 + 60)),
            geo: jitter(st.place.geo),
            speed: rng.range(0, 0.4),
            placeName: st.place.name,
            gtId: gid);
        count++;
      }
      final nPhotos = st.photos == 0 ? 0 : rng.nextInt(st.photos + 1);
      for (var k = 0; k < nPhotos; k++) {
        final t = inside();
        final local = t.add(cfg.utcOffset);
        final name = 'IMG_${local.year}${_p(local.month)}${_p(local.day)}_${_p(local.hour)}${_p(local.minute)}.jpg';
        addEv(
            type: SourceType.photo,
            t: t,
            geo: rng.chance(0.7) ? jitter(st.place.geo) : null,
            text: name,
            gtId: gid,
            clock: rng.chance(noise.naiveClockP) ? ClockKind.localNaive : ClockKind.utc);
        count++;
      }
      for (final m in st.messages) {
        if (!rng.chance(0.8)) continue;
        addEv(type: SourceType.message, t: inside(), text: m, gtId: gid);
        count++;
      }
      for (final a in st.apps) {
        if (!rng.chance(0.7)) continue;
        addEv(type: SourceType.appActivity, t: inside(), dur: const Duration(minutes: 5), text: a, gtId: gid);
        count++;
      }
      if (st.voiceNote) {
        addEv(
            type: SourceType.voiceNote,
            t: t1.subtract(const Duration(minutes: 3)),
            dur: const Duration(minutes: 1),
            text: 'Voice note: ${st.title} feedback',
            gtId: gid);
        count++;
      }
      if (count == 0) {
        addEv(
            type: SourceType.location,
            t: inside(),
            geo: jitter(st.place.geo),
            speed: 0.1,
            placeName: st.place.name,
            gtId: gid);
      }
    }

    // --- planned events that did NOT happen ----------------------------
    if (gymCancelled) {
      final gid = 'gt-${gtSeq++}';
      final t0 = at(day, 1110);
      gt.add(GtEvent(
          id: gid,
          title: 'Gym session',
          kind: GtKind.plannedOnly,
          start: t0,
          end: at(day, 1170),
          placeName: Places.gym.name,
          occurred: false));
      final calId = addEv(
          type: SourceType.calendar,
          t: t0,
          dur: const Duration(minutes: 60),
          placeName: 'FitZone Gym',
          text: 'Gym session',
          gtId: gid);
      // The cancel message is sent during the afternoon, inside a real event.
      final lunch = gt.lastWhere((g) => g.kind == GtKind.stay && g.title.startsWith('Lunch'));
      final msgId = addEv(
          type: SourceType.message,
          t: lunch.start.add(const Duration(minutes: 10)),
          text: 'skipping gym today, too tired',
          gtId: lunch.dropped ? null : lunch.id);
      contradictions.add(GtContradiction(ConflictKind.cancelled, [calId, msgId]));
    }
    if (day == skipClubDay) {
      final gid = 'gt-${gtSeq++}';
      final t0 = at(day, 1080);
      gt.add(GtEvent(
          id: gid,
          title: 'Coding club meetup',
          kind: GtKind.plannedOnly,
          start: t0,
          end: at(day, 1140),
          placeName: 'Room 204, Main Building',
          occurred: false));
      addEv(
          type: SourceType.calendar,
          t: t0,
          dur: const Duration(minutes: 60),
          placeName: 'Room 204, Main Building',
          text: 'Coding club meetup',
          gtId: gid);
    }
  }

  // ------------------------------------------------- injected contradictions
  // (1) Time shift: the presentation's calendar entry still has the OLD time.
  final pres = gt.where((g) => g.title.startsWith('Final-year')).toList();
  for (final p in pres) {
    final calId = calendarIds[p.id];
    if (calId == null || p.dropped) continue;
    final i = evidence.indexWhere((e) => e.id == calId);
    final old = evidence[i];
    final shift = Duration(minutes: -(150 + 30 * rng.nextInt(3)));
    evidence[i] = old.copyWith(tStart: old.tStart.add(shift), tEnd: old.tEnd.add(shift));
    contradictions.add(GtContradiction(ConflictKind.timeShift, [calId]));
    // Add a hint message during the lecture.
    final lecture = gt.firstWhere((g) => g.kind == GtKind.stay && g.start.day == p.start.day && g.title.endsWith('lecture'));
    addEv(type: SourceType.message, t: lecture.start.add(const Duration(minutes: 20)), text: 'presentation moved to 2pm', gtId: lecture.id);
  }

  // (2) Impossible location: corrupt the geotag of 1–2 photos.
  final geoPhotos = evidence.where((e) => e.type == SourceType.photo && e.geo != null).toList();
  final nCorrupt = geoPhotos.isEmpty ? 0 : 1 + rng.nextInt(2);
  for (var k = 0; k < nCorrupt && geoPhotos.isNotEmpty; k++) {
    final ph = geoPhotos.removeAt(rng.nextInt(geoPhotos.length));
    final i = evidence.indexWhere((e) => e.id == ph.id);
    final far = GeoPoint(ph.geo!.lat + rng.range(0.35, 0.6), ph.geo!.lon + rng.range(-0.4, 0.4));
    evidence[i] = ph.copyWith(geo: far);
    contradictions.add(GtContradiction(ConflictKind.impossibleLocation, [ph.id]));
  }

  // ------------------------------------------------------------ noise items
  // Stray late-night / early-morning screenshots and app opens, unrelated to any event.
  final nNoise = noise.noiseItemsMin + rng.nextInt(noise.noiseItemsMax - noise.noiseItemsMin + 1);
  var placed = 0, attempts = 0;
  while (placed < nNoise && attempts++ < 500) {
    final day = rng.nextInt(nDays);
    final t = rng.chance(0.5) ? at(day, 330 + rng.nextInt(80)) : at(day, 1385 + rng.nextInt(90));
    final clear = gt.every((g) =>
        t.isBefore(g.start.subtract(const Duration(minutes: 35))) || t.isAfter(g.end.add(const Duration(minutes: 35))));
    if (!clear) continue;
    final isShot = rng.chance(0.5);
    addEv(
        type: isShot ? SourceType.screenshot : SourceType.appActivity,
        t: t,
        dur: isShot ? Duration.zero : const Duration(minutes: 3),
        text: isShot ? 'Screenshot_${placed + 1}.png' : rng.pick(['Clock · 1 min', 'Settings · 2 min', 'Play Store · 3 min']),
        gtId: null);
    placed++;
  }

  return SyntheticDataset(seed, evidence, gt, label, contradictions);
}

String _p(int v) => v.toString().padLeft(2, '0');
