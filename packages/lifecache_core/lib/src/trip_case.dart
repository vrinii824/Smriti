/// Realistic 7-Day Trip Case Study ("Goa & Hampi Roadtrip", SYNTHETIC).
///
/// Designed to be ingested incrementally **1 day at a time** (Day 1 -> Day 7)
/// so every engine subsystem can be verified under real-world travel situations:
///  * Day 1: Flight delay (`timeShift` conflict) + EXIF local-naive clock skew + travel gap
///  * Day 2: Rough sea cancels scuba (`cancelled` conflict) + voice note + resort routine #1
///  * Day 3: Corrupted photo GPS pointing to Delhi (`impossibleLocation`) + travel gap
///  * Day 4: Missing breakfast evidence (future `routine` inference target) + Dudhsagar trek
///  * Day 5: Resort routine #3 triggers Day 4 `routine` inference + Goa->Hampi highway `trip`
///  * Day 6: Hampi temples + coracle `timeShift` + live user note + conflict override
///  * Day 7: Return journey to Hubli Airport + full 7-day Ask & Local AI grounding audit
library;

import 'models.dart';

class TripPlaces {
  static const goaAirport = GeoPoint(15.7310, 73.8680);
  static const bagaResort = GeoPoint(15.5553, 73.7517);
  static const titosLane = GeoPoint(15.5590, 73.7535);
  static const chaporaFort = GeoPoint(15.6050, 73.7365);
  static const oldGoa = GeoPoint(15.5009, 73.9116);
  static const panjim = GeoPoint(15.4909, 73.8278);
  static const dudhsagar = GeoPoint(15.3144, 74.3143);
  static const hampiResort = GeoPoint(15.3350, 76.4600);
  static const matangaHill = GeoPoint(15.3335, 76.4660);
  static const virupaksha = GeoPoint(15.3351, 76.4596);
  static const vittala = GeoPoint(15.3422, 76.4754);
  static const hubliAirport = GeoPoint(15.3617, 75.0849);
  static const delhiGlitch = GeoPoint(28.6139, 77.2090); // corrupted EXIF GPS
}

const _offset = Duration(hours: 5, minutes: 30);
final _tripStart = DateTime.utc(2026, 12, 1); // Day 1 = Tue 1 Dec 2026 (local)

DateTime _t(int day1Based, int hour, int minute) =>
    _tripStart.add(Duration(days: day1Based - 1, hours: hour, minutes: minute)).subtract(_offset);

Evidence _ev({
  required String id,
  required SourceType type,
  required DateTime start,
  Duration dur = Duration.zero,
  GeoPoint? geo,
  double? speed,
  String? place,
  String text = '',
  ClockKind clock = ClockKind.utc,
}) {
  final shift = clock == ClockKind.localNaive ? _offset : Duration.zero;
  return Evidence(
    id: id,
    type: type,
    tStart: start.add(shift),
    tEnd: start.add(dur).add(shift),
    geo: geo,
    speedMps: speed,
    placeName: place,
    text: text,
    source: type.name,
    provenance: Provenance(origin: 'SyntheticTrip7Day', ref: id, clock: clock),
    synthetic: true,
  );
}

/// Human-readable title for each day of the 7-day trip.
const List<String> kTripDayTitles = [
  'Day 1 · Goa Arrival & Flight Delay',
  'Day 2 · Chapora Fort & Cancelled Scuba',
  'Day 3 · Old Goa & Corrupted GPS Glitch',
  'Day 4 · Dudhsagar Trek (Missing Breakfast)',
  'Day 5 · Highway Drive to Hampi & Sunset',
  'Day 6 · Hampi Temples & Coracle Time Shift',
  'Day 7 · Return via Hubli Airport',
];

/// Returns all [Evidence] items recorded on [day] (1..7).
List<Evidence> generateTripDay(int day) {
  switch (day) {
    case 1:
      return [
        // Planned flight at 09:00, actually arrived 11:30 -> TIME SHIFT conflict
        _ev(
          id: 'trip-d1-cal-flight',
          type: SourceType.calendar,
          start: _t(1, 9, 0),
          dur: const Duration(minutes: 90),
          place: 'Goa Airport',
          text: 'Flight to Goa (GOX)',
        ),
        _ev(
          id: 'trip-d1-msg-delay',
          type: SourceType.message,
          start: _t(1, 10, 15),
          text: 'Flight to Goa delayed by 2 hours, boarding now',
        ),
        // Naive EXIF photo on arrival -> clock skew fixed by align.dart
        _ev(
          id: 'trip-d1-photo-arr',
          type: SourceType.photo,
          start: _t(1, 11, 30),
          geo: TripPlaces.goaAirport,
          place: 'Goa Airport',
          text: 'IMG_GOA_ARRIVAL.jpg',
          clock: ClockKind.localNaive,
        ),
        _ev(
          id: 'trip-d1-loc-arr',
          type: SourceType.location,
          start: _t(1, 11, 40),
          geo: TripPlaces.goaAirport,
          speed: 0.2,
          place: 'Goa Airport',
        ),
        // Unexplained 50 min gap from Goa Airport -> Baga Beach Resort (23 km) => INFERRED Travel!
        _ev(
          id: 'trip-d1-loc-resort',
          type: SourceType.location,
          start: _t(1, 12, 35),
          geo: TripPlaces.bagaResort,
          speed: 0.1,
          place: 'Baga Beach Resort',
        ),
        _ev(
          id: 'trip-d1-photo-resort',
          type: SourceType.photo,
          start: _t(1, 12, 50),
          geo: TripPlaces.bagaResort,
          place: 'Baga Beach Resort',
          text: 'IMG_RESORT_CHECKIN.jpg',
        ),
        _ev(
          id: 'trip-d1-loc-titos',
          type: SourceType.location,
          start: _t(1, 20, 0),
          dur: const Duration(minutes: 75),
          geo: TripPlaces.titosLane,
          speed: 0.1,
          place: 'Titos Lane',
          text: 'Dinner by the beach',
        ),
      ];

    case 2:
      return [
        // Recurring breakfast at Baga Beach Resort (routine #1)
        _ev(
          id: 'trip-d2-loc-bfast',
          type: SourceType.location,
          start: _t(2, 8, 30),
          dur: const Duration(minutes: 45),
          geo: TripPlaces.bagaResort,
          speed: 0.1,
          place: 'Baga Beach Resort',
          text: 'Morning breakfast buffet',
        ),
        // Planned Scuba Diving at 11:00 -> CANCELLED by rough sea message!
        _ev(
          id: 'trip-d2-cal-scuba',
          type: SourceType.calendar,
          start: _t(2, 11, 0),
          dur: const Duration(minutes: 120),
          place: 'Grande Island',
          text: 'Scuba Diving at Grande Island',
        ),
        _ev(
          id: 'trip-d2-msg-cancel',
          type: SourceType.message,
          start: _t(2, 9, 10),
          text: 'Boat operator cancelled scuba diving today due to rough sea',
        ),
        // Afternoon at Chapora Fort
        _ev(
          id: 'trip-d2-loc-fort',
          type: SourceType.location,
          start: _t(2, 16, 15),
          dur: const Duration(minutes: 70),
          geo: TripPlaces.chaporaFort,
          speed: 0.2,
          place: 'Chapora Fort',
        ),
        _ev(
          id: 'trip-d2-photo-fort',
          type: SourceType.photo,
          start: _t(2, 16, 40),
          geo: TripPlaces.chaporaFort,
          place: 'Chapora Fort',
          text: 'IMG_CHAPORA_SUNSET.jpg',
          clock: ClockKind.localNaive,
        ),
        _ev(
          id: 'trip-d2-voice-fort',
          type: SourceType.voiceNote,
          start: _t(2, 17, 10),
          dur: const Duration(minutes: 2),
          place: 'Chapora Fort',
          text: 'Voice note: Amazing sunset breeze at Chapora Fort',
        ),
      ];

    case 3:
      return [
        // Recurring breakfast #2
        _ev(
          id: 'trip-d3-loc-bfast',
          type: SourceType.location,
          start: _t(3, 8, 35),
          dur: const Duration(minutes: 40),
          geo: TripPlaces.bagaResort,
          speed: 0.1,
          place: 'Baga Beach Resort',
        ),
        // Old Goa Heritage + CORRUPTED GPS photo pointing to Delhi (IMPOSSIBLE LOCATION)
        _ev(
          id: 'trip-d3-loc-church1',
          type: SourceType.location,
          start: _t(3, 11, 0),
          geo: TripPlaces.oldGoa,
          speed: 0.1,
          place: 'Basilica of Bom Jesus',
        ),
        _ev(
          id: 'trip-d3-photo-glitch',
          type: SourceType.photo,
          start: _t(3, 11, 15),
          geo: TripPlaces.delhiGlitch, // ~1500 km glitch!
          text: 'IMG_OLD_GOA_GLITCH.jpg',
        ),
        _ev(
          id: 'trip-d3-loc-church2',
          type: SourceType.location,
          start: _t(3, 11, 30),
          geo: TripPlaces.oldGoa,
          speed: 0.1,
          place: 'Basilica of Bom Jesus',
        ),
        // Unexplained 45-min gap to Panjim Latin Quarter (9 km) -> INFERRED Travel
        _ev(
          id: 'trip-d3-loc-panjim',
          type: SourceType.location,
          start: _t(3, 12, 20),
          dur: const Duration(minutes: 90),
          geo: TripPlaces.panjim,
          speed: 0.2,
          place: 'Panjim Latin Quarter',
        ),
        _ev(
          id: 'trip-d3-photo-panjim',
          type: SourceType.photo,
          start: _t(3, 12, 50),
          geo: TripPlaces.panjim,
          place: 'Panjim Latin Quarter',
          text: 'IMG_FONTAINHAS_CAFE.jpg',
        ),
      ];

    case 4:
      return [
        // NO breakfast evidence on Day 4 (phone charging!) -> inferred as ROUTINE GAP once Day 5 arrives!
        _ev(
          id: 'trip-d4-loc-falls1',
          type: SourceType.location,
          start: _t(4, 11, 0),
          geo: TripPlaces.dudhsagar,
          speed: 0.3,
          place: 'Dudhsagar Falls',
        ),
        _ev(
          id: 'trip-d4-photo-falls',
          type: SourceType.photo,
          start: _t(4, 11, 25),
          geo: TripPlaces.dudhsagar,
          place: 'Dudhsagar Falls',
          text: 'IMG_DUDHSAGAR_WATERFALL.jpg',
        ),
        _ev(
          id: 'trip-d4-app-trek',
          type: SourceType.appActivity,
          start: _t(4, 11, 45),
          dur: const Duration(minutes: 30),
          text: 'AllTrails · Dudhsagar Jeep & Trek 4.2 km',
        ),
        _ev(
          id: 'trip-d4-msg-falls',
          type: SourceType.message,
          start: _t(4, 12, 10),
          text: 'Dudhsagar Falls trek was epic, soaked in waterfall mist!',
        ),
        _ev(
          id: 'trip-d4-voice-falls',
          type: SourceType.voiceNote,
          start: _t(4, 12, 30),
          dur: const Duration(minutes: 1),
          place: 'Dudhsagar Falls',
          text: 'Voice note: Train crossed right across Dudhsagar bridge',
        ),
      ];

    case 5:
      return [
        // Recurring breakfast #3 at Baga Beach Resort -> unlocks Day 4 ROUTINE inference!
        _ev(
          id: 'trip-d5-loc-bfast',
          type: SourceType.location,
          start: _t(5, 8, 25),
          dur: const Duration(minutes: 45),
          geo: TripPlaces.bagaResort,
          speed: 0.1,
          place: 'Baga Beach Resort',
        ),
        // Highway drive Goa -> Hampi (moving GPS fixes -> EventKind.trip)
        _ev(
          id: 'trip-d5-trip-1',
          type: SourceType.location,
          start: _t(5, 9, 30),
          geo: const GeoPoint(15.45, 74.60),
          speed: 18.0,
          text: 'NH748 highway drive toward Hampi',
        ),
        _ev(
          id: 'trip-d5-trip-2',
          type: SourceType.location,
          start: _t(5, 9, 55),
          geo: const GeoPoint(15.40, 75.50),
          speed: 20.5,
          text: 'Crossing Hubli bypass',
        ),
        // Evening Sunset at Matanga Hill, Hampi
        _ev(
          id: 'trip-d5-loc-matanga',
          type: SourceType.location,
          start: _t(5, 17, 20),
          dur: const Duration(minutes: 60),
          geo: TripPlaces.matangaHill,
          speed: 0.2,
          place: 'Matanga Hill',
        ),
        _ev(
          id: 'trip-d5-photo-matanga',
          type: SourceType.photo,
          start: _t(5, 17, 45),
          geo: TripPlaces.matangaHill,
          place: 'Matanga Hill',
          text: 'IMG_MATANGA_SUNSET.jpg',
        ),
        _ev(
          id: 'trip-d5-msg-matanga',
          type: SourceType.message,
          start: _t(5, 18, 5),
          text: 'Best sunset of the entire trip from Matanga Hill boulders!',
        ),
      ];

    case 6:
      return [
        // Morning at Virupaksha Temple
        _ev(
          id: 'trip-d6-loc-viru',
          type: SourceType.location,
          start: _t(6, 9, 0),
          dur: const Duration(minutes: 75),
          geo: TripPlaces.virupaksha,
          speed: 0.1,
          place: 'Virupaksha Temple',
        ),
        _ev(
          id: 'trip-d6-doc-guide',
          type: SourceType.document,
          start: _t(6, 9, 20),
          place: 'Virupaksha Temple',
          text: 'hampi_heritage_guide.pdf',
        ),
        // Afternoon at Vittala Temple Stone Chariot (unexplained gap -> INFERRED Travel)
        _ev(
          id: 'trip-d6-loc-vittala',
          type: SourceType.location,
          start: _t(6, 11, 0),
          dur: const Duration(minutes: 80),
          geo: TripPlaces.vittala,
          speed: 0.1,
          place: 'Vittala Temple',
        ),
        _ev(
          id: 'trip-d6-photo-chariot',
          type: SourceType.photo,
          start: _t(6, 11, 30),
          geo: TripPlaces.vittala,
          place: 'Vittala Temple',
          text: 'IMG_STONE_CHARIOT.jpg',
        ),
        // Coracle Ride planned at 15:00, actually happened 17:30 -> TIME SHIFT conflict
        _ev(
          id: 'trip-d6-cal-coracle',
          type: SourceType.calendar,
          start: _t(6, 15, 0),
          dur: const Duration(minutes: 60),
          place: 'Tungabhadra River',
          text: 'Coracle Ride at Tungabhadra',
        ),
        _ev(
          id: 'trip-d6-photo-coracle',
          type: SourceType.photo,
          start: _t(6, 17, 30),
          geo: const GeoPoint(15.3440, 76.4710),
          place: 'Tungabhadra River',
          text: 'IMG_CORACLE_RIDE.jpg',
        ),
        _ev(
          id: 'trip-d6-msg-coracle',
          type: SourceType.message,
          start: _t(6, 17, 45),
          text: 'Coracle ride at Tungabhadra river was super fun!',
        ),
      ];

    case 7:
      return [
        // Checkout at Hampi Heritage Resort
        _ev(
          id: 'trip-d7-loc-checkout',
          type: SourceType.location,
          start: _t(7, 8, 30),
          dur: const Duration(minutes: 40),
          geo: TripPlaces.hampiResort,
          speed: 0.1,
          place: 'Hampi Heritage Resort',
        ),
        // Unexplained 2.5h drive to Hubli Airport (147 km, ~58 km/h) -> INFERRED Travel
        _ev(
          id: 'trip-d7-loc-hubli',
          type: SourceType.location,
          start: _t(7, 11, 40),
          dur: const Duration(minutes: 60),
          geo: TripPlaces.hubliAirport,
          speed: 0.1,
          place: 'Hubli Airport',
        ),
        _ev(
          id: 'trip-d7-photo-boarding',
          type: SourceType.photo,
          start: _t(7, 12, 10),
          geo: TripPlaces.hubliAirport,
          place: 'Hubli Airport',
          text: 'IMG_RETURN_BOARDING_PASS.jpg',
        ),
        _ev(
          id: 'trip-d7-msg-home',
          type: SourceType.message,
          start: _t(7, 12, 25),
          text: 'Boarding return flight home from Hubli Airport — 7-day Goa & Hampi trip complete!',
        ),
      ];

    default:
      return const [];
  }
}

/// Returns cumulative evidence from Day 1 through [upToDay] (1..7).
List<Evidence> generateTripUpToDay(int upToDay) {
  final clamped = upToDay.clamp(1, 7);
  return [
    for (var d = 1; d <= clamped; d++) ...generateTripDay(d),
  ];
}
