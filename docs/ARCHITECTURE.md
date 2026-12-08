# Architecture Overview — English Learning Platform (A1–C1)

## Workspace Layout (`D:\Phone Link`)
- `english_learning_platform/` — Original read-only A1–C1 curriculum, assessments, audio ZIPs, and exports (untouched).
- `content/` — Normalized catalog (`content_catalog.json`) referencing the read-only source dataset.
- `database/` — Offline-first SQLite database (`english_learning.db`, ~14.1 MB) containing all curriculum, vocabulary, grammar, exercises, assessments, roleplays, audio index, and learner progress tables.
- `assets/` — App icons (`icons/app_icon.png`, `app_icon.svg`), CEFR level badges (`images/badge_<LEVEL>.png`), and audio index (`audio/audio_index.json`).
- `scripts/` — Automation scripts (`verify_content.py`, `build_database.py`, `prepare_assets.py`).
- `tests/` — Automated integrity tests (`test_platform_integrity.py`).
- `reports/` — Automated completeness and QA reports (`content_completeness_report.md`, `content_audit_summary.json`).
- `lib/` — Target directory for the mobile application source code.
- `release/` — Target directory for the compiled Android APK.
- `PROJECT_PROGRESS.json` — Persistent project state and next tasks.

## Verified Content Scope
- **5 CEFR Levels:** A1 (160 lessons), A2 (160), B1 (192), B2 (192), C1 (160)
- **108 Units / 864 Lessons**
- **10,560 Vocabulary Entries** (IPA + Uzbek-Latin pronunciation + examples + collocations)
- **864 Grammar Topics** (with Uzbek learner common-mistake notes)
- **9,504 Interactive Exercises** (Multiple Choice, Fill-in-Blank, Sentence Building, Translation)
- **1,728 AI Roleplay Scenarios**
- **114 Assessments** (1 Placement Test, 108 Unit Quizzes, 5 Level Final Tests)
- **1,728 Audio MP3s** (dialogue + reading per lesson across 115 ZIP archives)
