"""Verify completeness and structural integrity of A1-C1 English learning content.

Reads from D:\\Phone Link\\english_learning_platform without modifying source files,
and writes verification outputs to D:\\Phone Link\\reports\\.
"""

from __future__ import annotations

import collections
import datetime
import glob
import json
import os
import re
import zipfile
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Phone Link")
SOURCE_ROOT = PROJECT_ROOT / "english_learning_platform"
REPORTS_DIR = PROJECT_ROOT / "reports"

EXPECTED_LESSONS = {"A1": 160, "A2": 160, "B1": 192, "B2": 192, "C1": 160}
EXPECTED_UNITS = {"A1": 20, "A2": 20, "B1": 24, "B2": 24, "C1": 20}
VOCAB_RANGES = {"A1": (8, 12), "A2": (10, 14), "B1": (12, 16), "B2": (14, 18), "C1": (12, 18)}
REQUIRED_LESSON_KEYS = [
    "lesson_id",
    "level",
    "unit_id",
    "lesson_number",
    "title_en",
    "title_uz",
    "duration_minutes",
    "topic",
    "learning_objectives",
    "prerequisites",
    "communication_outcome",
    "vocabulary",
    "dialogue",
    "grammar",
    "listening",
    "speaking",
    "reading",
    "writing",
    "exercises",
    "ai_roleplays",
    "lesson_summary",
    "homework",
    "review_schedule",
    "assessment",
    "qa",
    "content_version",
]
CYRILLIC_OR_ODD_RE = re.compile(r"[\u0400-\u04ff\u015f\u015e\u00ad\u200b]")


def _norm_words(text: str) -> list[str]:
    return re.sub(r"[.?,!]", "", text).lower().split()


def verify_all() -> dict:
    issues: dict[str, list[str]] = collections.defaultdict(list)
    level_stats: dict[str, dict] = {}
    all_lesson_ids: set[str] = set()
    grammar_ids: collections.Counter[str] = collections.Counter()

    total_vocab_in_lessons = 0
    total_mc = 0
    total_fb = 0
    total_sb = 0
    total_tr = 0
    total_roleplays = 0
    reading_word_counts: dict[str, list[int]] = collections.defaultdict(list)

    for level in ["A1", "A2", "B1", "B2", "C1"]:
        unit_files = sorted((SOURCE_ROOT / "curriculum" / level / "units").glob("*.json"))
        lesson_files = sorted((SOURCE_ROOT / "curriculum" / level / "lessons").glob("*.json"))

        if len(unit_files) != EXPECTED_UNITS[level]:
            issues["unit_count_mismatch"].append(f"{level}:{len(unit_files)}!={EXPECTED_UNITS[level]}")
        if len(lesson_files) != EXPECTED_LESSONS[level]:
            issues["lesson_count_mismatch"].append(f"{level}:{len(lesson_files)}!={EXPECTED_LESSONS[level]}")

        level_file = SOURCE_ROOT / "curriculum" / level / "level.json"
        if not level_file.exists():
            issues["missing_level_json"].append(level)

        lv_vocab = 0
        lv_exercises = 0

        for lf in lesson_files:
            raw = lf.read_text(encoding="utf-8")
            try:
                data = json.loads(raw)
            except Exception as exc:
                issues["json_parse_error"].append(f"{lf.name}:{exc}")
                continue

            lid = data.get("lesson_id", "")
            if lid != lf.stem:
                issues["lesson_id_mismatch"].append(f"{lid}!={lf.stem}")

            if CYRILLIC_OR_ODD_RE.search(raw):
                issues["cyrillic_or_odd_chars"].append(lid)

            for key in REQUIRED_LESSON_KEYS:
                if key not in data or data[key] in ("", None, [], {}):
                    issues[f"missing_{key}"].append(lid)

            vocab = data.get("vocabulary", [])
            lo, hi = VOCAB_RANGES[level]
            if not (lo <= len(vocab) <= hi):
                issues["vocab_count_out_of_range"].append(f"{lid}:{len(vocab)}")

            seen_words: set[str] = set()
            for item in vocab:
                w = item.get("en", "").lower()
                if w in seen_words:
                    issues["duplicate_vocab_in_lesson"].append(f"{lid}:{w}")
                seen_words.add(w)
                for req in ["vocab_id", "en", "ipa", "pronunciation_uz", "uz", "example_en", "example_uz"]:
                    if not item.get(req):
                        issues["vocab_missing_field"].append(f"{lid}:{w}:{req}")
            lv_vocab += len(vocab)
            total_vocab_in_lessons += len(vocab)

            ex = data.get("exercises", {})
            mc = ex.get("multiple_choice", [])
            fb = ex.get("fill_in_blank", [])
            sb = ex.get("sentence_building", [])
            tr = ex.get("translation", [])
            total_mc += len(mc)
            total_fb += len(fb)
            total_sb += len(sb)
            total_tr += len(tr)
            lv_exercises += len(mc) + len(fb) + len(sb) + len(tr)

            if len(mc) < 4:
                issues["mc_lt4"].append(lid)
            if len(fb) < 3:
                issues["fb_lt3"].append(lid)
            if len(sb) < 2:
                issues["sb_lt2"].append(lid)
            if len(tr) < 2:
                issues["tr_lt2"].append(lid)

            for m in mc:
                if len(set(m.get("options", []))) != 4 or not (0 <= m.get("correct_index", -1) < 4):
                    issues["mc_invalid"].append(m.get("id", lid))
            for m in fb:
                if "____" not in m.get("sentence", "") or not m.get("answer", "").strip():
                    issues["fb_invalid"].append(m.get("id", lid))
            for m in sb:
                if sorted(_norm_words(" ".join(m.get("words", [])))) != sorted(_norm_words(m.get("answer", ""))):
                    issues["sb_mismatch"].append(m.get("id", lid))

            dialogue_lines = data.get("dialogue", {}).get("lines", [])
            speakers = {s.get("name") for s in data.get("dialogue", {}).get("speakers", [])}
            if len(dialogue_lines) < 6:
                issues["dialogue_lt6"].append(lid)
            for line in dialogue_lines:
                if line.get("speaker") not in speakers:
                    issues["dialogue_unknown_speaker"].append(lid)
                if not line.get("en") or not line.get("uz"):
                    issues["dialogue_empty_line"].append(lid)

            listening = data.get("listening", {})
            if len(listening.get("questions", [])) < 2:
                issues["listening_lt2"].append(lid)
            if listening.get("audio_status") != "generated":
                issues["listening_audio_status"].append(lid)

            reading = data.get("reading", {})
            words_count = len(reading.get("text_en", "").split())
            reading_word_counts[level].append(words_count)
            if words_count < 40:
                issues["reading_too_short"].append(f"{lid}:{words_count}")
            if not reading.get("text_uz"):
                issues["reading_missing_uz"].append(lid)

            for g in data.get("grammar", []):
                gid = g.get("grammar_id", "")
                if gid:
                    grammar_ids[gid] += 1
                if not g.get("forms") or not g.get("examples") or not g.get("common_mistakes_uz_learners"):
                    issues["grammar_incomplete"].append(lid)

            roleplays = data.get("ai_roleplays", [])
            total_roleplays += len(roleplays)
            if len(roleplays) < 2:
                issues["roleplay_lt2"].append(lid)

            all_lesson_ids.add(lid)

        # Standalone level packs
        vocab_pack = json.loads((SOURCE_ROOT / "vocabulary" / f"{level}.json").read_text(encoding="utf-8"))
        grammar_pack = json.loads((SOURCE_ROOT / "grammar" / f"{level}.json").read_text(encoding="utf-8"))
        tutor_tasks = json.loads((SOURCE_ROOT / "ai_tutor" / "lesson_tasks" / f"{level}.json").read_text(encoding="utf-8"))
        tutor_roleplays = json.loads((SOURCE_ROOT / "ai_tutor" / "roleplays" / f"{level}.json").read_text(encoding="utf-8"))

        assess_files = sorted((SOURCE_ROOT / "assessments" / level).glob("*.json"))
        expected_assess = EXPECTED_UNITS[level] + 1
        if len(assess_files) != expected_assess:
            issues["assessment_count_mismatch"].append(f"{level}:{len(assess_files)}!={expected_assess}")

        wc_sorted = sorted(reading_word_counts[level])
        level_stats[level] = {
            "units": len(unit_files),
            "lessons": len(lesson_files),
            "lesson_vocab_entries": lv_vocab,
            "vocabulary_pack_count": len(vocab_pack.get("items", [])),
            "grammar_pack_count": len(grammar_pack.get("items", [])),
            "tutor_tasks_count": len(tutor_tasks.get("items", [])),
            "tutor_roleplays_count": len(tutor_roleplays.get("items", [])),
            "assessment_files": len(assess_files),
            "exercises_total": lv_exercises,
            "reading_words_min": wc_sorted[0] if wc_sorted else 0,
            "reading_words_median": wc_sorted[len(wc_sorted) // 2] if wc_sorted else 0,
            "reading_words_max": wc_sorted[-1] if wc_sorted else 0,
        }

    for gid, count in grammar_ids.items():
        if count > 1:
            issues["duplicate_grammar_id"].append(f"{gid}:{count}")

    # Assessments global files
    for global_assess in ["assessment_index.json", "placement_test.json", "scoring_rubric.json"]:
        p = SOURCE_ROOT / "assessments" / global_assess
        if not p.exists():
            issues["missing_global_assessment"].append(global_assess)

    # Audio verification across manifest & zip archives
    manifest_path = SOURCE_ROOT / "audio" / "audio_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest_items = manifest.get("items", [])
    manifest_map: dict[str, str] = {}
    for item in manifest_items:
        manifest_map[item["file"]] = item["archive"]

    zip_entries_by_archive: dict[str, set[str]] = {}
    all_zip_mp3s: set[str] = set()
    zero_byte_audio: list[str] = []
    for zp in sorted((SOURCE_ROOT / "audio").glob("*.zip")):
        rel_arch = f"audio/{zp.name}"
        entries: set[str] = set()
        with zipfile.ZipFile(zp, "r") as zf:
            for info in zf.infolist():
                if info.filename.endswith(".mp3"):
                    name = os.path.basename(info.filename)
                    entries.add(name)
                    all_zip_mp3s.add(name)
                    if info.file_size == 0:
                        zero_byte_audio.append(name)
        zip_entries_by_archive[rel_arch] = entries

    missing_audio = sorted(set(manifest_map.keys()) - all_zip_mp3s)
    extra_audio = sorted(all_zip_mp3s - set(manifest_map.keys()))
    archive_mismatch = [
        f"{fname}->{arch}"
        for fname, arch in manifest_map.items()
        if fname not in zip_entries_by_archive.get(arch, set())
    ]

    if missing_audio:
        issues["missing_audio_files"] = missing_audio[:20]
    if extra_audio:
        issues["extra_audio_files"] = extra_audio[:20]
    if archive_mismatch:
        issues["audio_archive_mismatch"] = archive_mismatch[:20]
    if zero_byte_audio:
        issues["zero_byte_audio"] = zero_byte_audio[:20]

    summary = {
        "verified_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source_directory": str(SOURCE_ROOT),
        "totals": {
            "levels": 5,
            "units": sum(v["units"] for v in level_stats.values()),
            "lessons": len(all_lesson_ids),
            "vocabulary_entries": total_vocab_in_lessons,
            "grammar_topics": sum(v["grammar_pack_count"] for v in level_stats.values()),
            "exercises_multiple_choice": total_mc,
            "exercises_fill_in_blank": total_fb,
            "exercises_sentence_building": total_sb,
            "exercises_translation": total_tr,
            "exercises_total": total_mc + total_fb + total_sb + total_tr,
            "ai_roleplays": total_roleplays,
            "assessment_files": sum(v["assessment_files"] for v in level_stats.values()) + 1,
            "audio_manifest_items": len(manifest_items),
            "audio_zip_archives": len(zip_entries_by_archive),
            "audio_mp3_verified": len(all_zip_mp3s),
        },
        "levels": level_stats,
        "issues_count": {k: len(v) for k, v in sorted(issues.items())},
        "issues_sample": {k: v[:10] for k, v in sorted(issues.items())},
        "passed": len(issues) == 0,
    }
    return summary


def write_reports(summary: dict) -> None:
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    json_path = REPORTS_DIR / "content_audit_summary.json"
    md_path = REPORTS_DIR / "content_completeness_report.md"

    json_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")

    t = summary["totals"]
    lines = [
        "# English Learning Content Completeness Report (A1–C1)",
        "",
        f"- **Verified At (UTC):** `{summary['verified_at_utc']}`",
        f"- **Source Directory:** `{summary['source_directory']}` (read-only, untouched)",
        f"- **Overall Status:** {'PASSED (0 issues)' if summary['passed'] else 'ISSUES FOUND'}",
        "",
        "## Global Totals",
        "",
        "| Metric | Count |",
        "| --- | ---: |",
        f"| CEFR Levels | {t['levels']} |",
        f"| Units | {t['units']} |",
        f"| Lessons | {t['lessons']} |",
        f"| Vocabulary Entries | {t['vocabulary_entries']} |",
        f"| Grammar Topics | {t['grammar_topics']} |",
        f"| Exercises (MC / Fill / Sentence / Trans) | {t['exercises_total']} ({t['exercises_multiple_choice']} / {t['exercises_fill_in_blank']} / {t['exercises_sentence_building']} / {t['exercises_translation']}) |",
        f"| AI Roleplay Scenarios | {t['ai_roleplays']} |",
        f"| Assessments (Placement + Unit Quizzes + Finals) | {t['assessment_files']} |",
        f"| Audio MP3 Assets (across {t['audio_zip_archives']} ZIP archives) | {t['audio_mp3_verified']} / {t['audio_manifest_items']} |",
        "",
        "## Breakdown by CEFR Level",
        "",
        "| Level | Units | Lessons | Vocabulary | Grammar | Roleplays | Assessments | Reading Words (min/med/max) |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
    ]
    for lv, s in summary["levels"].items():
        lines.append(
            f"| {lv} | {s['units']} | {s['lessons']} | {s['vocabulary_pack_count']} | {s['grammar_pack_count']} | {s['tutor_roleplays_count']} | {s['assessment_files']} | {s['reading_words_min']} / {s['reading_words_median']} / {s['reading_words_max']} |"
        )
    lines.extend(["", "## Validation Issues", ""])
    if not summary["issues_count"]:
        lines.append("No structural, content, or audio integrity issues detected.")
    else:
        for k, cnt in summary["issues_count"].items():
            lines.append(f"- `{k}`: {cnt} (sample: {summary['issues_sample'][k]})")

    md_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    result = verify_all()
    write_reports(result)
    print(json.dumps(result["totals"], indent=2))
    print("Passed:", result["passed"], "Issues:", result["issues_count"])
