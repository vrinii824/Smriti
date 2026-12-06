# LifeCache Viva Q&A (Defense Sheet)

Likely jury / viva questions with concise, honest answers you can defend directly from the code.

---

## Architecture & Scope
**Q1: Why is there no backend or LLM? Isn't this an AI hackathon?**
- LifeCache is intentionally **100% on-device** with **no `android.permission.INTERNET` permission** in the release APK (verifiable via `aapt dump permissions`).
- Personal timelines contain sensitive location, photo, and calendar signals; sending them to a cloud LLM violates privacy.
- "AI-generated inference" here means **deterministic algorithmic inference** (spatio-temporal gap reasoning + recurring-routine detection), while the Ask screen uses a fast, offline **rule-based + TF-IDF** parser. Everything is explainable, reproducible, and runs in milliseconds on-device.

**Q2: How do you guarantee DIRECT EVIDENCE and AI-INFERRED items are never mixed?**
- At the **type level**: `Event` (backed strictly by `List<Evidence>`) and `InferredEvent` (with capped confidence ≤ 0.60 and mandatory `rationale`) are separate classes in `packages/lifecache_core/lib/src/models.dart`.
- At the **storage level**: they live in separate SQLite tables (`events` vs `inferred_events`).
- At the **graph & UI level**: graph nodes carry `Layer.evidence` vs `Layer.inferred`; the Timeline renders solid cards (`EVIDENCE`) vs dashed-border cards (`AI-INFERRED`).

**Q3: Why Android-only if you used Flutter?**
- Our development machine is Windows with no Mac/Xcode, so we cannot legally sign or test an iOS build. Rather than shipping an untested build, we built and tested a signed Android APK + AAB and kept the core engine pure Dart (`lifecache_core`) so it is platform-independent and runnable via `dart test` on any OS.

---

## Core Engine Modules
**Q4: How do you handle EXIF timezone bugs?**
- Camera EXIF `DateTimeOriginal` typically stores local wall-clock time without a timezone offset (`ClockKind.localNaive`).
- `align.dart` subtracts the device's UTC offset (default IST +05:30), widens `tUncertainty` by ±30 minutes, logs an `AlignmentNote`, and sorts everything in UTC. That uncertainty also triggers a `×0.95` confidence factor.

**Q5: How does clustering handle GPS glitches without splitting a real stay?**
- `cluster.dart` checks if a geotagged item is >300 m from the current stay centroid. Before starting a new event, it peeks at the next stationary geotagged item within 30 minutes: if that next item is back near the centroid, the far item is treated as a single GPS outlier (kept by time, ignored for centroid), and `contradict.dart` flags it as an `impossibleLocation` conflict.

**Q6: Explain your contradiction resolution policy.**
- Hierarchy: **User Override > Observed (photo/GPS) > Claimed (message) > Planned (calendar)**.
- Three detectors run in `contradict.dart`: (1) `cancelled` (message with cancel word referencing a calendar title), (2) `timeShift` (calendar time has no matching evidence, while matching evidence exists within ±4 h), and (3) `impossibleLocation` (implied speed >150 km/h between consecutive fixes).
- Every conflict gets a deterministic FNV-1a ID (`stableId`) so when the user overrides a resolution, that override persists in SQLite across restarts and re-runs.

**Q7: How is Evidence Confidence calculated, and what is its limitation?**
- `confidence.dart` assigns each source type a reliability prior (e.g., geotagged photo `0.90`, photo `0.80`, location `0.75`, message `0.60`, calendar `0.40` because calendar only proves a *plan*).
- It takes the best prior per **independent source type** and combines them via **noisy-OR**: `1 − Π(1 − pᵢ)`, then applies penalties for cancelled plans (`×0.20`), single-item events (`×0.85`), and naive-clock timestamps (`×0.95`).
- **Known limitation:** Noisy-OR assumes source types are conditionally independent, whereas on a phone the same GPS chip can feed both photo EXIF and location logs. We disclose this explicitly.

**Q8: How does Missing-Event Inference work without hallucinating?**
- `infer.dart` only infers two structurally grounded gap types:
  1. **Travel:** consecutive stays at places >500 m apart with an unexplained 5 min–4 h gap and plausible implied speed (≤150 km/h).
  2. **Routine:** a place visited at a consistent time of day (spread ≤90 min) on ≥60% of days (≥3 days) where a day has an empty gap in that window.
- Confidence is strictly capped at `0.60`, and every inferred item explains *why* in plain English.

---

## Benchmarks & Integrity
**Q9: Aren't your benchmark numbers on synthetic data?**
- Yes — and we label them **SYNTHETIC** everywhere (in-app badge, CLI output, README, deck).
- Synthetic benchmarks measure **internal consistency and algorithmic behaviour under controlled noise** (low/medium/high), **not** real-world accuracy.
- To avoid overfitting, thresholds were tuned on seeds `1–10` and reported on held-out seeds `11–20`, compared directly against a naive 1-hour-bucket baseline in the same table.
- Inference recall is evaluated **only over inferable dropped events** (travel/routine gaps), not arbitrary uninferable drops.
- We also run a scalability benchmark on 1,000 / 10,000 / 100,000 items to prove `O(n log n)` performance.

---

## Memory Helix 3D UI
**Q10: How did you build the 3D Time Tunnel and 3D Orbit Graph without Three.js or Unity?**
- Pure Flutter (`Matrix4`, `Transform`, `CustomPainter`, `BackdropFilter`) with all math in one 75-line file (`app/lib/ui/depth_math.dart`).
- `TimeTunnel` computes each card's distance from the focused page and applies `perspectiveScale(z)` + `rotateX` pitch; `OrbitGraph` rotates 3D helix points by `(yaw, pitch)` and draws them back-to-front.

**Q11: Why does the 3D UI matter beyond looking cool?**
- It makes the core **Evidence vs Inference vs Conflict** constraint unmistakable in 1 second: **Direct Evidence** is solid frosted crystal whose glow & thickness scale with confidence, **AI-Inferred** is a hollow dashed shimmering ghost card, and **Conflicts** are visibly cracked with a coral fracture seam and pulsing beacon.

**Q12: What about performance on low-end phones and accessibility?**
- Expensive `BackdropFilter` blur runs **only** on the single focused center card; particles and `OrbitGraph` sit inside `RepaintBoundary`.
- We also ship a **Lite visuals** switch in Settings (and an automatic frame-time monitor via `addTimingsCallback` that enables it if frame times stay poor), respect `MediaQuery.disableAnimations`, keep contrast `≥ 4.5:1`, and provide explicit `Semantics` labels ("Direct evidence" / "AI-inferred" / "Conflict") so meaning is never color-only.



## Engine 4.5 Updates (Latest Build)

**Q: How does Smriti capture documents and voice notes from WhatsApp or the File Manager?**
A: With the user's "All files access" grant it scans WhatsApp, Downloads, Documents and recorder folders directly (checking the later of last-modified and last-access time, so a file you just opened counts), and also queries MediaStore. Everything stays on the phone.

**Q: How are messages and app activity captured?**
A: SMS comes from READ_SMS (OTPs and bank alerts filtered out). WhatsApp and Telegram messages come from the opt-in notification listener, which reads MessagingStyle messages. App activity comes from UsageEvents at about 4 second granularity, merged with daily UsageStats. Each source is a separate opt-in.

**Q: Does the AI Brain ever bypass itself?**
A: No. When Smart, Deep or Genius Mind is active, every query goes through it with verified context (current date and time, live GPS, photo OCR and labels, match status) and a fact-locked second pass. Instant Brain is used only when no model is loaded. The active model is restored on relaunch.

**Q: What happens while a model downloads?**
A: A foreground service downloads the GGUF file in the background with a progress notification and a Cancel button, then verifies the GGUF header and file size.

**Q: What was the Sync Real Phone crash?**
A: In release builds R8 stripped ML Kit internals, so photo analysis threw on a native worker thread. Fixed with keep rules, safe ML Kit initialisation, exception-guarded channel calls and isolated sync sources. Verified on OnePlus 10R with no fatal exceptions.

**Q: What is the test status?**
A: 32/32 tests pass (23 core and 9 Flutter), `flutter analyze` reports 0 issues, and the signed 55.65 MB ARM64 APK is installed on a OnePlus 10R.

**Q: Where is the code?**
A: https://github.com/vrinii824/Smriti (APK: https://github.com/vrinii824/Smriti/raw/main/releases/smriti-latest.apk).
