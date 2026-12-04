# Architecture & Engineering Decisions

## D1 — Problem Choice: SNH-AD-05 LifeCache
- **Decision:** Build LifeCache (on-device personal experience reconstruction).
- **Alternatives:** HapticLang, BatteryTwin, ContextOS, DeviceMesh.
- **Reason:** Test hardware is an iPhone 12 Pro + Windows laptop (no Android phone, no Mac). Hardware-sensor problems would require fake emulator telemetry, violating SNH'26 integrity rules. LifeCache is 100% verifiable via deterministic synthetic ground truth + dragged real JPEGs with EXIF on the Android Emulator.

## D2 — Android-Only Release Build
- **Decision:** Build and ship signed Android APK + AAB; do not build iOS.
- **Alternatives:** Cloud CI unsigned iOS build (Codemagic).
- **Reason:** No Mac/Xcode available to sign or test iOS. Stated plainly in README and deck.

## D3 — Drop `device_calendar` at M0 Risk Gate
- **Decision:** Do NOT depend on `device_calendar`; keep calendar events in the synthetic persona and focus real-device ingestion on dragged iPhone JPEGs via `photo_manager` (v3.12.0, updated 2026-08-09).
- **Alternatives:** Include `device_calendar` (v4.3.3, last published 2024-09-29).
- **Reason:** `device_calendar` has not been updated in >2 years and risks AGP/Kotlin 2.x build failures with Flutter 3.50 / Android 36.

## D4 — Pure-Dart Engine + Rule-Based Query (No LLM)
- **Decision:** Keep all reconstruction logic in `packages/lifecache_core` (pure Dart, zero Flutter/Android dependencies) and use a rule-based + TF-IDF query engine.
- **Alternatives:** On-device LLM (Gemma/Llama) or cloud API.
- **Reason:** Zero network permission (`INTERNET` omitted), fully explainable in viva, fast (<50 ms), and reproducible by judges via `dart run` on any laptop.

## D5 — Strict Layer Separation (EVIDENCE vs INFERRED)
- **Decision:** `Event` (backed solely by `Evidence`) and `InferredEvent` (capped confidence ≤ 0.6, explicit rationale) live in separate lists, separate SQLite tables, and distinct UI card styles (solid vs dashed).
- **Reason:** Directly satisfies the core constraint of SNH-AD-05.

## D6 — Optional On-Device Local AI Models (< 2 GB) via `llamadart` + `dio`
- **Decision:** Add an in-app Local AI Model Manager offering two curated Apache-2.0 GGUF models — Light (`Qwen2.5-0.5B-Instruct Q4_K_M`, 469 MB) and Medium (`Qwen2.5-1.5B-Instruct Q4_K_M`, 1.04 GB) — downloaded on-demand from Hugging Face and executed 100% locally via `llama.cpp` (`llamadart`).
- **Privacy & Permission Tradeoff:** Stage 1 (commit `f3f19f1`) shipped with zero `INTERNET` permission (verified via `aapt`). Stage 2 adds `INTERNET` **exclusively** for optional one-time GGUF weight downloads from `huggingface.co`; zero personal data leaves the device, inference runs in Airplane Mode, and Local AI outputs are strictly badged `LOCAL AI SYNTHESIS (NOT DIRECT EVIDENCE)`.

