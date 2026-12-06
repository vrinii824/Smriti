/// Exact SNH-AD-05 Hero Story: "What happened during my college presentation last Thursday?"
///
/// Mirrors the official SpectoV SNH-AD-05 timeline timestamps verbatim while
/// covering ALL 8 multimodal signal types (Location, Calendar, App Activity,
/// Voice Note, Photo, Screenshot, Document, Message), plus a realistic
/// travel-gap inference and all 3 contradiction types (Time Shift, Cancelled
/// Plan, Impossible GPS Outlier).
library;

import 'models.dart';
import 'synth.dart';

/// Builds the exact SNH-AD-05 College Presentation story anchored on
/// Thursday, 3 December 2026 (IST +05:30).
List<Evidence> generatePresentationStory() {
  const ist = Duration(hours: 5, minutes: 30);
  DateTime at(int hh, int mm) => DateTime.utc(2026, 12, 3, hh, mm).subtract(ist);
  const origin = 'SNH-AD-05 Presentation Story';
  const campus = Place('Campus Seminar Hall', GeoPoint(18.5345, 73.8470));
  const hostel = Places.hostel;
  const chaiPoint = Places.cafe;
  const gym = Places.gym;
  const mumbaiGlitch = GeoPoint(19.0896, 72.8656); // ~120 km away -> >150 km/h glitch

  return [
    // Morning at Hostel (08:10 - 08:40) -> creates a genuine 32-min unexplained
    // travel gap from Hostel -> Campus Seminar Hall (inferred automatically!)
    Evidence(
      id: 'pres-hostel-loc',
      type: SourceType.location,
      tStart: at(8, 10),
      tEnd: at(8, 40),
      geo: hostel.geo,
      speedMps: 0.0,
      placeName: hostel.name,
      text: 'Morning rehearsal at Hostel Block C',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'loc-hostel'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-hostel-msg',
      type: SourceType.message,
      tStart: at(8, 32),
      tEnd: at(8, 32),
      geo: hostel.geo,
      placeName: hostel.name,
      text: 'Leaving hostel now for the college presentation!',
      source: 'whatsapp',
      provenance: const Provenance(origin: origin, ref: 'msg-leave'),
      synthetic: true,
    ),

    // Calendar schedule for Thursday
    Evidence(
      id: 'pres-cal-main',
      type: SourceType.calendar,
      tStart: at(9, 15),
      tEnd: at(11, 15),
      placeName: campus.name,
      text: 'College Presentation — SNH Final Pitch',
      source: 'calendar',
      provenance: const Provenance(origin: origin, ref: 'cal-pres'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-cal-coffee',
      type: SourceType.calendar,
      tStart: at(13, 00),
      tEnd: at(13, 45),
      placeName: chaiPoint.name,
      text: 'Team Celebration Coffee',
      source: 'calendar',
      provenance: const Provenance(origin: origin, ref: 'cal-coffee'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-cal-gym',
      type: SourceType.calendar,
      tStart: at(18, 30),
      tEnd: at(19, 30),
      placeName: gym.name,
      text: 'Evening Gym Session',
      source: 'calendar',
      provenance: const Provenance(origin: origin, ref: 'cal-gym'),
      synthetic: true,
    ),

    // EXACT SNH-AD-05 TIMELINE RECONSTRUCTION (09:12 -> 11:15)
    Evidence(
      id: 'pres-0912-arrived',
      type: SourceType.location,
      tStart: at(9, 12),
      tEnd: at(9, 25),
      geo: campus.geo,
      speedMps: 0.2,
      placeName: campus.name,
      text: 'Arrived at campus — Seminar Hall Wing',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'gps-0912'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-0940-slides',
      type: SourceType.appActivity,
      tStart: at(9, 40),
      tEnd: at(9, 58),
      geo: campus.geo,
      placeName: campus.name,
      text: 'Opened presentation — LifeCache_Pitch_Deck.pptx (Google Slides)',
      source: 'usage_stats',
      provenance: const Provenance(origin: origin, ref: 'app-0940'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1003-audio',
      type: SourceType.voiceNote,
      tStart: at(10, 03),
      tEnd: at(10, 14),
      geo: campus.geo,
      placeName: campus.name,
      text: 'Recorded audio — Live Q&A & jury feedback on evidence confidence',
      source: 'voice_recorder',
      provenance: const Provenance(origin: origin, ref: 'aud-1003'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1021-photo',
      type: SourceType.photo,
      tStart: at(10, 21),
      tEnd: at(10, 21),
      geo: campus.geo,
      placeName: campus.name,
      text: 'Captured photograph — Presentation slides & auditorium stage',
      source: 'camera',
      provenance: const Provenance(origin: origin, ref: 'img-1021', clock: ClockKind.utc),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1035-screen',
      type: SourceType.screenshot,
      tStart: at(10, 35),
      tEnd: at(10, 35),
      geo: campus.geo,
      placeName: campus.name,
      text: 'Screenshot — Live demo accuracy & privacy summary',
      source: 'screenshot',
      provenance: const Provenance(origin: origin, ref: 'scr-1035'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1045-doc',
      type: SourceType.document,
      tStart: at(10, 45),
      tEnd: at(10, 46),
      geo: campus.geo,
      placeName: campus.name,
      text: 'Shared document — Project Architecture Handout',
      source: 'files',
      provenance: const Provenance(origin: origin, ref: 'doc-1045'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1115-left',
      type: SourceType.location,
      tStart: at(11, 15),
      tEnd: at(11, 15),
      geo: campus.geo,
      speedMps: 0.4,
      placeName: campus.name,
      text: 'Left venue after jury applause',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'gps-1115'),
      synthetic: true,
    ),

    // Afternoon: Delayed Team Celebration Coffee -> triggers TIME SHIFT conflict
    // (Calendar planned 13:00-13:45, observed 14:25-15:05)
    Evidence(
      id: 'pres-1335-coffee-loc',
      type: SourceType.location,
      tStart: at(14, 25),
      tEnd: at(15, 05),
      geo: chaiPoint.geo,
      speedMps: 0.1,
      placeName: chaiPoint.name,
      text: 'Team Celebration Coffee after wrapping up questions',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'gps-1425'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1348-coffee-photo',
      type: SourceType.photo,
      tStart: at(14, 38),
      tEnd: at(14, 38),
      geo: chaiPoint.geo,
      placeName: chaiPoint.name,
      text: 'Group selfie over filter coffee at Chai Point',
      source: 'camera',
      provenance: const Provenance(origin: origin, ref: 'img-1438'),
      synthetic: true,
    ),

    // Evening: Cancelled Gym Message at 18:22 (clusters into Evening Hostel stay!) -> triggers CANCELLED PLAN conflict
    Evidence(
      id: 'pres-1745-skip-gym',
      type: SourceType.message,
      tStart: at(18, 22),
      tEnd: at(18, 22),
      geo: hostel.geo,
      placeName: hostel.name,
      text: 'Skipping gym session tonight — completely drained after presentation!',
      source: 'whatsapp',
      provenance: const Provenance(origin: origin, ref: 'msg-1745'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1850-hostel-loc',
      type: SourceType.location,
      tStart: at(18, 50),
      tEnd: at(19, 30),
      geo: hostel.geo,
      speedMps: 0.0,
      placeName: hostel.name,
      text: 'Relaxing back at Hostel Block C',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'gps-1850'),
      synthetic: true,
    ),
    // Corrupted EXIF geotag in Mumbai 6 min after Pune GPS -> triggers IMPOSSIBLE LOCATION conflict
    Evidence(
      id: 'pres-1856-glitch-photo',
      type: SourceType.photo,
      tStart: at(18, 56),
      tEnd: at(18, 56),
      geo: mumbaiGlitch,
      text: 'Evening desk photo (glitched location tag)',
      source: 'camera',
      provenance: const Provenance(origin: origin, ref: 'img-glitch'),
      synthetic: true,
    ),
    Evidence(
      id: 'pres-1925-hostel-close',
      type: SourceType.location,
      tStart: at(19, 25),
      tEnd: at(19, 30),
      geo: hostel.geo,
      speedMps: 0.0,
      placeName: hostel.name,
      text: 'Evening wind-down at Hostel Block C',
      source: 'gps',
      provenance: const Provenance(origin: origin, ref: 'gps-1925'),
      synthetic: true,
    ),
  ];
}
