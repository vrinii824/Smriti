# LifeCache Mobile & Engine Architecture

## 1. App → Engine → Database Workflow (SNH'26 App Dev Block)
LifeCache intentionally has **no remote backend or cloud database** — privacy is a core product requirement. The traditional `App → Backend/API → Database` stack runs **100% in-process on the mobile device**:

```mermaid
flowchart TB
  UI["Flutter Material 3 UI\n(Timeline, Event Detail, Ask, Conflicts, Graph, Bench, Local AI)"]
  STATE["State Layer (Provider)\nLifeCacheProvider + LocalAiProvider"]
  CORE["In-Process Pure-Dart Engine (lifecache_core)\nAlign -> Cluster -> Contradict -> Confidence -> Infer -> Graph -> Query"]
  ISO["Background Dart Isolate\n(Live Benchmark vs Naive Baseline)"]
  AI["Optional Local GGUF Runtime (llamadart / llama.cpp)\nQwen2.5 0.5B (469 MB) or 1.5B (1.04 GB)"]
  DB[("Local SQLite (sqflite)\nevidence | events | inferred_events\ngraph_edges | conflicts | overrides")]
  DEV["Android Device APIs\nMediaStore (photo_manager) · BiometricPrompt (local_auth)"]

  UI <--> STATE
  STATE --> CORE
  STATE --> ISO
  STATE <--> AI
  STATE <--> DB
  DEV --> STATE
```

## 2. Module Breakdown
- **`packages/lifecache_core` (Pure Dart, 0 Flutter dependencies):**
  - `models.dart` — Strict type separation: `Event` (EVIDENCE) vs `InferredEvent` (INFERRED, capped confidence).
  - `align.dart` — UTC normalization, EXIF local-naive clock shift + uncertainty widening + audit notes.
  - `cluster.dart` — `O(n)` spatio-temporal stay/trip clustering with single-point GPS outlier rejection.
  - `contradict.dart` — `O(n log n)` binary-search-windowed detectors (`cancelled`, `timeShift`, `impossibleLocation`) + `User Override > Observed > Claimed > Planned` policy.
  - `confidence.dart` — Noisy-OR over independent source priors with human-readable `ConfidenceReason` list.
  - `infer.dart` — Separate `INFERRED` layer (travel gaps >500 m + recurring routine gaps, capped ≤ 0.60).
  - `graph.dart` — Temporal Experience Graph (`evidence`, `event`, `inferred`, `place` nodes; `partOf`, `atPlace`, `before`, `derivedFrom` edges).
  - `query.dart` — Offline rule-based day parser + TF-IDF scorer.
  - `synth.dart` & `metrics.dart` — Seeded synthetic persona generator + ARI/F1/Kendall τ/Inferable-Recall/ECE/Scalability benchmark.
- **`app/` (Flutter Android App):**
  - `data/lifecache_db.dart` — 7-table SQLite schema keeping `events` and `inferred_events` physically separate and persisting `overrides` by deterministic conflict ID.
  - `data/photo_ingestor.dart` — Android MediaStore EXIF timestamp & GPS extraction with graceful permission-denied fallback.
  - `data/local_ai_service.dart` — On-demand Hugging Face GGUF downloader (`dio`) + `llamadart` offline inference grounded strictly on retrieved timeline items.
  - `screens/` — `WelcomeScreen`, `HomeShell`, `TimelineScreen`, `EventDetailScreen`, `ConflictsScreen`, `AskScreen`, `GraphScreen`, `BenchmarkScreen`, `ModelsScreen`, `SettingsScreen`.

## 3. SQLite Schema (`lifecache_v1.db`)
| Table | Purpose |
|---|---|
| `evidence` | Raw normalized `Evidence` JSON + `synthetic` flag |
| `events` | Reconstructed **DIRECT EVIDENCE** events |
| `inferred_events` | Separate **AI-INFERRED** gap events with rationale & capped confidence |
| `graph_edges` | Directed Experience Graph edges (`partOf`, `atPlace`, `before`, `derivedFrom`) |
| `conflicts` | Detected contradictions and active resolutions |
| `overrides` | Persistent user overrides keyed by deterministic `conflict_id` |
| `app_meta` | Local preferences (e.g. biometric app lock flag) |
