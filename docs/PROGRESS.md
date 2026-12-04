# LifeCache Build Progress

## M0 — Environment & Risk Gate (2026-12-05)
- **Hardware check:** 7.7 GB RAM total, 122.9 GB free on C:, HypervisorPresent = True (WHPX/Hyper-V active), `Pixel_5` AVD (`android-36`, `google_apis/x86_64`) already installed.
- **pub.dev check:**
  - `sqflite` 2.4.6 (2026-11-10) — OK
  - `provider` 6.1.5+1 (2025-08-19) — OK
  - `fl_chart` 1.3.2 (2026-11-27) — OK
  - `photo_manager` 3.12.0 (2026-08-09) — OK
  - `local_auth` 3.0.2 (2026-07-09) — OK
  - `image_picker` 1.2.4 (2026-10-06) — OK (fallback for F13)
  - `shared_preferences` 2.5.6 (2026-10-05) — OK (fallback for F5)
  - `device_calendar` 4.3.3 (2024-09-29) — **DROPPED** (stale >2 years, Gradle risk)
- **Workspace:** Moved draft `lifecache_core` to `C:\dev\SPECTOv`, initialized git, added `.gitignore` and MIT `LICENSE`.
- **In progress:** Installing Flutter SDK to `C:\dev\flutter`.
