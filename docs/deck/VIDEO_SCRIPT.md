# LifeCache Demo Video Scripts

> **Privacy Reminder:** Never show personal faces, private home addresses, or sensitive real photos in the recording. Use the **SYNTHETIC** demo persona + 3–5 privacy-safe JPEGs (e.g., coffee cup, desk, public landmark) dragged onto the emulator.

---

## Script A — Full Submission Video (Target 4:25, strictly ≤ 5:00)

| Time | On Screen | Narration / Key Point |
|---|---|---|
| **0:00–0:25** | Title card + fresh app launch (`WelcomeScreen`) | "Personal data is scattered across photos, calendars, messages, and GPS — and cloud AI timelines mix facts with guesses. LifeCache reconstructs your personal experience graph **100% on-device**, keeping **Direct Evidence** strictly separate from **AI-Inferred** gaps." |
| **0:25–0:55** | Tap **"Load Demo Persona (Instant)"** → Timeline loads in <2s. Point to `SYNTHETIC` badge, solid green `DIRECT EVIDENCE` cards, dashed amber `AI-INFERRED` cards. | "One tap loads a deterministic **SYNTHETIC** student persona so you can inspect every capability without sharing real data. Notice the unmistakable boundary: solid cards are backed only by evidence; dashed cards are machine-inferred travel or routine gaps, capped at 60% confidence with a written rationale." |
| **0:55–1:30** | Tap **"Final-year project presentation"** → `EventDetailScreen`. Scroll through *"Why This Confidence?"* noisy-OR factors and backing sources with EXIF clock audit note. | "Every confidence score is explainable line-by-line via noisy-OR over independent source priors. Tapping through shows exact provenance — including where a timezone-naive EXIF timestamp was corrected and widened by ±30 minutes." |
| **1:30–2:10** | Open **Conflicts** tab → show Cancelled Plan, Time Shift, Impossible Location → tap **Override Policy** on Cancelled Gym → force-close & reopen app to prove override persisted in SQLite. | "LifeCache detects three contradiction types using an explicit trust hierarchy: **User Override > Observed > Claimed > Planned**. When I override the cancelled gym session, it persists in local SQLite across app restarts." |
| **2:10–2:55** | Open **Ask** tab → tap `"What happened at my college presentation?"` → show chronological badged answer. Tap **Local AI** in AppBar → show **Light (Qwen2.5 0.5B, 469 MB)** & **Medium (Qwen2.5 1.5B, 1.04 GB)** cards. | "Ask works instantaneously offline using deterministic TF-IDF — every returned item keeps its Evidence or Inferred badge. And if you want natural-language synthesis, LifeCache includes an in-app **Local AI Model Manager** with Light (469 MB) and Medium (1.04 GB) Apache-2.0 GGUF models, both under 2 GB, running completely offline via `llama.cpp`." |
| **2:55–3:30** | Open **Graph** tab (Day 2 experience graph) → open **Bench** tab → tap **Run Live Benchmark (Seed 42)** → show LifeCache vs Naive Baseline table + 10-bin calibration chart. | "The Experience Graph visualizes Event, Place, and dashed Inferred nodes. On the Bench tab, the exact same pure-Dart engine runs in a background Isolate against a naive 1-hour baseline — achieving 0.880 ARI vs 0.562, and scaling to 100,000 items in under 2 seconds." |
| **3:30–4:10** | Open **Privacy Shield** → show SQLite table counts, tap **Import Real Device Photos (EXIF)** (show permission rationale dialog + imported privacy-safe dragged JPEGs with `REAL DEVICE` badge), tap **Export Timeline Audit (Markdown)**, show Biometric Lock toggle. | "Privacy Shield lets you inspect local SQLite tables, import real device photos with EXIF GPS/time after a clear permission rationale, export a Markdown/JSON audit report, or enable biometric lock." |
| **4:10–4:25** | Show terminal `dart test` (7/7) + signed release APK/AAB. | "Honest numbers, reproducible benchmarks, signed Android release, and strict Evidence vs Inference separation. Thank you." |

---

## Script B — Saturday-Night Minimum Submission Cut (2:30)
If recording the Saturday 23:00 IST safety-net video first:
- `0:00–0:20` Welcome → 1-tap Load Demo Persona
- `0:20–0:50` Timeline (solid Evidence vs dashed Inferred) → Event Detail confidence breakdown
- `0:50–1:20` Conflicts → Override Policy
- `1:20–1:50` Ask (`"college presentation"`) + Local AI Models screen (Light 469 MB & Medium 1.04 GB)
- `1:50–2:30` Live Benchmark tab + Privacy Shield & close.
