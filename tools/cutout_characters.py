#!/usr/bin/env python3
"""Remove the flat paper backdrop from character portraits.

The generated portraits sit on a near-flat warm-brown texture. A flood fill from
the image border handles it for figures whose silhouette is closed, but dark
clothing sits close to the backdrop colour, so the reliable path is a matting
model (rembg / isnet-general-use). This script writes transparent PNGs to
art/derived/characters, which export_game_art.py prefers over art/source.

Usage:
    python tools/cutout_characters.py --preview   # one portrait + magenta preview
    python tools/cutout_characters.py             # all portraits -> derived/
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art" / "source" / "characters"
DERIVED = ROOT / "art" / "derived" / "characters"
PREVIEW = ROOT / "art" / "preview" / "_cutout_test"

MODEL = "isnet-general-use"


def cutout(image: Image.Image, session) -> Image.Image:
    from rembg import remove

    return remove(
        image,
        session=session,
        alpha_matting=True,
        alpha_matting_foreground_threshold=250,
        alpha_matting_background_threshold=15,
        alpha_matting_erode_size=8,
    )


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", action="store_true", help="only the Chen portrait + preview")
    parser.add_argument("--overwrite", action="store_true", help="re-cut files that already exist")
    args = parser.parse_args()

    if not SOURCE.is_dir():
        print("找不到 art/source/characters", file=sys.stderr)
        return 1

    from rembg import new_session

    session = new_session(MODEL)
    targets = sorted(SOURCE.glob("*.png"))
    if args.preview:
        targets = [p for p in targets if p.stem == "chenjianguo_00_neutral"]

    DERIVED.mkdir(parents=True, exist_ok=True)
    PREVIEW.mkdir(parents=True, exist_ok=True)
    done = 0
    for source in targets:
        target = DERIVED / f"{source.stem}.png"
        if target.exists() and not args.overwrite and not args.preview:
            continue
        with Image.open(source) as opened:
            cut = cutout(opened.convert("RGBA"), session)
        cut.save(target, "PNG", optimize=True)
        done += 1
        if args.preview:
            board = Image.new("RGB", cut.size, (255, 0, 255))
            board.paste(cut, (0, 0), cut)
            board.thumbnail((480, 860))
            board.save(PREVIEW / f"{source.stem}_preview.png")
        print(f"{source.stem}: {cut.size[0]}x{cut.size[1]} -> {target.relative_to(ROOT)}")

    print(f"完成 {done} 张，输出目录 {DERIVED.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
