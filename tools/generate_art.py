#!/usr/bin/env python3
"""Generate Byline art sequentially with arkcli and keep a resumable manifest.

This script never retries a generation automatically. Existing final images are
skipped. If a call fails or times out, the batch stops so the operator can inspect
the error before spending more quota.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

from PIL import Image

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8")

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CONFIG_PATH = "art/generation-jobs.json"
MANIFEST_PATH = ROOT / "art" / "generation-manifest.json"
LOG_DIR = ROOT / "art" / "logs"
IMAGE_SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")


def utc_now() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat()


def find_existing(directory: Path, job_id: str) -> Path | None:
    for suffix in IMAGE_SUFFIXES:
        candidate = directory / f"{job_id}{suffix}"
        if candidate.is_file() and candidate.stat().st_size > 0:
            return candidate
    return None


def load_manifest() -> dict:
    if MANIFEST_PATH.is_file():
        return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    return {"model": None, "updated_at": None, "records": {}}


def save_manifest(manifest: dict) -> None:
    manifest["updated_at"] = utc_now()
    MANIFEST_PATH.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def resolve_arkcli() -> str:
    found = shutil.which("arkcli")
    if not found:
        raise RuntimeError("未找到 arkcli，请先安装并确认它在 PATH 中。")
    # On Windows, Python subprocess cannot rely on the PowerShell shim.
    if found.lower().endswith(".ps1"):
        cmd = Path(found).with_suffix(".cmd")
        if cmd.is_file():
            return str(cmd)
    return found


def decode_output(data: bytes) -> str:
    return data.decode("utf-8", errors="replace")


def extract_json(stdout: str) -> dict:
    text = stdout.strip()
    if not text:
        raise ValueError("arkcli 没有返回 stdout")
    try:
        value = json.loads(text)
        if isinstance(value, dict):
            return value
    except json.JSONDecodeError:
        pass
    start = text.find("\n{")
    if start >= 0:
        value = json.loads(text[start + 1 :])
        if isinstance(value, dict):
            return value
    raise ValueError("无法从 arkcli stdout 解析 JSON")


def main() -> int:
    parser = argparse.ArgumentParser(description="按清单串行生成《署名》美术资源")
    parser.add_argument(
        "--config",
        default=DEFAULT_CONFIG_PATH,
        help="任务清单 JSON，默认 art/generation-jobs.json",
    )
    parser.add_argument("--only", help="只运行指定任务 ID（仍会跳过已有文件）")
    parser.add_argument(
        "--force",
        action="store_true",
        help="重新生成指定任务；成功后才把旧图移入 art/source/_archive/，需配合 --only 使用",
    )
    parser.add_argument("--list", action="store_true", help="只列出任务与完成状态")
    args = parser.parse_args()
    if args.force and not args.only:
        parser.error("--force 必须配合 --only <任务 ID>，避免无意重新生成整批")

    config_path = Path(args.config)
    if not config_path.is_absolute():
        config_path = ROOT / config_path
    config = json.loads(config_path.read_text(encoding="utf-8"))
    manifest = load_manifest()
    manifest["model"] = config["model"]
    arkcli = None if args.list else resolve_arkcli()
    default_reference = ROOT / config["reference"]
    if not default_reference.is_file():
        raise RuntimeError(f"风格参考图不存在：{default_reference}")

    selected = [j for j in config["jobs"] if not args.only or j["id"] == args.only]
    if args.only and not selected:
        raise RuntimeError(f"清单中没有任务：{args.only}")

    env = os.environ.copy()
    env.update(
        {
            "ARKCLI_NO_UPDATE_NOTIFIER": "1",
            "ARKCLI_CALLER_TYPE": "ai_agent",
            "ARKCLI_CALLER_NAME": "opencode",
            "ARKCLI_SKILL_NAME": "arkcli-gen",
        }
    )

    completed = 0
    generated = 0
    for job in selected:
        category = job["category"]
        job_id = job["id"]
        output_dir = ROOT / "art" / "source" / category
        output_dir.mkdir(parents=True, exist_ok=True)
        existing = find_existing(output_dir, job_id)

        if existing and args.force:
            print(f"[redo] {job_id}；旧图保留到生成成功后归档", flush=True)
            existing = None

        if existing:
            with Image.open(existing) as im:
                width, height = im.size
            manifest["records"][job_id] = {
                "status": "existing",
                "file": str(existing.relative_to(ROOT)),
                "width": width,
                "height": height,
                "bytes": existing.stat().st_size,
                "updated_at": utc_now(),
            }
            save_manifest(manifest)
            completed += 1
            print(f"[skip] {job_id} -> {existing.name} ({width}x{height})", flush=True)
            continue

        if args.list:
            print(f"[todo] {job_id}", flush=True)
            continue

        group = config[category]
        prompt = group["prompt_prefix"] + job["subject"] + group.get("prompt_suffix", "")
        size = group["size"]
        reference_values = job.get("references")
        if reference_values is None:
            primary_reference = job.get("reference", config["reference"])
            if job.get("reference") and group.get("include_style_with_job_reference"):
                reference_values = [config["reference"], primary_reference]
            else:
                reference_values = [primary_reference]
            reference_values = [
                *reference_values,
                *group.get("extra_references", []),
            ]

        references = []
        seen_references = set()
        for value in reference_values:
            reference = ROOT / value
            if not reference.is_file():
                raise RuntimeError(f"{job_id} 的参考图不存在：{reference}")
            reference_key = reference.resolve()
            if reference_key not in seen_references:
                seen_references.add(reference_key)
                references.append(reference)

        with tempfile.TemporaryDirectory(prefix=f"byline-{job_id}-") as tmp:
            staging = Path(tmp)
            command = [
                arkcli,
                "+gen",
                "--profile",
                config["profile"],
                "--model",
                config["model"],
                "--modality",
                "image",
                "--inline-local",
                "--size",
                size,
                "--output-format",
                "png",
                "--watermark=false",
                "--save-to",
                str(staging),
                *[
                    value
                    for reference in references
                    for value in ("--input", f"reference_image:@{reference}")
                ],
                "--no-gallery",
                "--no-open",
                "--format",
                "json",
                prompt,
            ]
            manifest["records"][job_id] = {
                "status": "submitting",
                "file": str(output_dir.relative_to(ROOT) / f"{job_id}.png"),
                "updated_at": utc_now(),
            }
            save_manifest(manifest)
            print(f"[gen ] {job_id} ({size}) ...", flush=True)
            try:
                result = subprocess.run(
                    command,
                    cwd=ROOT,
                    env=env,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    timeout=300,
                )
            except subprocess.TimeoutExpired as exc:
                LOG_DIR.mkdir(parents=True, exist_ok=True)
                (LOG_DIR / f"{job_id}.timeout.log").write_bytes(
                    (exc.stdout or b"") + b"\n--- stderr ---\n" + (exc.stderr or b"")
                )
                manifest["records"][job_id] = {
                    "status": "UNKNOWN_TIMEOUT",
                    "updated_at": utc_now(),
                }
                save_manifest(manifest)
                print(
                    f"[STOP] {job_id} 超时，结果未知；未自动重试。"
                    f"日志：art/logs/{job_id}.timeout.log",
                    file=sys.stderr,
                    flush=True,
                )
                return 2

            stdout = decode_output(result.stdout)
            stderr = decode_output(result.stderr)
            if result.returncode != 0:
                LOG_DIR.mkdir(parents=True, exist_ok=True)
                (LOG_DIR / f"{job_id}.stdout.log").write_text(stdout, encoding="utf-8")
                (LOG_DIR / f"{job_id}.stderr.log").write_text(stderr, encoding="utf-8")
                manifest["records"][job_id] = {
                    "status": "failed",
                    "returncode": result.returncode,
                    "updated_at": utc_now(),
                }
                save_manifest(manifest)
                print(f"[STOP] {job_id} 失败，停止后续任务。", file=sys.stderr, flush=True)
                print(stderr[-4000:], file=sys.stderr, flush=True)
                return 1

            try:
                payload = extract_json(stdout)
            except Exception as exc:  # noqa: BLE001 - stop and preserve evidence
                LOG_DIR.mkdir(parents=True, exist_ok=True)
                (LOG_DIR / f"{job_id}.stdout.log").write_text(stdout, encoding="utf-8")
                manifest["records"][job_id] = {
                    "status": "UNKNOWN_BAD_OUTPUT",
                    "error": str(exc),
                    "updated_at": utc_now(),
                }
                save_manifest(manifest)
                print(f"[STOP] {job_id} 返回无法解析，未自动重试：{exc}", file=sys.stderr)
                return 3

            local_path = payload.get("local_path")
            source_file = Path(local_path) if local_path else None
            if not source_file or not source_file.is_file():
                urls = payload.get("output_urls") or []
                url = payload.get("output_url") or (urls[0] if urls else None)
                if not url:
                    manifest["records"][job_id] = {
                        "status": "SUCCEEDED_NO_FILE",
                        "updated_at": utc_now(),
                    }
                    save_manifest(manifest)
                    print(f"[STOP] {job_id} 未返回本地文件或下载地址。", file=sys.stderr)
                    return 4
                source_file = staging / "download.png"
                urllib.request.urlretrieve(url, source_file)

            with Image.open(source_file) as im:
                im.verify()
            with Image.open(source_file) as im:
                width, height = im.size
                source_format = im.format

            previous = find_existing(output_dir, job_id) if args.force else None
            final_path = output_dir / f"{job_id}.png"
            if previous:
                archive_dir = ROOT / "art" / "source" / "_archive" / job_id
                archive_dir.mkdir(parents=True, exist_ok=True)
                stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
                archive_path = archive_dir / f"{stamp}_{previous.name}"
                shutil.move(str(previous), str(archive_path))
                print(f"[archive] {previous.name} -> {archive_path.relative_to(ROOT)}", flush=True)
            shutil.copy2(source_file, final_path)
            with Image.open(final_path) as im:
                width, height = im.size

            usage = payload.get("usage")
            manifest["records"][job_id] = {
                "status": "succeeded",
                "file": str(final_path.relative_to(ROOT)),
                "width": width,
                "height": height,
                "format": source_format,
                "bytes": final_path.stat().st_size,
                "usage": usage,
                "updated_at": utc_now(),
            }
            save_manifest(manifest)
            generated += 1
            completed += 1
            print(f"[ ok ] {job_id} -> {final_path.name} ({width}x{height})", flush=True)

    print(f"完成：本次处理 {completed} 项，新生成 {generated} 项。", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
