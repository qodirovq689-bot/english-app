"""Build the SQLite learning database from D:\\Phone Link\\english_learning_platform.

Reads the source A1-C1 JSON dataset in read-only mode and generates
D:\\Phone Link\\database\\english_learning.db with normalized content tables,
search indexes, and learner progress/SRS tables.
"""

from __future__ import annotations

import json
import sqlite3
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Phone Link")
SOURCE_ROOT = PROJECT_ROOT / "english_learning_platform"
DB_PATH = PROJECT_ROOT / "database" / "english_learning.db"
LEVELS = ["A1", "A2", "B1", "B2", "C1"]

SCHEMA_SQL = """
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS metadata (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS levels (
    level_code TEXT PRIMARY KEY,
    sort_order INTEGER NOT NULL,
    name_en TEXT NOT NULL,
    name_uz TEXT NOT NULL,
    planned_units INTEGER NOT NULL,
    planned_lessons INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS units (
    unit_id TEXT PRIMARY KEY,
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    unit_number INTEGER NOT NULL,
    title_en TEXT NOT NULL,
    title_uz TEXT NOT NULL,
    grammar_focus TEXT NOT NULL,
    planned_lessons INTEGER NOT NULL,
    completed_lessons INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS lessons (
    lesson_id TEXT PRIMARY KEY,
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    unit_id TEXT NOT NULL REFERENCES units(unit_id),
    lesson_number INTEGER NOT NULL,
    title_en TEXT NOT NULL,
    title_uz TEXT NOT NULL,
    topic TEXT NOT NULL,
    duration_minutes INTEGER NOT NULL,
    communication_outcome TEXT NOT NULL,
    learning_objectives_json TEXT NOT NULL,
    prerequisites_json TEXT NOT NULL,
    dialogue_json TEXT NOT NULL,
    listening_json TEXT NOT NULL,
    speaking_json TEXT NOT NULL,
    reading_json TEXT NOT NULL,
    writing_json TEXT NOT NULL,
    lesson_summary_json TEXT NOT NULL,
    homework_json TEXT NOT NULL,
    review_schedule_json TEXT NOT NULL,
    assessment_rule_json TEXT NOT NULL,
    content_version TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS vocabulary (
    vocab_id TEXT PRIMARY KEY,
    lesson_id TEXT NOT NULL REFERENCES lessons(lesson_id),
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    en TEXT NOT NULL,
    ipa TEXT NOT NULL,
    pronunciation_uz TEXT NOT NULL,
    uz TEXT NOT NULL,
    part_of_speech TEXT NOT NULL,
    topic TEXT NOT NULL,
    example_en TEXT NOT NULL,
    example_uz TEXT NOT NULL,
    collocations TEXT NOT NULL,
    difficulty INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS grammar_topics (
    grammar_id TEXT PRIMARY KEY,
    lesson_id TEXT NOT NULL REFERENCES lessons(lesson_id),
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    pattern TEXT NOT NULL,
    explanation_uz TEXT NOT NULL,
    forms_json TEXT NOT NULL,
    examples_json TEXT NOT NULL,
    common_mistakes_json TEXT NOT NULL,
    practice_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS exercises (
    exercise_id TEXT PRIMARY KEY,
    lesson_id TEXT NOT NULL REFERENCES lessons(lesson_id),
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    exercise_type TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    payload_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS ai_roleplays (
    roleplay_id TEXT PRIMARY KEY,
    lesson_id TEXT NOT NULL REFERENCES lessons(lesson_id),
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    scenario TEXT NOT NULL,
    ai_role TEXT NOT NULL,
    learner_role TEXT NOT NULL,
    goal TEXT NOT NULL,
    difficulty TEXT NOT NULL,
    useful_expressions_json TEXT NOT NULL,
    completion_criteria_json TEXT NOT NULL,
    feedback_rubric_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS assessments (
    assessment_id TEXT PRIMARY KEY,
    level_code TEXT,
    unit_id TEXT,
    assessment_type TEXT NOT NULL,
    duration_minutes INTEGER NOT NULL,
    pass_percent INTEGER,
    max_points INTEGER,
    items_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS audio_assets (
    file_name TEXT PRIMARY KEY,
    lesson_id TEXT NOT NULL REFERENCES lessons(lesson_id),
    kind TEXT NOT NULL,
    archive_path TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS ai_tutor_tasks (
    lesson_id TEXT PRIMARY KEY REFERENCES lessons(lesson_id),
    level_code TEXT NOT NULL REFERENCES levels(level_code),
    target_grammar TEXT NOT NULL,
    target_vocabulary_json TEXT NOT NULL,
    conversation_task TEXT NOT NULL
);

-- Learner runtime tables (empty until app usage)
CREATE TABLE IF NOT EXISTS user_profile (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    first_name TEXT NOT NULL DEFAULT 'O''quvchi',
    current_level TEXT NOT NULL DEFAULT 'A1',
    daily_goal_minutes INTEGER NOT NULL DEFAULT 15,
    streak_days INTEGER NOT NULL DEFAULT 0,
    total_xp INTEGER NOT NULL DEFAULT 0,
    theme_mode TEXT NOT NULL DEFAULT 'system',
    playback_speed REAL NOT NULL DEFAULT 1.0,
    unlocked_levels_json TEXT NOT NULL DEFAULT '["A1"]',
    last_lesson_id TEXT,
    updated_utc TEXT
);

CREATE TABLE IF NOT EXISTS lesson_progress (
    lesson_id TEXT PRIMARY KEY REFERENCES lessons(lesson_id),
    status TEXT NOT NULL DEFAULT 'not_started',
    current_step_index INTEGER NOT NULL DEFAULT 0,
    completed_steps_json TEXT NOT NULL DEFAULT '[]',
    exercise_score_percent REAL NOT NULL DEFAULT 0,
    speaking_completed INTEGER NOT NULL DEFAULT 0,
    writing_completed INTEGER NOT NULL DEFAULT 0,
    homework_done_json TEXT NOT NULL DEFAULT '[]',
    last_opened_utc TEXT,
    completed_at_utc TEXT
);

CREATE TABLE IF NOT EXISTS writing_submissions (
    lesson_id TEXT PRIMARY KEY REFERENCES lessons(lesson_id),
    draft_text TEXT NOT NULL DEFAULT '',
    submitted_utc TEXT
);

CREATE TABLE IF NOT EXISTS vocabulary_srs (
    vocab_id TEXT PRIMARY KEY REFERENCES vocabulary(vocab_id),
    step INTEGER NOT NULL DEFAULT 0,
    mastery_score INTEGER NOT NULL DEFAULT 0,
    next_review_utc TEXT,
    last_reviewed_utc TEXT
);

CREATE TABLE IF NOT EXISTS assessment_attempts (
    attempt_id INTEGER PRIMARY KEY AUTOINCREMENT,
    assessment_id TEXT NOT NULL REFERENCES assessments(assessment_id),
    score_points INTEGER NOT NULL,
    max_points INTEGER NOT NULL,
    percent REAL NOT NULL,
    passed INTEGER NOT NULL,
    estimated_level TEXT,
    answers_json TEXT NOT NULL DEFAULT '[]',
    attempted_at_utc TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS daily_activity (
    activity_date TEXT PRIMARY KEY,
    minutes_studied INTEGER NOT NULL DEFAULT 0,
    words_learned INTEGER NOT NULL DEFAULT 0,
    lessons_completed INTEGER NOT NULL DEFAULT 0,
    xp_earned INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS ai_tutor_messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    lesson_id TEXT,
    roleplay_id TEXT,
    sender TEXT NOT NULL,
    message_text TEXT NOT NULL,
    correction_json TEXT,
    created_utc TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_units_level ON units(level_code, unit_number);
CREATE INDEX IF NOT EXISTS idx_lessons_unit ON lessons(unit_id, lesson_number);
CREATE INDEX IF NOT EXISTS idx_vocab_lesson ON vocabulary(lesson_id);
CREATE INDEX IF NOT EXISTS idx_vocab_en ON vocabulary(en);
CREATE INDEX IF NOT EXISTS idx_grammar_lesson ON grammar_topics(lesson_id);
CREATE INDEX IF NOT EXISTS idx_exercises_lesson ON exercises(lesson_id, exercise_type);
CREATE INDEX IF NOT EXISTS idx_roleplays_lesson ON ai_roleplays(lesson_id);
CREATE INDEX IF NOT EXISTS idx_audio_lesson ON audio_assets(lesson_id, kind);
"""


def build_database() -> dict[str, int]:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp_db = DB_PATH.with_suffix(".db.tmp")
    if tmp_db.exists():
        tmp_db.unlink()

    conn = sqlite3.connect(tmp_db)
    try:
        conn.executescript(SCHEMA_SQL)

        content_ver = json.loads((SOURCE_ROOT / "metadata" / "content_version.json").read_text(encoding="utf-8"))
        tutor_cfg = json.loads((SOURCE_ROOT / "ai_tutor" / "tutor_config.json").read_text(encoding="utf-8"))
        scoring_rubric = json.loads((SOURCE_ROOT / "assessments" / "scoring_rubric.json").read_text(encoding="utf-8"))

        conn.executemany(
            "INSERT INTO metadata(key, value) VALUES (?, ?)",
            [
                ("content_version", json.dumps(content_ver, ensure_ascii=False)),
                ("tutor_config", json.dumps(tutor_cfg, ensure_ascii=False)),
                ("scoring_rubric", json.dumps(scoring_rubric, ensure_ascii=False)),
            ],
        )

        counts = {
            "levels": 0,
            "units": 0,
            "lessons": 0,
            "vocabulary": 0,
            "grammar_topics": 0,
            "exercises": 0,
            "ai_roleplays": 0,
            "ai_tutor_tasks": 0,
            "assessments": 0,
            "audio_assets": 0,
        }

        for idx, lv in enumerate(LEVELS, start=1):
            lv_data = json.loads((SOURCE_ROOT / "curriculum" / lv / "level.json").read_text(encoding="utf-8"))
            conn.execute(
                """
                INSERT INTO levels(level_code, sort_order, name_en, name_uz, planned_units, planned_lessons)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    lv_data["level"],
                    idx,
                    lv_data["name_en"],
                    lv_data["name_uz"],
                    lv_data["planned_units"],
                    lv_data["planned_lessons"],
                ),
            )
            counts["levels"] += 1

            for unit_file in sorted((SOURCE_ROOT / "curriculum" / lv / "units").glob("*.json")):
                ud = json.loads(unit_file.read_text(encoding="utf-8"))
                conn.execute(
                    """
                    INSERT INTO units(unit_id, level_code, unit_number, title_en, title_uz, grammar_focus, planned_lessons, completed_lessons)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        ud["unit_id"],
                        ud["level"],
                        ud["unit_number"],
                        ud["title_en"],
                        ud["title_uz"],
                        ud["grammar_focus"],
                        ud["planned_lessons"],
                        ud["completed_lessons"],
                    ),
                )
                counts["units"] += 1

            for lesson_file in sorted((SOURCE_ROOT / "curriculum" / lv / "lessons").glob("*.json")):
                ld = json.loads(lesson_file.read_text(encoding="utf-8"))
                lid = ld["lesson_id"]
                conn.execute(
                    """
                    INSERT INTO lessons(
                        lesson_id, level_code, unit_id, lesson_number, title_en, title_uz, topic,
                        duration_minutes, communication_outcome, learning_objectives_json, prerequisites_json,
                        dialogue_json, listening_json, speaking_json, reading_json, writing_json,
                        lesson_summary_json, homework_json, review_schedule_json, assessment_rule_json, content_version
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        lid,
                        ld["level"],
                        ld["unit_id"],
                        ld["lesson_number"],
                        ld["title_en"],
                        ld["title_uz"],
                        ld["topic"],
                        ld["duration_minutes"],
                        ld["communication_outcome"],
                        json.dumps(ld["learning_objectives"], ensure_ascii=False),
                        json.dumps(ld["prerequisites"], ensure_ascii=False),
                        json.dumps(ld["dialogue"], ensure_ascii=False),
                        json.dumps(ld["listening"], ensure_ascii=False),
                        json.dumps(ld["speaking"], ensure_ascii=False),
                        json.dumps(ld["reading"], ensure_ascii=False),
                        json.dumps(ld["writing"], ensure_ascii=False),
                        json.dumps(ld["lesson_summary"], ensure_ascii=False),
                        json.dumps(ld["homework"], ensure_ascii=False),
                        json.dumps(ld["review_schedule"], ensure_ascii=False),
                        json.dumps(ld["assessment"], ensure_ascii=False),
                        ld["content_version"],
                    ),
                )
                counts["lessons"] += 1

                for v in ld["vocabulary"]:
                    conn.execute(
                        """
                        INSERT INTO vocabulary(
                            vocab_id, lesson_id, level_code, en, ipa, pronunciation_uz, uz,
                            part_of_speech, topic, example_en, example_uz, collocations, difficulty
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            v["vocab_id"],
                            lid,
                            ld["level"],
                            v["en"],
                            v["ipa"],
                            v["pronunciation_uz"],
                            v["uz"],
                            v.get("part_of_speech", v.get("pos", "")),
                            v.get("topic", ld["topic"]),
                            v["example_en"],
                            v["example_uz"],
                            v.get("collocations", v.get("collocation", "")),
                            int(v.get("difficulty", 1)),
                        ),
                    )
                    counts["vocabulary"] += 1

                for g in ld["grammar"]:
                    conn.execute(
                        """
                        INSERT INTO grammar_topics(
                            grammar_id, lesson_id, level_code, pattern, explanation_uz,
                            forms_json, examples_json, common_mistakes_json, practice_json
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            g["grammar_id"],
                            lid,
                            ld["level"],
                            g["pattern"],
                            g["explanation_uz"],
                            json.dumps(g["forms"], ensure_ascii=False),
                            json.dumps(g["examples"], ensure_ascii=False),
                            json.dumps(g["common_mistakes_uz_learners"], ensure_ascii=False),
                            json.dumps(g.get("practice", []), ensure_ascii=False),
                        ),
                    )
                    counts["grammar_topics"] += 1

                ex_root = ld["exercises"]
                sort_idx = 0
                for ex_type in ["multiple_choice", "fill_in_blank", "sentence_building", "translation"]:
                    for item in ex_root[ex_type]:
                        sort_idx += 1
                        conn.execute(
                            """
                            INSERT INTO exercises(exercise_id, lesson_id, level_code, exercise_type, sort_order, payload_json)
                            VALUES (?, ?, ?, ?, ?, ?)
                            """,
                            (
                                item["id"],
                                lid,
                                ld["level"],
                                ex_type,
                                sort_idx,
                                json.dumps(item, ensure_ascii=False),
                            ),
                        )
                        counts["exercises"] += 1

                for rp in ld["ai_roleplays"]:
                    conn.execute(
                        """
                        INSERT INTO ai_roleplays(
                            roleplay_id, lesson_id, level_code, scenario, ai_role, learner_role,
                            goal, difficulty, useful_expressions_json, completion_criteria_json, feedback_rubric_json
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            rp["roleplay_id"],
                            lid,
                            ld["level"],
                            rp["scenario"],
                            rp["ai_role"],
                            rp["learner_role"],
                            rp["goal"],
                            rp["difficulty"],
                            json.dumps(rp["useful_expressions"], ensure_ascii=False),
                            json.dumps(rp["completion_criteria"], ensure_ascii=False),
                            json.dumps(rp["feedback_rubric"], ensure_ascii=False),
                        ),
                    )
                    counts["ai_roleplays"] += 1

            # Level unit quizzes and final test
            for af in sorted((SOURCE_ROOT / "assessments" / lv).glob("*.json")):
                ad = json.loads(af.read_text(encoding="utf-8"))
                conn.execute(
                    """
                    INSERT INTO assessments(
                        assessment_id, level_code, unit_id, assessment_type,
                        duration_minutes, pass_percent, max_points, items_json
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        ad["assessment_id"],
                        ad.get("level", lv),
                        ad.get("unit_id"),
                        ad["type"],
                        int(ad.get("duration_minutes", 20)),
                        ad.get("pass_percent"),
                        ad.get("max_points"),
                        json.dumps(ad["items"], ensure_ascii=False),
                    ),
                )
                counts["assessments"] += 1

            # AI tutor lesson tasks
            lt_data = json.loads((SOURCE_ROOT / "ai_tutor" / "lesson_tasks" / f"{lv}.json").read_text(encoding="utf-8"))
            for item in lt_data["items"]:
                conn.execute(
                    """
                    INSERT INTO ai_tutor_tasks(
                        lesson_id, level_code, target_grammar, target_vocabulary_json, conversation_task
                    ) VALUES (?, ?, ?, ?, ?)
                    """,
                    (
                        item["lesson_id"],
                        item["level"],
                        item["target_grammar"],
                        json.dumps(item["target_vocabulary"], ensure_ascii=False),
                        item["conversation_task"],
                    ),
                )
                counts["ai_tutor_tasks"] += 1

        # Placement test
        pt = json.loads((SOURCE_ROOT / "assessments" / "placement_test.json").read_text(encoding="utf-8"))
        conn.execute(
            """
            INSERT INTO assessments(
                assessment_id, level_code, unit_id, assessment_type,
                duration_minutes, pass_percent, max_points, items_json
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                pt["assessment_id"],
                None,
                None,
                pt["type"],
                int(pt.get("duration_minutes", 30)),
                None,
                sum(int(i.get("points", 1)) for i in pt["items"]),
                json.dumps(pt["items"], ensure_ascii=False),
            ),
        )
        counts["assessments"] += 1

        # Audio manifest
        am = json.loads((SOURCE_ROOT / "audio" / "audio_manifest.json").read_text(encoding="utf-8"))
        for item in am["items"]:
            conn.execute(
                """
                INSERT INTO audio_assets(file_name, lesson_id, kind, archive_path)
                VALUES (?, ?, ?, ?)
                """,
                (
                    item["file"],
                    item["lesson_id"],
                    item["kind"],
                    item["archive"],
                ),
            )
            counts["audio_assets"] += 1

        # Default learner profile row
        conn.execute(
            "INSERT INTO user_profile(id, first_name, current_level, daily_goal_minutes) VALUES (1, 'Learner', 'A1', 15)"
        )

        conn.commit()
    finally:
        conn.close()

    if DB_PATH.exists():
        DB_PATH.unlink()
    tmp_db.replace(DB_PATH)
    return counts


if __name__ == "__main__":
    summary = build_database()
    size_mb = DB_PATH.stat().st_size / (1024 * 1024)
    print(f"Built {DB_PATH} ({size_mb:.2f} MB):")
    print(json.dumps(summary, indent=2))
