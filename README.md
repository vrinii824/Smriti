# LifeCache — On-Device Personal Experience Reconstruction Engine (SNH-AD-05)

> **SNH'26 App Development Track** · Individual Entry · **Android Release (Signed APK + AAB)**
>
> Reconstructs fragmented personal signals (photos, screenshots, calendar plans, messages, locations, voice notes, app activity) into a **Temporal Experience Graph** while strictly separating **DIRECT EVIDENCE** from **AI-GENERATED INFERENCE**.

---

## Key Capabilities

1. **Strict Evidence vs. Inference Separation & Zero `INTERNET` Permission**
   - **Zero `android.permission.INTERNET`** in the release APK (verified via `aapt dump permissions`). All personal signals stay strictly in local SQLite.
   - **DIRECT EVIDENCE** (`Event` objects, solid frosted crystal cards whose border thickness, glow, and opacity encode confidence, `events` SQLite table) is backed exclusively by observed/logged personal signals.
   - **AI-INFERRED** (`InferredEvent` objects, hollow dashed amber Ghost Cards, `inferred_events` SQLite table) captures unexplained travel gaps (>500 m) and recurring routine gaps. Confidence is strictly capped at **60%** (`0.60`), tapping any ghost card opens its full algorithmic rationale, and inferred items are **never merged** into the evidence layer.
2. **Signature Pure-Flutter 3D "Memory Helix" UI/UX (Light + Dark Mode + Lite Visuals)**
   - **3D Cosmic Warp-Speed Cinematic Launch Intro** (`cinematic_intro_screen.dart`) + **Beautified Animated 20-Step Interactive Walkthrough Guide** (`walkthrough_guide_sheet.dart`) grouped into 5 chapters so first-time users and evaluators immediately understand every capability.
   - **Three.js-Style Pure-Flutter 3D Double-Helix Stage** (`helix_3d_stage.dart`) + **3D Z-Axis `TimeTunnel`** (`time_tunnel.dart`) with scroll-driven `Matrix4` perspective, distance opacity/blur, collapsible header, shrinking `+ Add Memory` FAB, and **Memory Streak 🔥 / Truth Score / 1-Tap Flashback** bar.
3. **Explainable Evidence Confidence (`confidence.dart`)**
   - Combines independent source-type reliability priors via noisy-OR (`1 − Π(1 − pᵢ)`) with explicit consistency penalties (cancelled plans `×0.20`, single-item events `×0.85`, timezone-naive EXIF clocks `×0.95`). Every factor is shown line-by-line in **Event Detail**.
4. **Contradiction Detection & Persistent Overrides (`contradict.dart`)**
   - Trust hierarchy: **User Override > Observed (Photo/GPS) > Claimed (Message) > Planned (Calendar)**.
   - Detects **Cancelled Plans**, **Time Shifts**, and **Impossible Locations** (>150 km/h GPS glitches). Conflict cards vary visually by kind, display crisp before/after time strips (e.g. `Calendar 18:30 → Observed 18:55 (GPS)`), tuck raw IDs into `Details`, and persist user overrides in SQLite across force-stops/restarts.
5. **100% Offline Conversational Local Engine (`query.dart` + `local_ai_service.dart`)**
   - Handles both specific timeline retrieval (`"What happened at my college presentation?"`, `"Was gym cancelled?"`) AND everyday natural questions (`"Where is my location?"`, `"Hi"`, `"Summarize my timeline"`, `"What conflicts do I have?"`) instantaneously offline with zero cloud APIs.
6. **Evaluation Mode ↔ Production Mode Toggle & 7-Day Trip Case Study**
   - In **Settings (🛡️)**, evaluators can toggle cleanly between **Evaluation Mode (Synthetic Data + Benchmarks)** and **Production Mode (Real-Time Device Data only — EXIF photos & live captured memories)**.
   - Includes an incremental **7-Day Goa & Hampi Trip Case Study** (`Day 1 → Day 7` stepper inside the app + audited report in [`benchmarks/results/trip_7day_report.md`](benchmarks/results/trip_7day_report.md)).

---

## Architecture

```mermaid
flowchart LR
  subgraph Sources
    P["Real Photos (MediaStore EXIF)"]
    U["Manual Evidence Notes"]
    S["SYNTHETIC Persona (Seeded)"]
  end
  subgraph Core["packages/lifecache_core (Pure Dart)"]
    N["Alignment + EXIF Skew Fix"]
    K["Spatio-Temporal Clustering"]
    X["3 Contradiction Detectors + Policy"]
    CF["Noisy-OR Confidence + Reasons"]
    I["Gap Inference -> INFERRED Layer"]
    G["Experience Graph"]
    Q["Rule-Based + TF-IDF Ask"]
  end
  DB[("Local SQLite\nevidence | events | inferred_events\ngraph_edges | conflicts | overrides")]
  LLM["Optional Local GGUF LLM\nQwen2.5 0.5B (469 MB) / 1.5B (1.04 GB)\nvia llamadart (100% offline)"]
  UI["Flutter Material 3 UI\nTimeline · Ask · Conflicts · Graph · Bench · Local AI"]

  P & U & S --> N --> K --> X --> CF --> G
  K --> I --> G
  G <--> DB
  Q --> G
  LLM -. grounded synthesis .-> Q
  UI <--> Q
  UI <--> DB
```

---

## Reproducible Benchmark Results (SYNTHETIC DATA)

> **Methodological Disclosure:** All metrics below are produced by `packages/lifecache_core/bin/benchmark.dart` on **SYNTHETIC** personas (`synth.dart`). Synthetic metrics measure **internal consistency and algorithmic behaviour under controlled noise**, **not** real-world accuracy. Thresholds were tuned on seeds `1–10` and evaluated on held-out seeds `11–20`. Inference recall is defined strictly over **inferable dropped ground-truth events** (travel/routine gaps). Noisy-OR confidence assumes independent source types (known limitation).

### Held-Out Evaluation (Seeds 11–20, Medium Noise) vs Naive 1-Hour Baseline

| Metric | LifeCache (mean ± std) | Naive Baseline (mean ± std) |
|---|---:|---:|
| Clustering ARI ↑ | **0.880 ± 0.030** | 0.562 ± 0.033 |
| Clustering Pairwise F1 ↑ | **0.883 ± 0.030** | 0.572 ± 0.033 |
| Ordering Kendall τ ↑ | **1.000 ± 0.000** | 0.994 ± 0.006 |
| Inference Precision ↑ | **0.827 ± 0.190** | 0.000 ± 0.000 |
| Inference Recall (inferable drops) ↑ | **0.818 ± 0.145** | 0.000 ± 0.000 |
| Contradiction Precision ↑ | **0.830 ± 0.154** | 0.000 ± 0.000 |
| Contradiction Recall ↑ | **0.975 ± 0.075** | 0.000 ± 0.000 |
| Confidence ECE (10 bins) ↓ | **0.184 ± 0.014** | 0.400 ± 0.039 |

### Noise Sweep (Seeds 11–20)

| Noise Level | ARI | Pairwise F1 | Kendall τ | Inf P / R | Conflict P / R | ECE ↓ |
|---|---:|---:|---:|---:|---:|---:|
| low | 0.861 | 0.864 | 1.000 | 0.847 / 0.875 | 0.865 / 0.908 | 0.176 |
| medium | 0.880 | 0.883 | 1.000 | 0.827 / 0.818 | 0.830 / 0.975 | 0.184 |
| high | 0.854 | 0.858 | 1.000 | 0.793 / 0.707 | 0.855 / 0.975 | 0.181 |

### Scalability (End-to-End Engine Runtime)

| Evidence Items | Runtime (ms) | Reconstructed Events | Inferred Events |
|---:|---:|---:|---:|
| 1,000 | 33.1 | 304 | 27 |
| 10,000 | 420.1 | 3,091 | 332 |
| 100,000 | 1,911.8 | 30,973 | 3,068 |

Full raw output: [`benchmarks/results/summary.md`](benchmarks/results/summary.md), [`benchmarks/results/benchmark_results.json`](benchmarks/results/benchmark_results.json), and 7-day incremental trip audit [`benchmarks/results/trip_7day_report.md`](benchmarks/results/trip_7day_report.md).

### Research & Documentation Pack (`docs/`)
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — System architecture, SQLite schema, and layer separation invariants
- [`docs/HOW_IT_WORKS.md`](docs/HOW_IT_WORKS.md) — Plain-English algorithm & 3D Memory Helix math walkthrough
- [`docs/DECISIONS.md`](docs/DECISIONS.md) — Engineering decisions & trade-offs (D1–D7)
- [`docs/AI_DISCLOSURE.md`](docs/AI_DISCLOSURE.md) — Full AI tools, algorithmic local engine, packages, and synthetic dataset disclosure
- [`docs/VIVA_QA.md`](docs/VIVA_QA.md) — Judge & viva defence Q&As
- [`docs/PRIVACY.md`](docs/PRIVACY.md) — Zero-`INTERNET` privacy architecture & permission audit
- [`docs/deck/LifeCache_SNH26.pptx`](docs/deck/LifeCache_SNH26.pptx) & [`assets/demo/memory_helix_tour.mp4`](assets/demo/memory_helix_tour.mp4) — Pitch deck & 52s Android Demo Mode recording

---

## Setup, Tests & Reproduction

### 1. Run Pure-Dart Engine Tests & Reproducible Benchmark (Windows / macOS / Linux)
```bash
cd packages/lifecache_core
dart pub get
dart analyze
dart test
dart run bin/benchmark.dart
```

### 2. Run Flutter App Tests & Build Signed Release
```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

---

## Honest Limitations & Platform Notes
- **Android-only build:** Built and tested on Android (signed APK + AAB, tested on Android Emulator `Pixel_5` API 36). iOS was **not built** because no Mac/Xcode was available.
- **Permissions transparency:**
  - Stage 1 (deterministic core, commit `f3f19f1`) has **zero `INTERNET` permission** (verified via `aapt dump permissions`).
  - Stage 2 (with optional in-app Local AI model downloads) declares `INTERNET` **exclusively** to download open-source GGUF weights from `huggingface.co`. Zero personal data, analytics, or queries ever touch the network; all inference runs 100% locally in Airplane Mode.
- **Synthetic vs Real Data:** Restricted Android APIs (SMS/WhatsApp, app-usage history) are represented via the deterministic **SYNTHETIC** persona (clearly badged `SYNTHETIC` in UI and docs). Real device photos with EXIF GPS/timestamps are ingested locally via Android MediaStore (`photo_manager`).
- **Independence assumption:** Noisy-OR confidence assumes independent source types; correlated device sensors are a known limitation.

## Documentation
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — System & mobile architecture + SQLite schema
- [`docs/HOW_IT_WORKS.md`](docs/HOW_IT_WORKS.md) — Plain-English 5-line explanations of every module
- [`docs/VIVA_QA.md`](docs/VIVA_QA.md) — Viva defense Q&A
- [`docs/AI_DISCLOSURE.md`](docs/AI_DISCLOSURE.md) — AI tools, libraries, licences, models & datasets
- [`docs/DECISIONS.md`](docs/DECISIONS.md) — Engineering decision log
- [`docs/PRIVACY.md`](docs/PRIVACY.md) — On-device privacy policy
- [`docs/deck/DECK.md`](docs/deck/DECK.md) & [`docs/deck/VIDEO_SCRIPT.md`](docs/deck/VIDEO_SCRIPT.md) — Presentation & demo video pack
