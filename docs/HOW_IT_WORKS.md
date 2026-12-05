# How LifeCache Works (Plain-English Viva Notes)

Short 5-line explanations of each module so you can defend every part of the implementation in a viva.

## 1. Normalization & Temporal Alignment (`align.dart`)
- Every personal signal (photo, calendar, message, location, app activity, voice note, document) is mapped into one `Evidence` record.
- Camera photos (EXIF) often store local wall-clock time with no timezone offset (`ClockKind.localNaive`).
- The aligner shifts naive timestamps by the device's UTC offset (default IST +05:30) and adds ±30 min of uncertainty.
- It clamps any invalid `tEnd < tStart` and sorts the entire stream chronologically.
- Result: a single UTC-aligned timeline stream with audit notes explaining every adjustment.

## 2. Spatio-Temporal Clustering (`cluster.dart`)
- Walks through observed (non-calendar) evidence in chronological order.
- Starts a new event whenever the time gap exceeds 30 minutes, or when movement state flips between stationary (`stay`) and moving (`trip`, speed > 1 m/s).
- During a stay, a geotagged point >300 m from the cluster centroid starts a new stay — unless the very next geotagged point is back near the centroid (a single GPS glitch).
- Items without GPS (messages, app activity) attach to the current event by time.
- Calendar items are excluded here because they represent *plans*, not *observations*.

## 3. Contradiction Detection & Resolution Policy (`contradict.dart`)
- Enforces an explicit trust hierarchy: **User Override > Observed (photo/GPS) > Claimed (message) > Planned (calendar)**.
- **Cancelled:** a message containing cancel words ("skip", "cancelled") referencing a calendar title marks the plan as cancelled.
- **Time shift:** a calendar entry whose window has no matching evidence, while matching evidence appears within ±4 hours, moves to the observed time and raises a conflict card.
- **Impossible location:** two consecutive geotagged items implying >150 km/h speed flag the outlier geotag without corrupting the stay's centroid.
- Every conflict gets a deterministic FNV-1a ID so user overrides survive app restarts and re-runs.

## 4. Evidence Confidence (`confidence.dart`)
- Each source type has a prior reflecting how strongly it proves an event *occurred* (geotagged photo = 0.90, photo = 0.80, location = 0.75, message = 0.60, calendar = 0.40 because a calendar only proves a *plan*).
- Independent source types combine via noisy-OR: `1 − Π(1 − pᵢ)` (takes the best prior per type so 10 photos don't artificially inflate certainty).
- Multipliers adjust for cancelled plans (`×0.20`), single-item events (`×0.85`), and timezone-naive timestamps (`×0.95`).
- Every factor is recorded as a `ConfidenceReason` line displayed in the Event Detail screen.
- Known limitation: noisy-OR assumes independent sources (documented in README and deck).

## 5. Missing-Event Inference — Separate INFERRED Layer (`infer.dart`)
- Produces `InferredEvent` objects stored in a **separate list and separate SQLite table** — never merged into `Event.evidence`.
- **Travel inference:** if stay A ends at place X and stay B starts at place Y (>500 m apart) with an unexplained gap of 5 min–4 h at plausible speed (≤150 km/h), travel is inferred.
- **Routine inference:** if you visited place P around the same time on ≥60% of days (≥3 days total) and one day has an empty gap there, a usual visit is inferred.
- Confidence is strictly capped at `0.60` so an inferred item can never outrank corroborated direct evidence.
- Every inferred card carries a plain-English `rationale` and renders with a dashed border and `AI-INFERRED` badge.

## 6. Rule-Based Ask Query Engine (`query.dart`)
- Fully offline, deterministic, and explainable — no LLM or cloud API.
- Extracts day hints (`today`, `yesterday`, weekday names, `dd/mm`) and removes stop-words from the question.
- Scores events using TF-IDF over titles, place names, and evidence text, weighted lightly by confidence.
- Returns the best-matching focus event plus ±90 minutes of surrounding timeline items (both EVIDENCE and INFERRED, clearly badged).

## 7. Pure-Flutter 3D Math (`app/lib/ui/depth_math.dart`)
- Uses a single pinhole perspective formula `scale = focal / (focal + z)` so distant cards in the Time Tunnel shrink smoothly.
- Builds a 4×4 `Matrix4` with `setEntry(3, 2, 0.0014)` perspective plus `rotateX` / `rotateY` driven by finger position (gyro-free).
- Projects 3D helix coordinates `(x, y, z)` in `OrbitGraph` by rotating around Y (`yaw`) and X (`pitch`), then sorts nodes back-to-front (painter's algorithm).
- Encodes the core honesty rule visually: **Evidence** = solid crystal `DepthCard` (glow & thickness ~ confidence), **Inferred** = hollow dashed `GhostCard`, **Conflict** = cracked `FracturedCard`.
- Automatically degrades to `Lite visuals` (no blur, no particles, flat list) if frame times exceed 65 ms or if system Reduce Motion is enabled.

