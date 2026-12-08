"""Prepare app assets (icons, CEFR badges, audio index) and content catalog.

Reads from D:\\Phone Link\\english_learning_platform without altering source files.
"""

from __future__ import annotations

import argparse
import json
import struct
import zipfile
import zlib
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Phone Link")
SOURCE_ROOT = PROJECT_ROOT / "english_learning_platform"
ASSETS_DIR = PROJECT_ROOT / "assets"
CONTENT_DIR = PROJECT_ROOT / "content"


def _write_solid_png(
    path: Path,
    width: int,
    height: int,
    rgb: tuple[int, int, int],
    accent: tuple[int, int, int],
    opaque_bg: bool = False,
) -> None:
    """Create a valid RGBA PNG icon/badge using stdlib zlib only."""
    r0, g0, b0 = rgb
    r1, g1, b1 = accent
    rows = []
    cx, cy = width / 2.0, height / 2.0
    radius = min(width, height) * 0.42
    inner = radius * 0.68

    for y in range(height):
        row = bytearray([0])  # filter type 0
        for x in range(width):
            dx = x - cx
            dy = y - cy
            dist = (dx * dx + dy * dy) ** 0.5
            if dist <= inner:
                row.extend((r1, g1, b1, 255))
            elif dist <= radius:
                row.extend((r0, g0, b0, 255))
            else:
                alpha = 255 if (opaque_bg or max(abs(dx), abs(dy)) < min(width, height) * 0.48) else 0
                row.extend((r0, g0, b0, alpha))
        rows.append(bytes(row))

    raw_data = b"".join(rows)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw_data, 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def prepare_graphics() -> list[str]:
    created = []
    icons_dir = ASSETS_DIR / "icons"
    images_dir = ASSETS_DIR / "images"
    icons_dir.mkdir(parents=True, exist_ok=True)
    images_dir.mkdir(parents=True, exist_ok=True)

    app_icon_png = icons_dir / "app_icon.png"
    _write_solid_png(app_icon_png, 192, 192, (26, 86, 219), (255, 255, 255))
    created.append(str(app_icon_png))

    # Opaque 180x180 & 512x512 icons for iOS Safari Add-to-Home-Screen and PWA manifest
    for fname, sz in [("apple-touch-icon.png", 180), ("icon-512.png", 512)]:
        p = icons_dir / fname
        _write_solid_png(p, sz, sz, (26, 86, 219), (255, 255, 255), opaque_bg=True)
        created.append(str(p))

    app_icon_svg = icons_dir / "app_icon.svg"
    app_icon_svg.write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 192 192">'
        '<rect width="192" height="192" rx="40" fill="#1A56DB"/>'
        '<circle cx="96" cy="96" r="56" fill="#FFFFFF" fill-opacity="0.18"/>'
        '<text x="96" y="112" font-family="Arial,sans-serif" font-size="60" font-weight="bold" '
        'text-anchor="middle" fill="#FFFFFF">EN</text></svg>\n',
        encoding="utf-8",
    )
    created.append(str(app_icon_svg))

    badge_colors = {
        "A1": ((16, 185, 129), (236, 253, 245)),
        "A2": ((14, 165, 233), (240, 249, 255)),
        "B1": ((99, 102, 241), (238, 242, 255)),
        "B2": ((245, 158, 11), (255, 251, 235)),
        "C1": ((225, 29, 72), (255, 241, 242)),
    }
    for lv, (fg, bg) in badge_colors.items():
        p = images_dir / f"badge_{lv}.png"
        _write_solid_png(p, 128, 128, fg, bg)
        created.append(str(p))

    return created


def prepare_audio_index(extract: bool = False) -> dict:
    manifest = json.loads((SOURCE_ROOT / "audio" / "audio_manifest.json").read_text(encoding="utf-8"))
    by_lesson: dict[str, dict[str, dict[str, str]]] = {}
    for item in manifest["items"]:
        lid = item["lesson_id"]
        kind = item["kind"]
        by_lesson.setdefault(lid, {})[kind] = {
            "file": item["file"],
            "archive": item["archive"],
            "source_zip": f"english_learning_platform/{item['archive']}",
        }

    audio_dir = ASSETS_DIR / "audio"
    audio_dir.mkdir(parents=True, exist_ok=True)
    index_path = audio_dir / "audio_index.json"
    index_payload = {
        "format": manifest["format"],
        "engine": manifest["engine"],
        "total_lessons_with_audio": len(by_lesson),
        "total_audio_files": len(manifest["items"]),
        "lessons": by_lesson,
    }
    index_path.write_text(json.dumps(index_payload, indent=2, ensure_ascii=False), encoding="utf-8")

    extracted = 0
    if extract:
        mp3_root = audio_dir / "mp3"
        for zp in sorted((SOURCE_ROOT / "audio").glob("*.zip")):
            with zipfile.ZipFile(zp, "r") as zf:
                for info in zf.infolist():
                    if not info.filename.endswith(".mp3"):
                        continue
                    fname = Path(info.filename).name
                    level = fname.split("_")[0]
                    out_file = mp3_root / level / fname
                    out_file.parent.mkdir(parents=True, exist_ok=True)
                    if not out_file.exists():
                        out_file.write_bytes(zf.read(info.filename))
                        extracted += 1

    return {"audio_index": str(index_path), "indexed_files": len(manifest["items"]), "extracted": extracted}


def prepare_content_catalog() -> str:
    CONTENT_DIR.mkdir(parents=True, exist_ok=True)
    cur_idx = json.loads((SOURCE_ROOT / "metadata" / "curriculum_index.json").read_text(encoding="utf-8"))
    assess_idx = json.loads((SOURCE_ROOT / "assessments" / "assessment_index.json").read_text(encoding="utf-8"))
    version = json.loads((SOURCE_ROOT / "metadata" / "content_version.json").read_text(encoding="utf-8"))

    catalog = {
        "source_root": "english_learning_platform",
        "read_only_source": True,
        "content_version": version,
        "levels": cur_idx.get("levels", {}),
        "assessments": assess_idx,
    }
    out = CONTENT_DIR / "content_catalog.json"
    out.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")
    return str(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--extract-audio", action="store_true", help="Extract all 1728 MP3s into assets/audio/mp3")
    args = parser.parse_args()

    gfx = prepare_graphics()
    audio_res = prepare_audio_index(extract=args.extract_audio)
    cat = prepare_content_catalog()
    print(json.dumps({"graphics": gfx, "audio": audio_res, "catalog": cat}, indent=2))
