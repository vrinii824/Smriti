# Smriti — Privacy Policy & On-Device Trust Architecture

**Effective Date:** December 2026  
**App Name:** Smriti — Your Second Memory (`com.lifecache.lifecache_app`)  
**Publisher:** JM TechLabs  
**Contact:** `privacy@jmtechlabs.dev` (or via the repository Issues page)

---

## 1. Our Zero-Cloud Personal Memory Promise

**Smriti does NOT upload, transmit, log, sell, or share ANY of your personal memories, photos, screenshots, voice recordings, calendar entries, locations, messages, documents, or app usage statistics.**

- **0 KB of personal data** ever leaves your phone.
- All timeline clustering, confidence scoring, travel-gap inference, contradiction detection, conversational recall, and optional local LLM inference execute **100% on your device**.
- Android cloud backups and device-transfer backups are explicitly disabled (`android:allowBackup="false"`, `android:fullBackupContent="false"`, and `data_extraction_rules.xml`) so your local SQLite vault (`lifecache_v1.db`), recorded voice notes (`smriti_voices/`), and attached files (`smriti_docs/`) are never silently synced to third-party cloud storage.
- Cleartext HTTP traffic is disabled (`android:usesCleartextTraffic="false"`).

---

## 2. Why `INTERNET` Permission Exists in the APK

Smriti declares `android.permission.INTERNET` and `android.permission.ACCESS_NETWORK_STATE` **exclusively** for one optional, user-initiated feature:

- **One-Time Offline Mind Downloads:** If you choose to tap **Download** inside **Vault → Offline Minds** (`Smart Mind`, `Deep Mind`, or `Genius Mind`), Smriti downloads open-source Apache-2.0 quantized weights directly from HuggingFace over HTTPS.
- Once downloaded, Smriti verifies the file header and byte size, loads the model into local device RAM via native `llama.cpp`, and runs **100% offline in Airplane Mode**.
- If you never download an optional Offline Mind, Smriti's built-in **Instant Brain** works completely offline with zero network calls.
- **No analytics SDKs, no crash reporters, no ad networks, no telemetry, and no login/account servers exist anywhere in Smriti.**

---

## 3. Optional Device Permissions (All Opt-In)

Every permission is requested only when you tap to enable that specific source:

| Permission | Purpose (Strictly On-Device) |
|---|---|
| `READ_MEDIA_IMAGES` / `ACCESS_MEDIA_LOCATION` | Reads local photo/screenshot timestamps, thumbnails, and EXIF GPS metadata to weave moments onto your Story. |
| `READ_CALENDAR` | Reads local calendar instances to compare planned schedules against observed life (Reality Checks). |
| `RECORD_AUDIO` | Records local `.m4a` voice memories stored strictly in your private app sandbox (`smriti_voices/`). |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | Captures on-demand place check-ins and resolves friendly neighborhood names locally. |
| `PACKAGE_USAGE_STATS` | Optional Android Settings toggle to attach high-level app session context (e.g., Slides, Docs). |
| `USE_BIOMETRIC` | Optional fail-closed fingerprint / device PIN lock protecting your vault. |

---

## 4. Full User Control & True Local Wipe

You remain in 100% control of your data at all times:

- **Clear Sample Story:** Removes built-in demo stories in 1 tap without touching your real memories.
- **Clear Local Vault:** Requires explicit confirmation, then permanently deletes all 6 local SQLite tables, executes SQLite `VACUUM` to reclaim free disk pages, and deletes all recorded voice notes and copied documents from device storage.
- **Uninstalling Smriti** deletes the entire private app sandbox immediately.
