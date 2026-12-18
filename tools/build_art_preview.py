#!/usr/bin/env python3
"""Build a local HTML gallery and asset index from generation-jobs.json."""

from __future__ import annotations

import datetime as dt
import html
import json
import sys
from pathlib import Path

from PIL import Image, ImageOps

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
CONFIG_FILES = (
    ART / "generation-jobs.json",
    ART / "generation-expressions.json",
    ART / "generation-clues.json",
)
CONFIGS = [json.loads(path.read_text(encoding="utf-8")) for path in CONFIG_FILES]
PREVIEW = ART / "preview"
SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")
SECTIONS = (
    ("characters", "角色标准像与表情"),
    ("backgrounds", "场景背景"),
    ("clues", "线索与档案道具"),
    ("deductions", "推论卡"),
)


def find_image(folder: Path, job_id: str) -> Path | None:
    for suffix in SUFFIXES:
        path = folder / f"{job_id}{suffix}"
        if path.is_file():
            return path
    return None


def make_thumbnail(source: Path, target: Path, max_size: tuple[int, int]) -> tuple[int, int]:
    target.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(source) as opened:
        image = ImageOps.exif_transpose(opened).convert("RGB")
        original_size = image.size
        image.thumbnail(max_size, Image.Resampling.LANCZOS)
        image.save(target, "JPEG", quality=86, optimize=True)
    return original_size


def main() -> None:
    jobs = [job for config in CONFIGS for job in config["jobs"]]
    records = []
    for job in jobs:
        category = job["category"]
        job_id = job["id"]
        source = find_image(ART / "source" / category, job_id)
        record = {
            "id": job_id,
            "category": category,
            "subject": job["subject"],
            "status": "missing",
        }
        if source:
            thumb_name = f"{job_id}.jpg"
            if category == "characters":
                max_size = (540, 760)
            elif category == "backgrounds":
                max_size = (960, 540)
            else:
                max_size = (640, 640)
            try:
                width, height = make_thumbnail(
                    source, PREVIEW / category / thumb_name, max_size
                )
            except Exception as exc:  # Keep a broken file visible in the report.
                record.update(status="invalid", error=str(exc))
            else:
                aspect = width / height
                if category == "characters":
                    aspect_ok = aspect < 1.0
                    aspect_warning = None if aspect_ok else "横版角色图，与其他竖版立绘不一致"
                elif category == "backgrounds":
                    aspect_ok = 1.5 <= aspect <= 1.9
                    aspect_warning = None if aspect_ok else "非预期的横版场景比例"
                else:
                    aspect_ok = 0.9 <= aspect <= 1.1
                    aspect_warning = None if aspect_ok else "非方形道具/推论卡"
                record.update(
                    status="ready",
                    source=str(source.relative_to(ART)).replace("\\", "/"),
                    thumb=f"preview/{category}/{thumb_name}",
                    width=width,
                    height=height,
                    bytes=source.stat().st_size,
                    aspect_ok=aspect_ok,
                    aspect_warning=aspect_warning,
                )
        records.append(record)

    index = {
        "generated_at": dt.datetime.now(dt.timezone.utc).isoformat(),
        "models": sorted({config["model"] for config in CONFIGS}),
        "counts": {
            "total": len(records),
            "ready": sum(r["status"] == "ready" for r in records),
            "missing": sum(r["status"] == "missing" for r in records),
            "invalid": sum(r["status"] == "invalid" for r in records),
        },
        "assets": records,
    }
    (ART / "asset-index.json").write_text(
        json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    cards = []
    for record in records:
        title = html.escape(record["id"])
        subject = html.escape(record["subject"])
        category = record["category"]
        if record["status"] == "ready":
            dimensions = f'{record["width"]} × {record["height"]}'
            source = html.escape(record["source"])
            thumb = html.escape(record["thumb"])
            visual = f'<a href="{source}" target="_blank"><img loading="lazy" src="{thumb}" alt="{title}"></a>'
            warning = record.get("aspect_warning")
            warning_html = (
                f'<p class="warning">{html.escape(warning)}</p>' if warning else ""
            )
            meta = f'<span class="ok">已生成</span><span>{dimensions}</span>'
        else:
            visual = '<div class="placeholder">尚未生成</div>'
            meta = f'<span class="pending">{html.escape(record["status"])}</span>'
        cards.append(
            f'<article class="card {category}" data-status="{record["status"]}">'
            f'{visual}<div class="info"><h3>{title}</h3>'
            f'<div class="meta">{meta}</div>{warning_html}<p>{subject}</p></div></article>'
        )

    counts = index["counts"]
    sections = []
    for category, title in SECTIONS:
        content = "".join(
            card
            for record, card in zip(records, cards)
            if record["category"] == category
        )
        if content:
            sections.append(
                f"<h2>{title}</h2>\n"
                f'<section class="grid {category}">{content}</section>'
            )
    sections_html = "\n".join(sections)

    document = f'''<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>《署名》美术验收画册</title>
<style>
:root {{ color-scheme: dark; font-family: "Microsoft YaHei", system-ui, sans-serif; background:#171512; color:#eee7db; }}
* {{ box-sizing:border-box; }} body {{ margin:0; padding:30px; }}
h1 {{ margin:0 0 8px; font-size:28px; }} .note {{ color:#b7aa98; margin:0 0 20px; line-height:1.7; }}
.toolbar {{ display:flex; gap:10px; align-items:center; flex-wrap:wrap; margin:22px 0; }}
button {{ border:1px solid #594b3b; background:#2a241e; color:#eee7db; border-radius:6px; padding:8px 14px; cursor:pointer; }}
button.active {{ background:#7b2d25; border-color:#a85345; }}
.summary {{ color:#d9b879; margin-left:auto; }}
h2 {{ margin:34px 0 16px; font-size:21px; border-left:3px solid #a85345; padding-left:10px; }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(260px,1fr)); gap:18px; }}
.grid.backgrounds {{ grid-template-columns:repeat(auto-fill,minmax(360px,1fr)); }}
.grid.clues,.grid.deductions {{ grid-template-columns:repeat(auto-fill,minmax(240px,1fr)); }}
.card {{ background:#24201b; border:1px solid #443b31; border-radius:8px; overflow:hidden; }}
.card img {{ display:block; width:100%; height:330px; object-fit:contain; background:#100e0c; }}
.backgrounds .card img {{ height:230px; object-fit:cover; }}
.clues .card img,.deductions .card img {{ height:260px; }}
.placeholder {{ height:260px; display:grid; place-items:center; color:#75695b; background:#1c1916; }}
.backgrounds .placeholder {{ height:200px; }}
.info {{ padding:14px 16px 16px; }} h3 {{ margin:0 0 8px; font:600 15px/1.4 Consolas,monospace; word-break:break-all; }}
.meta {{ display:flex; gap:12px; font-size:12px; color:#a99c8a; }} .ok {{ color:#9fbd8a; }} .pending {{ color:#c58e72; }}
p {{ margin:10px 0 0; color:#b9ad9d; font-size:13px; line-height:1.65; }}
.warning {{ color:#e0a06f; font-size:12px; }}
.hidden {{ display:none; }}
</style>
</head>
<body>
<h1>《署名》美术验收画册</h1>
<p class="note">角色与场景：二维动漫风；线索、道具与推论卡：纸质档案 / 剪影风。点击图片查看原图。生成成功只代表文件可用，人物神态、结构错误、场景细节与风格是否满意仍需逐张目测。<br>本页由 <code>python tools/build_art_preview.py</code> 生成；重新运行可刷新进度。</p>
<div class="toolbar">
<button class="active" data-filter="all">全部</button>
<button data-filter="characters">角色</button>
<button data-filter="backgrounds">场景</button>
<button data-filter="clues">线索</button>
<button data-filter="deductions">推论</button>
<button data-filter="missing">只看未完成</button>
<span class="summary">已生成 {counts['ready']} / {counts['total']}；缺失 {counts['missing']}；异常 {counts['invalid']}</span>
</div>
{sections_html}
<script>
const buttons = document.querySelectorAll('button[data-filter]');
const cards = document.querySelectorAll('.card');
buttons.forEach(button => button.addEventListener('click', () => {{
  buttons.forEach(b => b.classList.remove('active'));
  button.classList.add('active');
  const filter = button.dataset.filter;
  cards.forEach(card => {{
    const show = filter === 'all' || card.classList.contains(filter) ||
      (filter === 'missing' && card.dataset.status !== 'ready');
    card.classList.toggle('hidden', !show);
  }});
}}));
</script>
</body>
</html>
'''
    (ART / "gallery.html").write_text(document, encoding="utf-8")
    print(
        f"画册已生成：art/gallery.html；"
        f"ready={counts['ready']}, missing={counts['missing']}, invalid={counts['invalid']}"
    )


if __name__ == "__main__":
    main()
