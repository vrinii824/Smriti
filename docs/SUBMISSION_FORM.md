# SNH'26 Project Submission Form — Verified & Ready to Paste

Form URL: https://snh.hiringspectov.com/submission/

| # | Form Column | Value to Enter |
| :-: | :--- | :--- |
| **1** | **Registration ID\*** | `[ENTER YOUR SNH'26 REGISTRATION ID]` |
| **2** | **Project ID\*** | `SNH-AD-05` |
| **3** | **Full Name\*** | `Vrinda Jain` |
| **4** | **Email ID\*** | `vrindajspv@gmail.com` |
| **5** | **Mobile Number\*** | `[ENTER YOUR 10-DIGIT INDIAN MOBILE NUMBER]` |
| **6** | **PPT (Drive Link)\*** | `https://drive.google.com/file/d/1L85OHXj90Xtxyvnoe7W9SkEGJU3FXTAO/view?usp=sharing` *(Smriti_SNH26_Presentation LATEST.pdf)* |
| **7** | **GitHub / Source Code Repository Link\*** | `https://github.com/vrinii824/Smriti` |
| **8** | **Demo Video\*** | `https://drive.google.com/file/d/1YcO608Yi-3gbPzyjXCxi8zo0qDGOtqeE/view?usp=sharing` *(SCREEN RECORDING.mp4)* |

---

### Problem Statement\*
SNH-AD-05 — LifeCache: Personal Experience Reconstruction Engine

People generate enormous amounts of fragmented personal information: Photographs, Screenshots, Voice notes, Locations, Calendar events, Messages, Documents, App activity. But these are stored as disconnected files. The challenge is to transform them into a temporally reconstructed experience graph.

Challenge: Build an on-device system that can reconstruct an event from fragmented personal signals. But the system must distinguish direct evidence from AI-generated inference.

Expected Output: A working mobile prototype demonstrating multimodal data ingestion, temporal event alignment, event clustering, evidence confidence, missing-event inference, contradiction handling, and timeline reconstruction.

---

### Proposed Solution\*
Smriti — Your Second Memory (LifeCache Engine 4.5) is a 100% on-device, zero-cloud personal life-reconstruction app for Android and iOS built on a pure-Dart reconstruction engine (`lifecache_core`) and 6 physically isolated local SQLite tables (`evidence`, `events`, `inferred_events`, `graph_edges`, `conflicts`, `overrides`). It captures all 8 real smartphone modalities via native Kotlin (Android) and Swift (iOS) bridges, corrects timezone-naive EXIF clock skew, clusters stays and trips in O(n), scores explainable confidence via Noisy-OR, and detects 3 classes of contradictions (Skipped Plans, Time Shifts, and Impossible >150 km/h GPS Glitches) using a deterministic trust hierarchy (User Override > Observed > Claimed > Planned) with persistent SQLite overrides. Radical visual and architectural honesty separates Solid Emerald Verified Moments from Hollow Dashed Amber Estimated Bridges (hard-capped at 60% confidence with plain-English distance/speed rationales). Users query their life in English or Hinglish via both a zero-download Instant Brain (<2 ms) and background-downloadable Offline Minds (Smart Mind SmolLM2-360M, Deep Mind Qwen2.5-0.5B, Genius Mind Qwen2.5-1.5B) running native `llama.cpp` completely in Airplane Mode with a 2-pass hallucination safety guard. It delivers 10/10 core LifeCache pillars — 4-Act Cinematic Premiere, Play Day Film, 3x PNG Share Posters, 14-Day Daily Recap, Interactive 3D Memory Galaxy, 20-Step Spotlight Tour, Records CRUD with validated JSON Import/Export, on-device OCR, fail-closed Biometric Vault Lock, and a built-in Judge Command Center with live Isolate benchmarks (0.880 ARI vs 0.562 baseline, 1.000 Kendall tau, 97.5% conflict recall, 0.184 ECE, 100K items in 1.91s; 32/32 tests passing).

---

### Technologies Used\*
Flutter 3.50.1, Dart 3.14.0, pure-Dart `lifecache_core` engine, SQLite (`sqflite`), `provider`, `fl_chart`, `photo_manager` (MediaStore / Photos EXIF), `local_auth` (BiometricPrompt / Face ID), `llamadart` (native `llama.cpp` FFI), `dio`, `path_provider`, SmolLM2-360M / Qwen2.5-0.5B / Qwen2.5-1.5B GGUF (Apache-2.0, on-device offline LLMs), Google ML Kit & Apple Vision (on-device OCR & scene labeling), Kotlin Android Bridge (Foreground Services, UsageStatsManager, Telephony.Sms, NotificationListenerService, LocationManager, CalendarContract, FileProvider), Swift iOS Bridge (CoreLocation, EventKit, AVFoundation, Vision), Gradle signed ARM64 APK (`releases/smriti-latest.apk`, 55.65 MB, verified on OnePlus 10R 5G) & GitHub Actions macOS iOS 16.4+ IPA pipeline (verified on iPhone 12 Pro).
