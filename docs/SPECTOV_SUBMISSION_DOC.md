# SpectoV National Hackathon 2026 (`SNH'26`) — Copy-Paste Submission Document

Ready for direct copy-paste into **https://snh.hiringspectov.com/submission/**!

---

## 1. Track & Problem Statement Selection
- **Track:** `App Development`
- **Problem Statement Code:** `SNH-AD-05`
- **Problem Statement Title:** `LifeCache — Personal Experience Reconstruction Engine`
- **Project / App Name:** `Smriti — Your Second Memory (LifeCache Engine 4.5)`
- **Tagline:** `Live it once. Recall what really happened.`

---

## 2. Project Summary / Abstract (Copy-Paste Box)

**Smriti** (*स्मृति · Living Memory*, powered by **LifeCache Engine 4.5**) is a flagship, 100% on-device Android application that reconstructs fragmented everyday signals across 8 disconnected apps — **Photos, Screenshots, Calendar Instances, Voice Recordings, GPS & Place Names, Documents/PDFs, Shared Messages, and App Activity** — into one living chronological Story and interactive **3D Memory Galaxy**.

Unlike cloud "AI journaling" apps that upload private memories and hallucinate missing periods as fact, Smriti enforces **radical visual and architectural honesty**:
1. **Verified Moments vs. Estimated Bridges:** Directly witnessed moments live in local SQLite table `events` (solid emerald cards with explainable Noisy-OR confidence math), while inferred travel/routine gaps live strictly in `inferred_events` (hollow dashed amber bridges hard-capped at `60%` confidence with plain-English distance/speed rationales).
2. **Reality Check (Truth Beats Outdated Calendars):** Detects **Cancelled Plans**, **Time Shifts**, and **Impossible GPS Glitches (>150 km/h)** (`97.5%` recall) using a deterministic trust hierarchy (`You > Observed > Texted > Planned`) with crisp 2-choice confirm/override buttons saved in SQLite across restarts.
3. **English & Hinglish Recall + Private Offline Minds:** Everyday users choose zero-jargon Offline Minds — **Instant Brain** (`<2 ms`), **Smart Mind** (`SmolLM2 360M`, 258 MB), **Deep Mind** (`Qwen2.5 0.5B`, 469 MB), or **Genius Mind** (`Qwen2.5 1.5B`, 1.04 GB) — running real native **`llama.cpp`** in Airplane Mode with a tested Hallucination Safety Guard and split **Verified / Skipped / Estimated** citation drawers.
4. **Consumer Delight & Built-In Judge Command Center:** Includes a 60fps **Play Day Film**, viral 2-template **Shareable Story Card**, 2-second **Memory Drop** (voice/note/GPS/PDF/Android Share), 18s 4-Act **Cinematic Premiere**, **20-Step Guided Tour**, and a 12-topic **`EVAL X/12` Command Center** with heartfelt Origin Stories and 12 bespoke Live Cinematic Demo Theaters (cleanly compiled out for Google Play via `--dart-define=PLAY_STORE_BUILD=true`).

---

## 3. Links & Deliverables Checklist

| Submission Field | Value |
|---|---|
| **GitHub Repository URL** | `https://github.com/vrinii824/Smriti` (APK button in README) |
| **Signed Release APK (ARM64)** | `releases/smriti-latest.apk` (55.65 MB, signed ARM64; direct download: https://github.com/vrinii824/Smriti/raw/main/releases/smriti-latest.apk). Play Store listing is out of scope for this submission. |
| **Presentation Deck (`.pptx` / `.pdf`)** | `docs/Smriti_SNH26_Presentation.pptx` & `docs/Smriti_SNH26_Presentation.pdf` (exact 6-section SNH'26 format) |
| **Privacy Policy** | `docs/PRIVACY.md` (+ standalone `PRIVACY_POLICY.html` ready for GitHub Pages / Play Console) |
| **Demo Video Script (3–5 Min)** | Follow the 5-Minute Jury Demo Flow below! |

---

## 4. Technical Stack & Highlights (Copy-Paste Box)

- **Mobile Framework:** Flutter (Dart 3, Material 3, Midnight Obsidian & Editorial Daylight themes, zero `MaskFilter.blur` 120Hz GPU painters)
- **Core Reconstruction Engine:** Pure-Dart `packages/lifecache_core` — EXIF timezone-skew alignment, spatio-temporal stay clustering (**ARI 0.880** vs 0.562 baseline, **Kendall τ = 1.000**, **100K signals in 1.91 s**), 3 contradiction detectors (**97.5% recall**), explainable Noisy-OR confidence (**ECE 0.184** vs 0.400 baseline), gap inference (**82.7% P / 81.8% R**), BM25 + Hinglish NLU
- **Native Android Bridge (Kotlin):** `MainActivity.kt`, `CalendarUsageHelper.kt`, `MediaShareHelper.kt` over background thread pools (`MethodChannel("com.lifecache/signals")`) supporting all 8 SNH-AD-05 modalities + MediaStore thumbnails + local Geocoder + `ACTION_SEND` share receiver
- **On-Device Local AI:** Native `llama.cpp` via `llamadart` running Apache-2.0 SmolLM2-360M / Qwen2.5-0.5B / Qwen2.5-1.5B completely offline in Airplane Mode + GGUF header/size validation + deterministic Hallucination Safety Guard
- **Local Storage & Privacy:** 6-table isolated local SQLite (`evidence`, `events`, `inferred_events`, `graph_edges`, `conflicts`, `overrides`), `android:allowBackup="false"`, `usesCleartextTraffic="false"`, fail-closed Biometric Fingerprint/PIN vault lock, and confirmed `VACUUM` + file wipe
- **Quality Verification:** **32/32 automated tests passing** (23 core + 9 Flutter UI/accessibility/chaos/no-jargon/hallucination-guard/records-management), `0` `flutter analyze` issues, live hardware-verified on **OnePlus 10R 5G (Android 15, 120Hz)** across 3 adversarial audit iterations

---

## 4b. Latest Changes (Engine 4.5)

- **Cinematic launch:** 11.6 s auto-playing 4-act movie intro on first launch (zero Next buttons, Skip pill only); 2.15 s 3D crystal awakening on every later launch; animated **Smriti Locked** screen for the biometric app lock.
- **Spotlight walkthrough:** dimmed-screen hole-punch coach-mark tour (20 steps, one feature at a time, hands-free Auto mode).
- **Ask with an active AI Brain:** when Smart/Deep/Genius Mind is loaded, every query (greetings, date, live GPS, photo OCR/labels, zero-match) goes through the on-device model with verified context and a fact-locked retry; it never silently falls back to Instant Brain. The active mind is restored on relaunch.
- **Background model downloader:** foreground service with live progress notification, Cancel action, GGUF header and size verification.
- **Real Android signals (8/8):** WhatsApp / File Manager documents (PDF, PPT, DOCX, including files just opened), voice notes (WhatsApp .opus, phone recorder), SMS plus WhatsApp/Telegram messages via MessagingStyle notifications, all major apps activity (UsageEvents, 4 s granularity), photos with on-device ML Kit OCR and labels, Maps-style background location timeline. Needs All files access, Usage access, Notification access, SMS and Allow-all-the-time location (one-tap chips in Vault).
- **Stability:** fixed a release-build crash (R8 stripping ML Kit) that hit Sync Real Phone and Vault source tiles; every native channel call is now exception-guarded and each sync source is isolated.
- **Repository:** https://github.com/vrinii824/Smriti with a flagship README and APK download button.

---

## 5. 5-Minute Live Jury Demo Script (Using Built-In `EVAL X/12`)

1. **0:00–0:45 — Cinematic Hook & Hero Story:** Launch Smriti → watch the 4-Act Premiere (*"Your life is scattered across 8 apps"*) → load **Thursday Presentation Day** (`09:12 → 11:15` woven across all 8 signal types into one `100%` Verified chapter + separate `60%` Estimated Hostel → Campus travel bridge). Toggle **3D Prism / Truth Dial / Editorial** and **Daylight Mode**.
2. **0:45–1:45 — Consumer Magic (Play Day Film, Share Card & 2s Memory Drop):** Tap **Play Day Film** → preview the animated reel → tap **Share Day Story** (toggle Midnight / Cream poster) → return to Story and tap **+ Drop Memory** to record a live 3-second voice memo and play it back right on the timeline.
3. **1:45–3:00 — Ask in English/Hinglish + Real Offline `Smart Mind` AI:** Open **Ask** → ask `"Gym cancel hua kya?"` and `"Summarize my day"` → show warm grounded answers + split **`✓ VERIFIED MOMENTS`**, **`✕ SKIPPED PLANS`**, and tappable **`✦ ESTIMATED SEPARATELY`** drawers. Open **Vault → Offline Minds** to show **Smart Mind** active offline in Airplane Mode.
4. **3:00–4:00 — 3D Memory Galaxy & Reality Checks:** Open **Galaxy** → drag to orbit 3D orbs and tap an orb to inspect Moment Proof Noisy-OR factors → drag sheet up to **Checks** → confirm `✓ Yes, Skipped` on Evening Gym and test `Keep Place` override on the 122 km Mumbai GPS glitch!
5. **4:00–5:00 — `EVAL X/12` Judge Command Center & Reproducible Proof:** Tap top-bar **`EVAL X/12`** → open **Origin Story** + **60fps Live Cinematic Demo Theater** → launch **Live Benchmarks** (ARI `0.880`, 10K Isolate scalability) and **SQLite & Audit** (`6` isolated tables, `0 KB Uploaded`).
