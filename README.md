# Smriti — Your Second Memory (Powered by LifeCache Engine 4.0)

> **SpectoV National Hackathon 2026 (`SNH'26`) · App Development Track · `SNH-AD-05: LifeCache`**  
> ***Live it once. Recall what really happened.***  
> **Android Signed Release (`v4.0.0`, ARM64 APK + Google Play `.aab`) · 100% On-Device Personal Processing · Publisher: JM TechLabs**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-ARM64_Signed-3DDC84?logo=android)](releases/smriti-latest.apk)
[![Local LLM](https://img.shields.io/badge/On--Device_AI-llama.cpp_(SmolLM2_%2F_Qwen2.5)-7C3AED)](#private-offline-minds)
[![Privacy](https://img.shields.io/badge/Personal_Data_Uploaded-0_KB-10B981)](docs/PRIVACY.md)

---

## Why We Built Smriti (The Origin Story)

Every meaningful day of your life is shattered across **8 disconnected apps** — photos in Gallery, moved invites in Calendar, voice memos in Recorder, screenshots, PDFs, location check-ins, app activity, and buried WhatsApp messages. When you try to remember what actually happened during your college presentation last Thursday — or on a 7-day trip to Goa & Hampi — you waste 20 minutes digging across apps that never talk to each other. Worse, modern cloud "AI memory" tools silently upload your intimate personal data and smoothly hallucinate gaps as fact.

**Smriti** (*स्मृति · Living Memory*) rebuilds your fragmented phone signals into one **living, chronological Story & 3D Memory Galaxy** strictly on-device — keeping **Verified Moments** (solid emerald cards) mathematically and visually separated from **Estimated Bridges** (hollow dashed amber cards hard-capped at `60%`).

---

## What Makes Smriti 4.0 Flagship

| Pillar | Consumer Experience & Technical Proof |
|---|---|
| **1. 8-Signal Native Android Ingestion** | Real Kotlin bridge (`CalendarUsageHelper.kt`, `MediaShareHelper.kt`, `MainActivity.kt`) over background executors (`MethodChannel("com.lifecache/signals")`) reading **MediaStore Photos + live thumbnails**, **Screenshots**, recurring **CalendarContract Instances**, playable **`.m4a` Voice Notes**, **GPS + Reverse-Geocoded Place Names** (zero raw lat/lng!), **SAF Documents (25 MB cap)**, **Android `ACTION_SEND` Share-to-Smriti**, and opt-in **UsageStats App Activity**. |
| **2. Living Story + Play Day Film + Share Card** | Frameless Editorial Story feed with **3 switchable 3D Hero styles** (`3D Prism · Truth Dial · Editorial`), **Play Day Film** (60/120fps animated memory reel), **2-template Shareable Story Card** (`Midnight | Cream`), and a **2-Second `+ Drop Memory` dock** (collapses smoothly while scrolling). |
| **3. Strict Verified vs. Estimated Honesty** | Separate domain models (`Event` vs `InferredEvent`) and separate SQLite tables (`events` vs `inferred_events`). Deduced travel/routine bridges are hard-capped at `60%` confidence (`inferredConfidenceCap = 0.60`), reject implausible slow multi-hour gaps, and show plain-English distance/speed math on tap. |
| **4. Explainable Noisy-OR Proof Math** | `1 - Π(1 - pᵢ)` across independent modalities (`Geotagged Photo 0.90`, `Photo 0.80`, `GPS 0.75`, `Voice 0.70`, `Message 0.60`, `Screenshot 0.55`, `App 0.45`, `Calendar/Doc 0.40`) with explicit penalties (single-item `×0.85`, naive EXIF `×0.95`, cancelled `×0.20`, and glitched-GPS exclusion). Held-out **ECE `0.184`** vs `0.400` naive baseline. |
| **5. Reality Check (3 Contradiction Detectors)** | Trust hierarchy: **`You > Observed > Texted > Planned`**. Catches **Cancelled Plans**, **Time Shifts**, and **Impossible GPS Jumps (`>150 km/h`)** with 97.5% recall. Offers crisp 2-choice actions (`✓ Yes, Skipped / Actually Went`, `✓ Ignore Glitch / Keep Place`, `✓ Keep Actual / Use Planned`) persisted across restarts in SQLite (overriding `Keep Place` splits the photo cleanly into its own verified event!). |
| **6. Ask Your Life (English & Hinglish) + Private Offline Minds** | Zero-jargon consumer tiers: **Instant Brain** (built-in, `<2 ms`) · **Smart Mind** (`SmolLM2 360M Q4_K_M`, 258 MB) · **Deep Mind** (`Qwen2.5 0.5B Q4_K_M`, 469 MB) · **Genius Mind** (`Qwen2.5 1.5B Q4_K_M`, 1.04 GB) running real native **`llama.cpp`** in Airplane Mode with GGUF header + byte-size verification, chronological honesty tags, and a tested **Hallucination Safety Guard**. Answers render 3 split drawers: **`✓ VERIFIED MOMENTS`**, **`✕ SKIPPED PLANS`**, and tappable **`✦ ESTIMATED SEPARATELY`**. |
| **7. 3D Memory Galaxy & Places** | Full-bleed GPU-accelerated `CustomPainter` 3D orbit graph with zero `MaskFilter.blur`, real orb tap hit-testing, docked non-overlapping bottom callout pill, and a draggable sheet with pinned non-scrolling **`Moments · Checks · Places`** tabs. |
| **8. Cinema & Judge Command Center (`EVAL X/12`)** | 18-second 4-Act **Cinematic Launch Premiere**, **20-Step Interactive Guided Tour**, **12-Topic `EVAL X/12` Command Center** with heartfelt **Origin Stories ("Why We Built This")**, floating Judge flask badges, and **12 bespoke 60fps Live Cinematic Demo Theater stages** — all cleanly compiled out in Google Play Store builds (`--dart-define=PLAY_STORE_BUILD=true`). |

---

## Architecture

```mermaid
flowchart LR
  subgraph Sources["8 Native Android Modalities (Kotlin + MediaStore)"]
    P["Photos + Thumbs & Screenshots"]
    C["Calendar Instances & App Usage"]
    V["Voice (.m4a), GPS, Docs & Share"]
  end
  subgraph Core["packages/lifecache_core (Pure Dart — 23/23 Tests)"]
    N["EXIF Clock-Skew Alignment"]
    K["Spatio-Temporal Clustering (ARI 0.880)"]
    X["3 Reality Check Detectors + Overrides"]
    CF["Explainable Noisy-OR Confidence"]
    I["Travel & Routine Gap Inference (<= 60%)"]
    G["Temporal Experience Graph"]
    Q["BM25 + Hinglish Memory Query"]
  end
  DB[("Local SQLite (allowBackup=false)\nevidence | events | inferred_events\ngraph_edges | conflicts | overrides")]
  LLM["Private Offline Minds (llama.cpp)\nSmart (258 MB) · Deep (469 MB) · Genius (1.04 GB)\n+ Hallucination Safety Guard"]
  UI["Smriti 4.0 Flutter Material 3 UI\nStory · Ask · Galaxy · Vault · Day Film · EVAL 12"]

  P & C & V --> N --> K --> X --> CF --> G
  K --> I --> G
  G <--> DB
  Q --> G
  LLM -. grounded offline synthesis .-> Q
  UI <--> Q
  UI <--> DB
```

---

## Privacy & Permissions Honesty Disclosure

- **0 KB of personal data uploaded** — ever. Zero accounts, zero analytics, zero ad SDKs, zero cloud sync.
- **Android Cloud Backup Disabled:** `android:allowBackup="false"`, `android:fullBackupContent="false"`, `res/xml/data_extraction_rules.xml`, and `android:usesCleartextTraffic="false"` prevent Android from backing up `lifecache_v1.db`, voice notes, or documents to Google Drive.
- **Why `INTERNET` is declared:** Exclusively for optional, user-initiated one-time downloads of Apache-2.0 open-source Offline Mind weights from HuggingFace over HTTPS inside **Vault → Offline Minds**. After downloading once, Smriti works **100% offline in Airplane Mode** (and **Instant Brain** requires zero downloads).
- **True Local Wipe:** **Vault → Clear Local Vault** requires confirmation, wipes all 6 SQLite tables, runs SQLite **`VACUUM`** to reclaim free pages, and deletes every `.m4a` voice note and copied file on disk.
- Full policy: [`docs/PRIVACY.md`](docs/PRIVACY.md).

---

## Reproducible Benchmarks & Test Verification

Verified deterministically across `packages/lifecache_core` (**23/23 unit tests**) and `app` (**7/7 Flutter UI, accessibility, hallucination-guard & chaos tests** = **30/30 passing**, `0` analyzer issues, `0` crashes on live **OnePlus 10R 120Hz hardware**):

| Metric | Smriti (`LifeCacheEngine`) | Naive Baseline | Gain |
|---|---:|---:|---:|
| **Clustering ARI** (held-out) | **0.880** | 0.562 | **+0.318** |
| **Chronological Ordering (Kendall τ)** | **1.000** | 1.000 | Perfect |
| **Confidence Calibration (ECE ↓)** | **0.184** | 0.400 | **-54% error** |
| **Contradiction Detection Recall** | **97.5%** | 0.0% | 3/3 detectors |
| **Inference Precision / Recall** | **82.7% / 81.8%** | 0.0% | ≤60% capped |
| **100,000-Signal Scalability** | **1.91 s** | — | Pure Dart Isolate |

---

## Try It Yourself (Build & Run)

- **Direct Signed Android APK (ARM64, Tested on OnePlus 10R):** [`releases/smriti-latest.apk`](releases/smriti-latest.apk)
- **Hackathon Presentation Deck:** [`docs/Smriti_SNH26_Presentation.pptx`](docs/Smriti_SNH26_Presentation.pptx) · [`docs/Smriti_SNH26_Presentation.pdf`](docs/Smriti_SNH26_Presentation.pdf)
- **Judge Copy-Paste Submission Form:** [`docs/SPECTOV_SUBMISSION_DOC.md`](docs/SPECTOV_SUBMISSION_DOC.md)

```bash
# 1. Run Pure-Dart Core Unit Tests (23 tests)
cd packages/lifecache_core && dart test

# 2. Run Flutter Widget, Chaos, No-Jargon & Hallucination Guard Tests (7 suites)
cd app && flutter test

# 3. Build Hackathon Edition (with EVAL X/12 Command Center)
flutter build apk --release --target-platform android-arm64

# 4. Build Clean Google Play Store Bundle (strips all Hackathon Evaluator chrome)
flutter build appbundle --release --dart-define=PLAY_STORE_BUILD=true
```
