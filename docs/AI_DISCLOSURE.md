# AI Tools, Third-Party Libraries, Models & Dataset Disclosure

Prepared for **SNH'26 (SpectoV National Hackathon) — App Development Track** in compliance with official disclosure rules.

---

## 1. Generative AI Tools Used During Development
- **Tool:** Google Antigravity IDE with Claude & Gemini coding assistants.
- **Role:** Technical planning, architecture review, Dart/Flutter boilerplate and UI implementation, unit/widget test authoring, and documentation drafting.
- **Author accountability:** Every algorithm (temporal alignment, spatio-temporal clustering, 3 contradiction detectors, noisy-OR confidence, gap inference, TF-IDF query) is intentionally simple, deterministic, and documented in [`docs/HOW_IT_WORKS.md`](HOW_IT_WORKS.md) and [`docs/VIVA_QA.md`](VIVA_QA.md) so the solo author can explain and defend every line.

---

## 2. Runtime "Local Engine" Disclosure (Algorithmic Inference Only — Zero Network)
LifeCache's release APK has **no `android.permission.INTERNET` permission** and bundles **no neural LLM weights**:

- **What "Local engine" actually does:** All timeline reconstruction, gap inference (`AI-INFERRED`), contradiction detection, confidence calibration, Ask answers, and Timeline briefs run **100% offline using deterministic algorithms** in pure Dart (`packages/lifecache_core` + `app/lib/data/local_ai_service.dart`):
  1. Temporal clock-drift alignment (`align.dart`)
  2. Spatio-temporal event clustering (`cluster.dart`)
  3. Three rule-based contradiction detectors with trust hierarchy (`contradict.dart`)
  4. Noisy-OR calibrated confidence scoring (`confidence.dart`)
  5. Conservative travel & routine gap inference capped at 60% (`infer.dart`)
  6. TF-IDF retrieval + deterministic extractive sentence synthesis (`query.dart` + `local_ai_service.dart`)
- **No cloud inference APIs** (no OpenAI, Gemini API, Anthropic API, etc.) are called at runtime.
- **No model weights are bundled in the APK or committed to GitHub.** Optional `llamadart` bindings are retained only for locally sideloaded GGUF files on-device; network downloads are disabled by the absence of `INTERNET` permission in the release manifest.

---

## 3. Third-Party Packages & Licences (Verified on pub.dev, Dec 2026)

| Package | Version | Licence | Purpose |
|---|---|---|---|
| `flutter` / Dart SDK | 3.50.1 / 3.14.0 | BSD-3-Clause | Cross-platform UI & pure-Dart engine runtime |
| `provider` | 6.1.5+1 | MIT | Lightweight state management (`ChangeNotifier`) |
| `sqflite` | 2.4.6 | BSD-2-Clause | Local SQLite persistence for evidence, events, inferred layer & overrides |
| `path` | 1.9.1 | BSD-3-Clause | Cross-platform filesystem paths |
| `path_provider` | 2.1.6 | BSD-3-Clause | App-private documents directory for local GGUF models |
| `fl_chart` | 1.3.2 | MIT | 10-bin confidence calibration reliability chart |
| `photo_manager` | 3.12.0 | Apache-2.0 | Android MediaStore photo EXIF timestamp & GPS ingestion |
| `local_auth` | 3.0.2 | BSD-3-Clause | Optional biometric / device-PIN app lock |
| `llamadart` | 0.25.1 | MIT | Native `llama.cpp` on-device GGUF inference via Dart FFI hooks |
| `dio` | 5.11.1 | MIT | Cancellable, progress-tracked in-app GGUF model download |
| `test` / `lints` / `flutter_lints` | dev | BSD-3-Clause | Automated unit/widget tests and static analysis |

---

## 4. Datasets
- **Synthetic Persona Dataset (`packages/lifecache_core/lib/src/synth.dart`):** 100% self-generated, deterministic, seeded fictional student persona ("Aarav", Pune) with known ground-truth events, controlled GPS/clock noise, inferable dropped events, and injected contradictions. Contains **zero real personal data** and is labelled **SYNTHETIC** everywhere in the app, benchmark output, README, and deck.
- **Real Device Photos (Demo only):** Optional local JPEG photos with EXIF metadata imported via MediaStore on the test emulator. Never committed to GitHub.
