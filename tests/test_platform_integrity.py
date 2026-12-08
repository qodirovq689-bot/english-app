"""Automated integrity tests for D:\\Phone Link English Learning Platform."""

from __future__ import annotations

import json
import sqlite3
import unittest
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Phone Link")
SOURCE_ROOT = PROJECT_ROOT / "english_learning_platform"
DB_PATH = PROJECT_ROOT / "database" / "english_learning.db"


class PlatformIntegrityTests(unittest.TestCase):
    def test_required_directories_exist(self) -> None:
        required = [
            "content",
            "lib",
            "database",
            "assets",
            "scripts",
            "tests",
            "docs",
            "reports",
            "release",
        ]
        for folder in required:
            self.assertTrue((PROJECT_ROOT / folder).is_dir(), f"Missing directory: {folder}")

    def test_source_dataset_untouched_and_complete(self) -> None:
        expected = {"A1": 160, "A2": 160, "B1": 192, "B2": 192, "C1": 160}
        for lv, count in expected.items():
            files = list((SOURCE_ROOT / "curriculum" / lv / "lessons").glob("*.json"))
            self.assertEqual(len(files), count, f"Unexpected lesson count for {lv}")

    def test_audit_report_passed(self) -> None:
        summary_path = PROJECT_ROOT / "reports" / "content_audit_summary.json"
        self.assertTrue(summary_path.exists())
        summary = json.loads(summary_path.read_text(encoding="utf-8"))
        self.assertTrue(summary["passed"])
        self.assertEqual(summary["totals"]["lessons"], 864)
        self.assertEqual(summary["totals"]["units"], 108)
        self.assertEqual(summary["totals"]["audio_mp3_verified"], 1728)

    def test_sqlite_database_counts_and_foreign_keys(self) -> None:
        self.assertTrue(DB_PATH.exists())
        conn = sqlite3.connect(DB_PATH)
        try:
            conn.execute("PRAGMA foreign_keys = ON;")
            fk_errors = conn.execute("PRAGMA foreign_key_check;").fetchall()
            self.assertEqual(fk_errors, [], f"Foreign key errors: {fk_errors}")

            expected_counts = {
                "levels": 5,
                "units": 108,
                "lessons": 864,
                "vocabulary": 10560,
                "grammar_topics": 864,
                "exercises": 9504,
                "ai_roleplays": 1728,
                "ai_tutor_tasks": 864,
                "assessments": 114,
                "audio_assets": 1728,
            }
            for table, expected in expected_counts.items():
                actual = conn.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
                self.assertEqual(actual, expected, f"Row count mismatch in {table}")

            # Verify sample lesson query with dialogue, reading, vocabulary, and audio
            lesson = conn.execute(
                "SELECT title_en, dialogue_json, reading_json FROM lessons WHERE lesson_id = ?",
                ("C1_U20_L08",),
            ).fetchone()
            self.assertIsNotNone(lesson)
            self.assertGreater(len(json.loads(lesson[1])["lines"]), 5)
            self.assertGreaterEqual(len(json.loads(lesson[2])["text_en"].split()), 90)

            audio_rows = conn.execute(
                "SELECT kind, file_name FROM audio_assets WHERE lesson_id = ?",
                ("A1_U01_L01",),
            ).fetchall()
            self.assertEqual({r[0] for r in audio_rows}, {"dialogue", "reading"})
        finally:
            conn.close()

    def test_assets_and_catalog_valid(self) -> None:
        png_files = [
            PROJECT_ROOT / "assets" / "icons" / "app_icon.png",
            *[PROJECT_ROOT / "assets" / "images" / f"badge_{lv}.png" for lv in ["A1", "A2", "B1", "B2", "C1"]],
        ]
        for p in png_files:
            self.assertTrue(p.exists(), f"Missing PNG asset: {p}")
            self.assertTrue(p.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"), f"Invalid PNG header: {p}")

        audio_idx = json.loads((PROJECT_ROOT / "assets" / "audio" / "audio_index.json").read_text(encoding="utf-8"))
        self.assertEqual(audio_idx["total_lessons_with_audio"], 864)
        self.assertEqual(audio_idx["total_audio_files"], 1728)

        catalog = json.loads((PROJECT_ROOT / "content" / "content_catalog.json").read_text(encoding="utf-8"))
        self.assertEqual(len(catalog["levels"]), 5)

        # Verify all 1,728 extracted MP3 audio assets exist on disk
        mp3_files = list((PROJECT_ROOT / "assets" / "audio" / "mp3").rglob("*.mp3"))
        self.assertEqual(len(mp3_files), 1728)

        # Verify JSON schemas and Flutter/Android core files exist
        required_files = [
            PROJECT_ROOT / "pubspec.yaml",
            PROJECT_ROOT / "lib" / "main.dart",
            PROJECT_ROOT / "lib" / "app.dart",
            PROJECT_ROOT / "lib" / "data" / "database_helper.dart",
            PROJECT_ROOT / "lib" / "data" / "learning_repository.dart",
            PROJECT_ROOT / "android" / "app" / "build.gradle",
            PROJECT_ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml",
            PROJECT_ROOT / "ios" / "Runner" / "Info.plist",
            PROJECT_ROOT / "ios" / "Podfile",
            PROJECT_ROOT / "ios" / "Runner.xcodeproj" / "project.pbxproj",
            PROJECT_ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset" / "Icon-App-1024x1024@1x.png",
            PROJECT_ROOT / ".github" / "workflows" / "build_ios.yml",
            PROJECT_ROOT / "native_android" / "app" / "build.gradle.kts",
            PROJECT_ROOT / "native_android" / "app" / "src" / "main" / "AndroidManifest.xml",
            PROJECT_ROOT / "release" / "EnglishLearningApp.apk",
            PROJECT_ROOT / "content" / "schemas" / "lesson.schema.json",
            PROJECT_ROOT / "CONTENT_AUDIT_REPORT.md",
        ]
        for f in required_files:
            self.assertTrue(f.exists(), f"Missing deliverable file: {f}")

        import zipfile
        with zipfile.ZipFile(PROJECT_ROOT / "release" / "EnglishLearningApp.apk", "r") as zf:
            names = set(zf.namelist())
            self.assertIn("assets/english_learning.db", names)
            self.assertIn("classes.dex", names)
            mp3s = [n for n in names if n.startswith("assets/audio/mp3/") and n.endswith(".mp3")]
            self.assertEqual(len(mp3s), 1728)


if __name__ == "__main__":
    unittest.main(verbosity=2)
