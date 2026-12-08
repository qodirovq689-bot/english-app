"""Local HTTP server for the iPhone Offline-Ready English Learning PWA.

Serves D:\\Phone Link\\lib\\pwa\\, D:\\Phone Link\\assets\\, REST APIs backed by
D:\\Phone Link\\database\\english_learning.db, and byte-range MP3 streams
directly from D:\\Phone Link\\english_learning_platform\\audio\\*.zip.
"""

from __future__ import annotations

import argparse
import datetime
import json
import mimetypes
import re
import socket
import sqlite3
import threading
import urllib.parse
import zipfile
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Phone Link")
PWA_ROOT = PROJECT_ROOT / "lib" / "pwa"
ASSETS_ROOT = PROJECT_ROOT / "assets"
SOURCE_ROOT = PROJECT_ROOT / "english_learning_platform"
DB_PATH = PROJECT_ROOT / "database" / "english_learning.db"

SRS_DAYS = {0: 0, 1: 1, 2: 3, 3: 7, 4: 14, 5: 30}
DB_LOCK = threading.Lock()


def _build_zip_entry_map() -> dict[tuple[str, str], str]:
    """Map (archive_rel_path, file_name) -> internal zip member path."""
    mapping: dict[tuple[str, str], str] = {}
    for zp in sorted((SOURCE_ROOT / "audio").glob("*.zip")):
        rel_arch = f"audio/{zp.name}"
        with zipfile.ZipFile(zp, "r") as zf:
            for name in zf.namelist():
                if name.endswith(".mp3"):
                    mapping[(rel_arch, Path(name).name)] = name
    return mapping


ZIP_MEMBER_MAP = _build_zip_entry_map()


def _get_conn() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn


def _utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).isoformat()


def _detect_lan_ips() -> list[str]:
    ips: list[str] = []
    try:
        hostname = socket.gethostname()
        for info in socket.getaddrinfo(hostname, None, socket.AF_INET):
            ip = info[4][0]
            if not ip.startswith("127.") and ip not in ips:
                ips.append(ip)
    except OSError:
        pass
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            ip = s.getsockname()[0]
            if ip and not ip.startswith("127.") and ip not in ips:
                ips.insert(0, ip)
    except OSError:
        pass
    return ips


class AppRequestHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format: str, *args) -> None:  # noqa: A002
        return

    def _send_bytes(self, status: int, content_type: str, body: bytes, extra_headers: dict[str, str] | None = None) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-cache" if content_type.startswith("application/json") else "public, max-age=300")
        if extra_headers:
            for k, v in extra_headers.items():
                self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _send_json(self, payload: object, status: int = HTTPStatus.OK) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(status, "application/json; charset=utf-8", raw)

    def _read_json_body(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0:
            return {}
        raw = self.rfile.read(length)
        return json.loads(raw.decode("utf-8"))

    def _send_range_bytes(self, content_type: str, data: bytes) -> None:
        total = len(data)
        range_hdr = self.headers.get("Range")
        headers = {"Accept-Ranges": "bytes"}
        if range_hdr:
            m = re.match(r"bytes=(\d*)-(\d*)", range_hdr.strip())
            if m:
                start_s, end_s = m.groups()
                if start_s == "" and end_s != "":
                    suffix = int(end_s)
                    start = max(0, total - suffix)
                    end = total - 1
                else:
                    start = int(start_s) if start_s else 0
                    end = int(end_s) if end_s else total - 1
                end = min(end, total - 1)
                if start > end or start >= total:
                    self.send_response(HTTPStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
                    self.send_header("Content-Range", f"bytes */{total}")
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                chunk = data[start : end + 1]
                headers["Content-Range"] = f"bytes {start}-{end}/{total}"
                self._send_bytes(HTTPStatus.PARTIAL_CONTENT, content_type, chunk, headers)
                return
        self._send_bytes(HTTPStatus.OK, content_type, data, headers)

    def do_HEAD(self) -> None:  # noqa: N802
        self.do_GET()

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = urllib.parse.unquote(parsed.path)
        query = urllib.parse.parse_qs(parsed.query)

        try:
            if path == "/api/health":
                self._send_json({"status": "ok", "db": str(DB_PATH)})
                return
            if path == "/api/overview":
                self._handle_overview()
                return
            if path.startswith("/api/levels/") and path.endswith("/units"):
                parts = path.strip("/").split("/")
                if len(parts) == 4:
                    self._handle_level_units(parts[2].upper())
                    return
            if path.startswith("/api/units/") and path.endswith("/lessons"):
                parts = path.strip("/").split("/")
                if len(parts) == 4:
                    self._handle_unit_lessons(parts[2])
                    return
            if path.startswith("/api/units/") and path.endswith("/bundle"):
                parts = path.strip("/").split("/")
                if len(parts) == 4:
                    self._handle_unit_bundle(parts[2])
                    return
            if path.startswith("/api/lessons/"):
                lid = path.strip("/").split("/")[-1]
                self._handle_lesson_detail(lid)
                return
            if path == "/api/vocabulary":
                self._handle_vocabulary(query)
                return
            if path == "/api/assessments":
                self._handle_assessments_list()
                return
            if path.startswith("/api/assessments/"):
                aid = path.strip("/").split("/")[-1]
                self._handle_assessment_detail(aid)
                return
            if path.startswith("/api/audio/"):
                parts = path.strip("/").split("/")
                if len(parts) == 4:
                    self._handle_audio(parts[2], parts[3])
                    return
            if path == "/api/progress":
                self._handle_progress_summary()
                return

            # Static files
            self._handle_static(path)
        except Exception as exc:
            self._send_json({"error": str(exc)}, HTTPStatus.INTERNAL_SERVER_ERROR)

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = urllib.parse.unquote(parsed.path)
        try:
            body = self._read_json_body()
            if path == "/api/progress/lesson":
                self._handle_save_lesson_progress(body)
                return
            if path == "/api/progress/vocab":
                self._handle_save_vocab_srs(body)
                return
            if path == "/api/progress/assessment":
                self._handle_save_assessment(body)
                return
            if path == "/api/profile":
                self._handle_update_profile(body)
                return
            self._send_json({"error": "Not found"}, HTTPStatus.NOT_FOUND)
        except Exception as exc:
            self._send_json({"error": str(exc)}, HTTPStatus.BAD_REQUEST)

    def _handle_overview(self) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                profile = dict(conn.execute("SELECT * FROM user_profile WHERE id = 1").fetchone())
                levels_rows = conn.execute(
                    """
                    SELECT l.*,
                           COUNT(DISTINCT lp.lesson_id) AS completed_lessons
                    FROM levels l
                    LEFT JOIN lessons ls ON ls.level_code = l.level_code
                    LEFT JOIN lesson_progress lp ON lp.lesson_id = ls.lesson_id AND lp.status = 'completed'
                    GROUP BY l.level_code
                    ORDER BY l.sort_order
                    """
                ).fetchall()
                now_utc = _utc_now()
                due_vocab = conn.execute(
                    "SELECT COUNT(*) FROM vocabulary_srs WHERE next_review_utc IS NOT NULL AND next_review_utc <= ?",
                    (now_utc,),
                ).fetchone()[0]
                last_lesson = conn.execute(
                    """
                    SELECT lp.lesson_id, l.title_en, l.title_uz, l.level_code, lp.completed_at_utc
                    FROM lesson_progress lp
                    JOIN lessons l ON l.lesson_id = lp.lesson_id
                    ORDER BY lp.completed_at_utc DESC
                    LIMIT 1
                    """
                ).fetchone()
                total_vocab = conn.execute("SELECT COUNT(*) FROM vocabulary").fetchone()[0]
                total_lessons = conn.execute("SELECT COUNT(*) FROM lessons").fetchone()[0]
                self._send_json(
                    {
                        "profile": profile,
                        "levels": [dict(r) for r in levels_rows],
                        "due_vocab_count": due_vocab,
                        "last_lesson": dict(last_lesson) if last_lesson else None,
                        "totals": {"lessons": total_lessons, "vocabulary": total_vocab},
                    }
                )
            finally:
                conn.close()

    def _handle_level_units(self, level: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                units = conn.execute(
                    """
                    SELECT u.*,
                           SUM(CASE WHEN lp.status = 'completed' THEN 1 ELSE 0 END) AS user_completed_lessons,
                           a.assessment_id AS quiz_id
                    FROM units u
                    LEFT JOIN lessons l ON l.unit_id = u.unit_id
                    LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
                    LEFT JOIN assessments a ON a.unit_id = u.unit_id AND a.assessment_type = 'unit_quiz'
                    WHERE u.level_code = ?
                    GROUP BY u.unit_id
                    ORDER BY u.unit_number
                    """,
                    (level,),
                ).fetchall()
                if not units:
                    self._send_json({"error": f"Unknown level {level}"}, HTTPStatus.NOT_FOUND)
                    return
                self._send_json({"level": level, "units": [dict(r) for r in units]})
            finally:
                conn.close()

    def _handle_unit_lessons(self, unit_id: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                unit = conn.execute("SELECT * FROM units WHERE unit_id = ?", (unit_id,)).fetchone()
                if not unit:
                    self._send_json({"error": f"Unknown unit {unit_id}"}, HTTPStatus.NOT_FOUND)
                    return
                rows = conn.execute(
                    """
                    SELECT l.lesson_id, l.level_code, l.unit_id, l.lesson_number,
                           l.title_en, l.title_uz, l.topic, l.duration_minutes,
                           l.communication_outcome,
                           COALESCE(lp.status, 'not_started') AS status,
                           COALESCE(lp.exercise_score_percent, 0) AS exercise_score_percent,
                           COALESCE(lp.speaking_completed, 0) AS speaking_completed,
                           COALESCE(lp.writing_completed, 0) AS writing_completed
                    FROM lessons l
                    LEFT JOIN lesson_progress lp ON lp.lesson_id = l.lesson_id
                    WHERE l.unit_id = ?
                    ORDER BY l.lesson_number
                    """,
                    (unit_id,),
                ).fetchall()
                quiz = conn.execute(
                    "SELECT assessment_id, duration_minutes, pass_percent, max_points FROM assessments WHERE unit_id = ?",
                    (unit_id,),
                ).fetchone()
                self._send_json(
                    {
                        "unit": dict(unit),
                        "quiz": dict(quiz) if quiz else None,
                        "lessons": [dict(r) for r in rows],
                    }
                )
            finally:
                conn.close()

    def _load_lesson_payload(self, conn: sqlite3.Connection, lesson_id: str) -> dict | None:
        row = conn.execute("SELECT * FROM lessons WHERE lesson_id = ?", (lesson_id,)).fetchone()
        if not row:
            return None
        vocab = [
            dict(r)
            for r in conn.execute(
                """
                SELECT v.*, COALESCE(s.step, 0) AS srs_step, COALESCE(s.mastery_score, 0) AS mastery_score
                FROM vocabulary v
                LEFT JOIN vocabulary_srs s ON s.vocab_id = v.vocab_id
                WHERE v.lesson_id = ?
                ORDER BY v.vocab_id
                """,
                (lesson_id,),
            ).fetchall()
        ]
        grammar = []
        for gr in conn.execute("SELECT * FROM grammar_topics WHERE lesson_id = ?", (lesson_id,)).fetchall():
            grammar.append(
                {
                    "grammar_id": gr["grammar_id"],
                    "pattern": gr["pattern"],
                    "explanation_uz": gr["explanation_uz"],
                    "forms": json.loads(gr["forms_json"]),
                    "examples": json.loads(gr["examples_json"]),
                    "common_mistakes_uz_learners": json.loads(gr["common_mistakes_json"]),
                    "practice": json.loads(gr["practice_json"]),
                }
            )
        exercises: dict[str, list] = {
            "multiple_choice": [],
            "fill_in_blank": [],
            "sentence_building": [],
            "translation": [],
        }
        for er in conn.execute(
            "SELECT exercise_type, payload_json FROM exercises WHERE lesson_id = ? ORDER BY sort_order",
            (lesson_id,),
        ).fetchall():
            exercises[er["exercise_type"]].append(json.loads(er["payload_json"]))

        roleplays = []
        for rr in conn.execute("SELECT * FROM ai_roleplays WHERE lesson_id = ?", (lesson_id,)).fetchall():
            roleplays.append(
                {
                    "roleplay_id": rr["roleplay_id"],
                    "scenario": rr["scenario"],
                    "ai_role": rr["ai_role"],
                    "learner_role": rr["learner_role"],
                    "goal": rr["goal"],
                    "difficulty": rr["difficulty"],
                    "useful_expressions": json.loads(rr["useful_expressions_json"]),
                    "completion_criteria": json.loads(rr["completion_criteria_json"]),
                    "feedback_rubric": json.loads(rr["feedback_rubric_json"]),
                }
            )

        audio = {
            ar["kind"]: f"/api/audio/{lesson_id}/{ar['kind']}"
            for ar in conn.execute("SELECT kind FROM audio_assets WHERE lesson_id = ?", (lesson_id,)).fetchall()
        }
        prog = conn.execute("SELECT * FROM lesson_progress WHERE lesson_id = ?", (lesson_id,)).fetchone()
        return {
            "lesson_id": row["lesson_id"],
            "level_code": row["level_code"],
            "unit_id": row["unit_id"],
            "lesson_number": row["lesson_number"],
            "title_en": row["title_en"],
            "title_uz": row["title_uz"],
            "topic": row["topic"],
            "duration_minutes": row["duration_minutes"],
            "communication_outcome": row["communication_outcome"],
            "learning_objectives": json.loads(row["learning_objectives_json"]),
            "prerequisites": json.loads(row["prerequisites_json"]),
            "vocabulary": vocab,
            "grammar": grammar,
            "dialogue": json.loads(row["dialogue_json"]),
            "listening": json.loads(row["listening_json"]),
            "speaking": json.loads(row["speaking_json"]),
            "reading": json.loads(row["reading_json"]),
            "writing": json.loads(row["writing_json"]),
            "exercises": exercises,
            "ai_roleplays": roleplays,
            "lesson_summary": json.loads(row["lesson_summary_json"]),
            "homework": json.loads(row["homework_json"]),
            "review_schedule": json.loads(row["review_schedule_json"]),
            "assessment_rule": json.loads(row["assessment_rule_json"]),
            "audio_urls": audio,
            "progress": dict(prog)
            if prog
            else {"status": "not_started", "exercise_score_percent": 0, "speaking_completed": 0, "writing_completed": 0},
        }

    def _handle_lesson_detail(self, lesson_id: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                payload = self._load_lesson_payload(conn, lesson_id)
                if not payload:
                    self._send_json({"error": f"Unknown lesson {lesson_id}"}, HTTPStatus.NOT_FOUND)
                    return
                self._send_json(payload)
            finally:
                conn.close()

    def _handle_unit_bundle(self, unit_id: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                lesson_ids = [
                    r[0]
                    for r in conn.execute(
                        "SELECT lesson_id FROM lessons WHERE unit_id = ? ORDER BY lesson_number",
                        (unit_id,),
                    ).fetchall()
                ]
                if not lesson_ids:
                    self._send_json({"error": f"Unknown unit {unit_id}"}, HTTPStatus.NOT_FOUND)
                    return
                bundle = [self._load_lesson_payload(conn, lid) for lid in lesson_ids]
                self._send_json({"unit_id": unit_id, "lessons": bundle})
            finally:
                conn.close()

    def _handle_vocabulary(self, query: dict[str, list[str]]) -> None:
        level = query.get("level", [""])[0].upper()
        q = query.get("q", [""])[0].strip()
        due_only = query.get("due_only", ["0"])[0] == "1"
        limit = min(max(int(query.get("limit", ["40"])[0]), 1), 100)
        offset = max(int(query.get("offset", ["0"])[0]), 0)

        where = []
        params: list[object] = []
        if level in {"A1", "A2", "B1", "B2", "C1"}:
            where.append("v.level_code = ?")
            params.append(level)
        if q:
            where.append("(v.en LIKE ? OR v.uz LIKE ? OR v.topic LIKE ?)")
            like = f"%{q}%"
            params.extend([like, like, like])
        if due_only:
            where.append("s.next_review_utc IS NOT NULL AND s.next_review_utc <= ?")
            params.append(_utc_now())

        clause = ("WHERE " + " AND ".join(where)) if where else ""
        with DB_LOCK:
            conn = _get_conn()
            try:
                total = conn.execute(
                    f"SELECT COUNT(*) FROM vocabulary v LEFT JOIN vocabulary_srs s ON s.vocab_id = v.vocab_id {clause}",
                    params,
                ).fetchone()[0]
                rows = conn.execute(
                    f"""
                    SELECT v.*, COALESCE(s.step, 0) AS srs_step,
                           COALESCE(s.mastery_score, 0) AS mastery_score,
                           s.next_review_utc
                    FROM vocabulary v
                    LEFT JOIN vocabulary_srs s ON s.vocab_id = v.vocab_id
                    {clause}
                    ORDER BY v.vocab_id
                    LIMIT ? OFFSET ?
                    """,
                    [*params, limit, offset],
                ).fetchall()
                self._send_json({"total": total, "items": [dict(r) for r in rows]})
            finally:
                conn.close()

    def _handle_assessments_list(self) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                rows = conn.execute(
                    """
                    SELECT a.assessment_id, a.level_code, a.unit_id, a.assessment_type,
                           a.duration_minutes, a.pass_percent, a.max_points,
                           (SELECT MAX(percent) FROM assessment_attempts t WHERE t.assessment_id = a.assessment_id) AS best_percent,
                           (SELECT MAX(passed) FROM assessment_attempts t WHERE t.assessment_id = a.assessment_id) AS passed
                    FROM assessments a
                    ORDER BY CASE a.assessment_type
                        WHEN 'placement_test' THEN 0
                        WHEN 'level_final' THEN 1
                        ELSE 2 END, a.assessment_id
                    """
                ).fetchall()
                self._send_json({"items": [dict(r) for r in rows]})
            finally:
                conn.close()

    def _handle_assessment_detail(self, assessment_id: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                row = conn.execute("SELECT * FROM assessments WHERE assessment_id = ?", (assessment_id,)).fetchone()
                if not row:
                    self._send_json({"error": f"Unknown assessment {assessment_id}"}, HTTPStatus.NOT_FOUND)
                    return
                attempts = [
                    dict(r)
                    for r in conn.execute(
                        "SELECT * FROM assessment_attempts WHERE assessment_id = ? ORDER BY attempt_id DESC LIMIT 10",
                        (assessment_id,),
                    ).fetchall()
                ]
                self._send_json(
                    {
                        "assessment_id": row["assessment_id"],
                        "level_code": row["level_code"],
                        "unit_id": row["unit_id"],
                        "assessment_type": row["assessment_type"],
                        "duration_minutes": row["duration_minutes"],
                        "pass_percent": row["pass_percent"],
                        "max_points": row["max_points"],
                        "items": json.loads(row["items_json"]),
                        "attempts": attempts,
                    }
                )
            finally:
                conn.close()

    def _handle_audio(self, lesson_id: str, kind: str) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                row = conn.execute(
                    "SELECT file_name, archive_path FROM audio_assets WHERE lesson_id = ? AND kind = ?",
                    (lesson_id, kind),
                ).fetchone()
            finally:
                conn.close()

        if not row:
            self._send_json({"error": f"Audio not found for {lesson_id}/{kind}"}, HTTPStatus.NOT_FOUND)
            return
        member = ZIP_MEMBER_MAP.get((row["archive_path"], row["file_name"]))
        if not member:
            self._send_json({"error": "Audio archive member missing"}, HTTPStatus.NOT_FOUND)
            return

        zip_path = SOURCE_ROOT / row["archive_path"]
        with zipfile.ZipFile(zip_path, "r") as zf:
            mp3_bytes = zf.read(member)
        self._send_range_bytes("audio/mpeg", mp3_bytes)

    def _handle_progress_summary(self) -> None:
        with DB_LOCK:
            conn = _get_conn()
            try:
                completed = conn.execute("SELECT COUNT(*) FROM lesson_progress WHERE status = 'completed'").fetchone()[0]
                vocab_mastered = conn.execute("SELECT COUNT(*) FROM vocabulary_srs WHERE mastery_score >= 80").fetchone()[0]
                passed_tests = conn.execute("SELECT COUNT(DISTINCT assessment_id) FROM assessment_attempts WHERE passed = 1").fetchone()[0]
                profile = dict(conn.execute("SELECT * FROM user_profile WHERE id = 1").fetchone())
                self._send_json(
                    {
                        "profile": profile,
                        "completed_lessons": completed,
                        "vocab_mastered": vocab_mastered,
                        "passed_assessments": passed_tests,
                    }
                )
            finally:
                conn.close()

    def _handle_save_lesson_progress(self, body: dict) -> None:
        lesson_id = body["lesson_id"]
        score = float(body.get("exercise_score_percent", 0))
        speaking = 1 if body.get("speaking_completed") else 0
        writing = 1 if body.get("writing_completed") else 0
        passed = score >= 80.0
        status = body.get("status") or ("completed" if passed else "in_progress")
        now = _utc_now()

        with DB_LOCK:
            conn = _get_conn()
            try:
                prev = conn.execute("SELECT status FROM lesson_progress WHERE lesson_id = ?", (lesson_id,)).fetchone()
                was_completed = prev is not None and prev["status"] == "completed"
                conn.execute(
                    """
                    INSERT INTO lesson_progress(lesson_id, status, exercise_score_percent, speaking_completed, writing_completed, completed_at_utc)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(lesson_id) DO UPDATE SET
                        status = CASE WHEN lesson_progress.status = 'completed' THEN 'completed' ELSE excluded.status END,
                        exercise_score_percent = MAX(lesson_progress.exercise_score_percent, excluded.exercise_score_percent),
                        speaking_completed = MAX(lesson_progress.speaking_completed, excluded.speaking_completed),
                        writing_completed = MAX(lesson_progress.writing_completed, excluded.writing_completed),
                        completed_at_utc = excluded.completed_at_utc
                    """,
                    (lesson_id, status, score, speaking, writing, now),
                )
                if status == "completed" and not was_completed:
                    xp = int(max(20, round(score / 2)))
                    conn.execute(
                        "UPDATE user_profile SET total_xp = total_xp + ?, streak_days = MAX(streak_days, 1), updated_utc = ? WHERE id = 1",
                        (xp, now),
                    )
                    # Enrol lesson vocabulary into spaced repetition if not yet scheduled
                    next_day = (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=1)).isoformat()
                    vocab_ids = [
                        r[0] for r in conn.execute("SELECT vocab_id FROM vocabulary WHERE lesson_id = ?", (lesson_id,)).fetchall()
                    ]
                    for vid in vocab_ids:
                        conn.execute(
                            """
                            INSERT OR IGNORE INTO vocabulary_srs(vocab_id, step, mastery_score, next_review_utc, last_reviewed_utc)
                            VALUES (?, 1, 60, ?, ?)
                            """,
                            (vid, next_day, now),
                        )
                conn.commit()
                self._send_json({"ok": True, "lesson_id": lesson_id, "status": status, "exercise_score_percent": score})
            finally:
                conn.close()

    def _handle_save_vocab_srs(self, body: dict) -> None:
        vocab_id = body["vocab_id"]
        remembered = bool(body.get("remembered", True))
        now_dt = datetime.datetime.now(datetime.timezone.utc)
        now = now_dt.isoformat()
        with DB_LOCK:
            conn = _get_conn()
            try:
                cur = conn.execute("SELECT step, mastery_score FROM vocabulary_srs WHERE vocab_id = ?", (vocab_id,)).fetchone()
                cur_step = cur["step"] if cur else 0
                new_step = min(5, cur_step + 1) if remembered else max(0, cur_step - 1)
                mastery = min(100, new_step * 20)
                next_dt = (now_dt + datetime.timedelta(days=SRS_DAYS[new_step])).isoformat()
                conn.execute(
                    """
                    INSERT INTO vocabulary_srs(vocab_id, step, mastery_score, next_review_utc, last_reviewed_utc)
                    VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT(vocab_id) DO UPDATE SET
                        step = excluded.step,
                        mastery_score = excluded.mastery_score,
                        next_review_utc = excluded.next_review_utc,
                        last_reviewed_utc = excluded.last_reviewed_utc
                    """,
                    (vocab_id, new_step, mastery, next_dt, now),
                )
                conn.commit()
                self._send_json({"ok": True, "vocab_id": vocab_id, "step": new_step, "mastery_score": mastery, "next_review_utc": next_dt})
            finally:
                conn.close()

    def _handle_save_assessment(self, body: dict) -> None:
        assessment_id = body["assessment_id"]
        score_points = int(body["score_points"])
        max_points = int(body["max_points"])
        percent = round((score_points / max(1, max_points)) * 100.0, 1)
        pass_threshold = float(body.get("pass_percent") or 75)
        passed = 1 if percent >= pass_threshold else 0
        now = _utc_now()
        with DB_LOCK:
            conn = _get_conn()
            try:
                conn.execute(
                    """
                    INSERT INTO assessment_attempts(assessment_id, score_points, max_points, percent, passed, attempted_at_utc)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """,
                    (assessment_id, score_points, max_points, percent, passed, now),
                )
                if assessment_id == "PLACEMENT" and body.get("recommended_level") in {"A1", "A2", "B1", "B2", "C1"}:
                    conn.execute(
                        "UPDATE user_profile SET current_level = ?, updated_utc = ? WHERE id = 1",
                        (body["recommended_level"], now),
                    )
                conn.commit()
                self._send_json({"ok": True, "percent": percent, "passed": bool(passed)})
            finally:
                conn.close()

    def _handle_update_profile(self, body: dict) -> None:
        now = _utc_now()
        with DB_LOCK:
            conn = _get_conn()
            try:
                cur = dict(conn.execute("SELECT * FROM user_profile WHERE id = 1").fetchone())
                first_name = str(body.get("first_name", cur["first_name"])).strip() or "Learner"
                level = str(body.get("current_level", cur["current_level"])).upper()
                if level not in {"A1", "A2", "B1", "B2", "C1"}:
                    level = cur["current_level"]
                goal = int(body.get("daily_goal_minutes", cur["daily_goal_minutes"]))
                conn.execute(
                    "UPDATE user_profile SET first_name = ?, current_level = ?, daily_goal_minutes = ?, updated_utc = ? WHERE id = 1",
                    (first_name, level, max(5, min(120, goal)), now),
                )
                conn.commit()
                updated = dict(conn.execute("SELECT * FROM user_profile WHERE id = 1").fetchone())
                self._send_json({"ok": True, "profile": updated})
            finally:
                conn.close()

    def _handle_static(self, path: str) -> None:
        if path in {"", "/"}:
            target = PWA_ROOT / "index.html"
        elif path.startswith("/assets/"):
            rel = path[len("/assets/") :]
            target = (ASSETS_ROOT / rel).resolve()
            if not str(target).startswith(str(ASSETS_ROOT.resolve())):
                self._send_json({"error": "Forbidden"}, HTTPStatus.FORBIDDEN)
                return
        else:
            rel = path.lstrip("/")
            target = (PWA_ROOT / rel).resolve()
            if not str(target).startswith(str(PWA_ROOT.resolve())):
                self._send_json({"error": "Forbidden"}, HTTPStatus.FORBIDDEN)
                return

        if not target.is_file():
            self._send_json({"error": f"Not found: {path}"}, HTTPStatus.NOT_FOUND)
            return

        if target.suffix == ".webmanifest":
            ctype = "application/manifest+json; charset=utf-8"
        elif target.suffix == ".js":
            ctype = "application/javascript; charset=utf-8"
        elif target.suffix == ".css":
            ctype = "text/css; charset=utf-8"
        elif target.suffix == ".html":
            ctype = "text/html; charset=utf-8"
        elif target.suffix == ".svg":
            ctype = "image/svg+xml"
        else:
            ctype = mimetypes.guess_type(str(target))[0] or "application/octet-stream"

        data = target.read_bytes()
        if ctype.startswith("audio/") or ctype.startswith("video/"):
            self._send_range_bytes(ctype, data)
        else:
            self._send_bytes(HTTPStatus.OK, ctype, data)


def create_server(host: str = "0.0.0.0", port: int = 8765) -> ThreadingHTTPServer:
    return ThreadingHTTPServer((host, port), AppRequestHandler)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Run iPhone English Learning PWA server")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()

    srv = create_server(args.host, args.port)
    lan_ips = _detect_lan_ips()
    print(f"iPhone PWA Server running on http://127.0.0.1:{args.port}")
    for ip in lan_ips:
        print(f"iPhone Safari URL (same Wi-Fi): http://{ip}:{args.port}")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        srv.shutdown()
