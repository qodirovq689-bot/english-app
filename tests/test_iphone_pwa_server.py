"""End-to-end HTTP tests for the iPhone PWA server and APIs."""

from __future__ import annotations

import json
import shutil
import sys
import tempfile
import threading
import unittest
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(r"D:\Phone Link\scripts")))
import serve_iphone_app  # noqa: E402


class IphonePwaServerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp_dir = Path(tempfile.mkdtemp(prefix="pwa_test_"))
        cls.orig_db = serve_iphone_app.DB_PATH
        cls.test_db = cls.tmp_dir / "test_english_learning.db"
        shutil.copy2(cls.orig_db, cls.test_db)
        serve_iphone_app.DB_PATH = cls.test_db

        cls.server = serve_iphone_app.create_server("127.0.0.1", 0)
        cls.port = cls.server.server_address[1]
        cls.base = f"http://127.0.0.1:{cls.port}"
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()
        serve_iphone_app.DB_PATH = cls.orig_db
        shutil.rmtree(cls.tmp_dir, ignore_errors=True)

    def _get(self, path: str, headers: dict[str, str] | None = None):
        req = urllib.request.Request(f"{self.base}{path}", headers=headers or {})
        return urllib.request.urlopen(req, timeout=10)

    def _post_json(self, path: str, payload: dict) -> dict:
        data = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            f"{self.base}{path}",
            data=data,
            method="POST",
            headers={"Content-Type": "application/json"},
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            self.assertEqual(resp.status, 200)
            return json.loads(resp.read().decode("utf-8"))

    def test_pwa_shell_and_ios_icons(self) -> None:
        with self._get("/") as r:
            self.assertEqual(r.status, 200)
            html = r.read().decode("utf-8")
            self.assertIn("apple-mobile-web-app-capable", html)
            self.assertIn("apple-touch-icon", html)

        with self._get("/manifest.webmanifest") as r:
            self.assertEqual(r.status, 200)
            mf = json.loads(r.read().decode("utf-8"))
            self.assertEqual(mf["display"], "standalone")

        with self._get("/sw.js") as r:
            self.assertEqual(r.status, 200)
            self.assertIn("CACHE_NAME", r.read().decode("utf-8"))

        with self._get("/assets/icons/apple-touch-icon.png") as r:
            self.assertEqual(r.status, 200)
            self.assertTrue(r.read().startswith(b"\x89PNG\r\n\x1a\n"))

    def test_curriculum_vocab_and_assessments_api(self) -> None:
        with self._get("/api/overview") as r:
            ov = json.loads(r.read().decode("utf-8"))
            self.assertEqual(len(ov["levels"]), 5)
            self.assertEqual(ov["totals"]["lessons"], 864)
            self.assertEqual(ov["totals"]["vocabulary"], 10560)

        with self._get("/api/levels/A1/units") as r:
            units = json.loads(r.read().decode("utf-8"))
            self.assertEqual(len(units["units"]), 20)

        with self._get("/api/units/A1_U01/lessons") as r:
            u1 = json.loads(r.read().decode("utf-8"))
            self.assertEqual(len(u1["lessons"]), 8)
            self.assertEqual(u1["quiz"]["assessment_id"], "A1_U01_QUIZ")

        with self._get("/api/lessons/A1_U01_L01") as r:
            l1 = json.loads(r.read().decode("utf-8"))
            self.assertEqual(l1["lesson_id"], "A1_U01_L01")
            self.assertEqual(l1["audio_urls"]["dialogue"], "/api/audio/A1_U01_L01/dialogue")
            self.assertEqual(l1["audio_urls"]["reading"], "/api/audio/A1_U01_L01/reading")

        with self._get("/api/units/A1_U01/bundle") as r:
            bundle = json.loads(r.read().decode("utf-8"))
            self.assertEqual(len(bundle["lessons"]), 8)

        with self._get("/api/vocabulary?level=A1&q=hello") as r:
            voc = json.loads(r.read().decode("utf-8"))
            self.assertGreaterEqual(voc["total"], 1)

        with self._get("/api/assessments/PLACEMENT") as r:
            pt = json.loads(r.read().decode("utf-8"))
            self.assertEqual(pt["assessment_id"], "PLACEMENT")
            self.assertGreater(len(pt["items"]), 10)

    def test_audio_streaming_and_ios_byte_range(self) -> None:
        with self._get("/api/audio/A1_U01_L01/dialogue") as r:
            self.assertEqual(r.status, 200)
            self.assertEqual(r.headers.get("Accept-Ranges"), "bytes")
            full_bytes = r.read()
            self.assertGreater(len(full_bytes), 1000)

        with self._get("/api/audio/A1_U01_L01/dialogue", headers={"Range": "bytes=0-511"}) as r:
            self.assertEqual(r.status, 206)
            part = r.read()
            self.assertEqual(len(part), 512)
            self.assertEqual(part, full_bytes[:512])

    def test_progress_mutations(self) -> None:
        res = self._post_json(
            "/api/progress/lesson",
            {"lesson_id": "A1_U01_L01", "exercise_score_percent": 90, "speaking_completed": 1, "writing_completed": 1},
        )
        self.assertTrue(res["ok"])
        self.assertEqual(res["status"], "completed")

        vocab_res = self._post_json("/api/progress/vocab", {"vocab_id": "A1_U01_L01_V01", "remembered": True})
        self.assertTrue(vocab_res["ok"])
        self.assertEqual(vocab_res["step"], 2)

        prof_res = self._post_json("/api/profile", {"first_name": "Ali", "current_level": "A2", "daily_goal_minutes": 20})
        self.assertTrue(prof_res["ok"])
        self.assertEqual(prof_res["profile"]["first_name"], "Ali")
        self.assertEqual(prof_res["profile"]["current_level"], "A2")


if __name__ == "__main__":
    unittest.main(verbosity=2)
