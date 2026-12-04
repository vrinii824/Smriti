# LifeCache — SNH'26 Pitch Deck (12 Slides, Official Format)

> Copy each slide directly into Google Slides / PowerPoint, attach screenshots from `assets/demo/`, export PDF/PPTX, and share on Google Drive as **"Anyone with the link can view"**.

---

## Slide 1 — Basic Information
- **Title:** LifeCache — On-Device Personal Experience Reconstruction Engine
- **Track:** App Development (`Design. Develop. Deploy.`)
- **Challenge:** `SNH-AD-05`
- **Participant:** `[FILL: Your Full Name]` (Individual Entry)
- **Registration ID:** `[FILL]` · **Project ID:** `[FILL]`
- **Repo:** `https://github.com/[FILL]/lifecache`

---

## Slide 2 — Problem & Context
- Personal life signals live in disconnected silos: photos & screenshots, calendar plans, messages, GPS fixes, voice notes, documents, and app usage.
- **Who hurts:** Students, researchers, and professionals trying to recall *"What actually happened at my college presentation?"* or verify a day's sequence of events without uploading intimate personal history to a cloud AI.
- **Core risk of naive AI timelines:** Mixing hard facts (a geotagged photo) with machine guesses (inferred travel or outdated calendar plans) destroys trust.

---

## Slide 3 — Why It Matters & Mapped Challenge (`SNH-AD-05`)
- **Mapped outputs:** Multimodal ingestion · Temporal alignment · Spatio-temporal clustering · Explainable confidence · Missing-event inference · Contradiction handling · Timeline reconstruction.
- **Non-negotiable rule:** **DIRECT EVIDENCE** and **AI-GENERATED INFERENCE** must never be conflated.

---

## Slide 4 — Solution Overview & What Was Built During the Hackathon
- **Built 100% during SNH'26** (full git commit history as proof):
  1. Pure-Dart reconstruction engine (`packages/lifecache_core`) with unit tests + reproducible CLI benchmark.
  2. Production-grade Flutter Android app (`app/`) with SQLite persistence, MediaStore EXIF photo ingestion, Material 3 UI, Experience Graph viewer, Biometric/PIN lock, and Markdown/JSON audit export.
  3. Optional on-device **Local AI Model Manager** (`llamadart` / `llama.cpp`) offering **Light (469 MB)** and **Medium (1.04 GB)** open-source GGUF models (< 2 GB each), downloaded on-demand and executed 100% offline.
- *[Paste Mermaid Architecture Diagram from `docs/ARCHITECTURE.md`]*

---

## Slide 5 — Mobile Architecture (App Dev Block)
- **Platform & Framework:** Android (minSdk 24, targetSdk 36) · Flutter 3.50.1 / Dart 3.14.0.
- **Zero Remote Backend:** Privacy is a core feature — `App → Backend → DB` becomes `Flutter UI → In-Process Pure-Dart Engine + Background Isolate + Local llama.cpp → Local SQLite`.
- **Android Device APIs:** MediaStore (`photo_manager`), BiometricPrompt (`local_auth`), Dart Isolates (`Isolate.run`), Native FFI (`llamadart`).

---

## Slide 6 — App → Engine → Database Workflow
- **Ingest:** Real MediaStore photos (EXIF timestamp + GPS), quick user evidence notes, and clearly badged `SYNTHETIC` persona signals → normalized `Evidence`.
- **Reconstruct:** `align` (UTC + EXIF local-naive skew fix) → `cluster` (`O(n)` stays/trips + GPS glitch guard) → `contradict` (`O(n log n)` 3 detectors + policy) → `confidence` (noisy-OR + reasons) → `infer` (separate `INFERRED` layer) → `graph`.
- **Persist:** Separate SQLite tables (`evidence`, `events`, `inferred_events`, `graph_edges`, `conflicts`, `overrides`).

---

## Slide 7 — Key Mobile Functionalities (Screenshots)
- *[Embed emulator screenshots from `assets/demo/`]*:
  1. **First-run One-Tap Demo (<10s)** → instant populated timeline.
  2. **Timeline:** Solid green `DIRECT EVIDENCE` cards vs dashed amber `AI-INFERRED` cards + `SYNTHETIC` badge.
  3. **Event Detail:** Line-by-line *"Why This Confidence?"* breakdown + source tap-through with EXIF clock audit notes.
  4. **Ask + Local AI:** Instant TF-IDF timeline answer + optional grounded `Qwen2.5 0.5B / 1.5B` synthesis (< 2 GB, 100% offline).

---

## Slide 8 — Evidence vs. Inference & Contradiction Policy
- **Separate at every layer:** Separate Dart classes (`Event` vs `InferredEvent`), separate SQLite tables, separate graph layers, solid vs dashed UI cards, confidence capped at **60%** for inferred gaps.
- **Contradiction Trust Hierarchy:** `User Override > Observed (Photo/GPS) > Claimed (Message) > Planned (Calendar)`.
- Detects **Cancelled Plans**, **Time Shifts**, and **Impossible Locations** (>150 km/h); overrides persist across app restarts via deterministic FNV-1a conflict IDs.

---

## Slide 9 — Reproducible Benchmark Results (SYNTHETIC DATA)
> Tuned on seeds `1–10`, reported on held-out seeds `11–20` (medium noise). Synthetic metrics measure **internal consistency under controlled noise**, not real-world accuracy. Inference recall covers **inferable dropped events only** (travel/routine gaps).

| Metric | LifeCache | Naive 1h Baseline |
|---|---:|---:|
| Clustering ARI ↑ | **0.880 ± 0.030** | 0.562 ± 0.033 |
| Clustering F1 ↑ | **0.883 ± 0.030** | 0.572 ± 0.033 |
| Ordering Kendall τ ↑ | **1.000 ± 0.000** | 0.994 ± 0.006 |
| Inference P / R ↑ | **0.827 / 0.818** | 0.000 / 0.000 |
| Conflict P / R ↑ | **0.830 / 0.975** | 0.000 / 0.000 |
| Confidence ECE ↓ | **0.184 ± 0.014** | 0.400 ± 0.039 |

- **Scalability:** `1k → 33.1 ms` · `10k → 420.1 ms` · `100k → 1,911.8 ms` (`< 2 s` for 100,000 items!).
- Reproducible via `cd packages/lifecache_core && dart run bin/benchmark.dart` and live on the in-app **Bench** tab.

---

## Slide 10 — Impact, Real-Life Utility & Differentiators
- **Real-life use cases:** Personal memory recall, study/project journaling, travel/expense audit trails (one-tap Markdown/JSON audit export with provenance).
- **Differentiators:**
  1. Honest, provable **Evidence vs. Inference** boundary (not a black-box chatbot).
  2. **Zero-download instant mode** + optional **Light (469 MB) / Medium (1.04 GB)** on-device GGUF models.
  3. **Reproducible science:** live in-app isolate benchmark + 100k scalability proof.

---

## Slide 11 — Demo Flow for Jury (≤ 5 min)
1. Fresh launch → 1-tap **"Load Demo Persona"** (<10s populated timeline).
2. Inspect solid `DIRECT EVIDENCE` vs dashed `AI-INFERRED` cards → tap **Event Detail** (confidence reasons + EXIF skew note).
3. Open **Conflicts** → override cancelled Gym → restart app to prove SQLite persistence.
4. Open **Ask** → `"What happened at my college presentation?"` → show badged timeline + **Local AI Models** (Light 469 MB & Medium 1.04 GB).
5. Open **Graph** + **Bench** (live isolate run) + **Privacy Shield** (real dragged JPEG EXIF import + audit export).

---

## Slide 12 — App Dev Checklist, Limitations & Disclosures
- **Platform:** Android (minSdk 24, targetSdk 36); iOS not built (no Mac/Xcode).
- **Framework:** Flutter 3.50.1 / Dart 3.14.0.
- **Backend & APIs:** None for personal data (100% on-device). `INTERNET` used *only* for optional Hugging Face GGUF weight download.
- **Database:** Local SQLite (`sqflite`, 7 tables).
- **Authentication:** Optional local Biometric / Device PIN (`local_auth`); no cloud accounts.
- **Device Capabilities:** MediaStore EXIF (`photo_manager`), BiometricPrompt, Dart Isolates, native `llama.cpp` FFI (`llamadart`).
- **Build & Deploy:** Signed release APK + AAB (keystore kept out of git).
- **Disclosures:** AI tools (Antigravity / Claude & Gemini) used for planning & coding; open-source models (`Qwen2.5-0.5B` & `1.5B`, Apache-2.0); synthetic dataset (`SyntheticPersona`, seeded); noisy-OR independence assumption documented. Full list in `docs/AI_DISCLOSURE.md`.
