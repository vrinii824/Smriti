# SNH'26 Submission Form — Ready-to-Paste Fields

- **Registration ID:** `[FILL]`
- **Project ID:** `[FILL]`
- **Full Name:** `[FILL]`
- **Email:** `[FILL]`
- **10-Digit Mobile:** `[FILL]`
- **GitHub Repo Link:** `https://github.com/[FILL]/lifecache`
- **Deck Link (Google Drive, Anyone with link can view):** `[FILL AFTER UPLOAD]`
- **Demo Video Link (≤ 5 min):** `[FILL AFTER UPLOAD]`

---

### Problem Statement
Personal data (photos, screenshots, voice notes, locations, calendar events, messages, documents, app activity) lives as disconnected files across a smartphone. Users lack an on-device system that reconstructs fragmented signals into a coherent, queryable temporal experience graph while clearly distinguishing **direct evidence** from **AI-generated inference** and handling real-world contradictions.

### Proposed Solution
LifeCache is a privacy-first Android application built on a pure-Dart reconstruction engine (`lifecache_core`) and local SQLite persistence that normalizes multimodal signals, corrects timezone-naive EXIF timestamps, clusters stays and trips, scores explainable confidence via noisy-OR, detects three classes of contradictions (`cancelled`, `timeShift`, `impossibleLocation`) with persistent user overrides, and isolates missing-event inferences (travel and routine gaps, capped at 60% confidence) in a separate visual and storage layer. It works instantaneously offline via deterministic TF-IDF search and additionally provides an in-app Local AI Model Manager (`llamadart` / `llama.cpp`) offering Light (469 MB) and Medium (1.04 GB) Apache-2.0 GGUF models (< 2 GB each) for 100% offline grounded synthesis. On held-out synthetic benchmarks (seeds 11–20), LifeCache achieves 0.880 ARI (vs 0.562 baseline), 0.975 contradiction recall, and processes 100,000 signals in 1.91 seconds.

### Technologies Used
Flutter 3.50.1, Dart 3.14.0, SQLite (`sqflite`), `provider`, `fl_chart`, `photo_manager` (Android MediaStore EXIF), `local_auth` (BiometricPrompt), `llamadart` (`llama.cpp` native FFI), `dio`, `path_provider`, Qwen2.5-0.5B-Instruct & Qwen2.5-1.5B-Instruct GGUF (Apache-2.0, optional on-demand local download), Gradle signed Android APK & AAB.
