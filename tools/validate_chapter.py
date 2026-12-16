#!/usr/bin/env python3
"""Validate chapter data against the design's hard clue/deduction contracts."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA_PATH = ROOT / "data" / "chapter01.json"
DOC_PATH = ROOT / "docs" / "01-序章-豆腐块.md"
ART_CONFIG = ROOT / "art" / "generation-clues.json"


def fail(errors: list[str], message: str) -> None:
    errors.append(message)


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    errors: list[str] = []
    data = json.loads(DATA_PATH.read_text(encoding="utf-8"))
    clues = data.get("clues", [])
    clue_ids = [item.get("id", "") for item in clues]
    expected_ids = [f"E{i:02d}" for i in range(1, 12)]
    expected_ids += [f"T{i:02d}" for i in range(1, 12)]
    expected_ids += [f"D{i:02d}" for i in range(1, 4)]
    if sorted(clue_ids) != sorted(expected_ids):
        fail(errors, f"线索 ID 不符：{clue_ids}")
    if len(set(clue_ids)) != len(clue_ids):
        fail(errors, "线索 ID 重复")
    expected_red_herrings = {"E01", "T06", "T07"}
    actual_red_herrings = {item["id"] for item in clues if item.get("red_herring", False)}
    if actual_red_herrings != expected_red_herrings:
        fail(errors, f"红鲱鱼集合应为 {sorted(expected_red_herrings)}，实际 {sorted(actual_red_herrings)}")

    clue_map = {item["id"]: item for item in clues if item.get("id")}
    time_anchors = {
        "E07": ["22:40", "23:50"],
        "T02": ["23:30"],
        "E10": ["22:30", "23:40"],
    }
    for clue_id, anchors in time_anchors.items():
        clue_text = json.dumps(clue_map.get(clue_id, {}), ensure_ascii=False)
        for anchor in anchors:
            if anchor not in clue_text:
                fail(errors, f"{clue_id} 缺少时间锚点 {anchor}")
    doc = DOC_PATH.read_text(encoding="utf-8")
    for clue_id in expected_ids:
        match = re.search(
            rf"^\|\s*{clue_id}\s*\|\s*([^|]+?)\s*\|",
            doc,
            re.MULTILINE,
        )
        if not match:
            fail(errors, f"文档中找不到 {clue_id}")
            continue
        def normalize_name(value: str) -> str:
            return re.sub(r'[\s"\'“”‘’]', "", value)

        doc_name = normalize_name(match.group(1))
        actual_name = normalize_name(clue_map.get(clue_id, {}).get("name", ""))
        if doc_name not in actual_name and actual_name not in doc_name:
            fail(errors, f"{clue_id} 名称不一致：文档={doc_name!r} 数据={actual_name!r}")

    deductions = data.get("deductions", [])
    deduction_ids = [item.get("id", "") for item in deductions]
    if deduction_ids != [f"DED{i:02d}" for i in range(1, 9)]:
        fail(errors, f"推论 ID/顺序不符：{deduction_ids}")
    expected_inputs = {
        "DED01": {"E02", "T01"},
        "DED02": {"E03", "E05"},
        "DED03": {"T02", "E11"},
        "DED04": {"E07", "T02"},
        "DED05": {"E10", "E03"},
        "DED06": {"T10", "E11"},
        "DED07": {"T06", "T07"},
        "DED08": {"E01", "E04"},
    }
    for deduction in deductions:
        ded_id = deduction.get("id", "")
        inputs = set(deduction.get("inputs", []))
        if inputs != expected_inputs.get(ded_id, set()):
            fail(errors, f"{ded_id} inputs 错误：{sorted(inputs)}")
        if any(clue not in clue_map for clue in inputs):
            fail(errors, f"{ded_id} 引用了不存在的线索")
        expected_gated = ded_id in {"DED01", "DED02", "DED03", "DED04"}
        if bool(deduction.get("gated", False)) != expected_gated:
            fail(errors, f"{ded_id} gated 应为 {expected_gated}")
        if ded_id in {"DED07", "DED08"} and not deduction.get("false_deduction"):
            fail(errors, f"{ded_id} 必须是可组合但推不下去的错误推论")

    scenes = data.get("scenes", [])
    scene_ids = {scene.get("id", "") for scene in scenes}
    for number in range(1, 14):
        scene_id = f"S{number:02d}"
        if scene_id not in scene_ids:
            fail(errors, f"缺少场景 {scene_id}")
    backgrounds = {
        path.stem
        for path in (ROOT / "art" / "source" / "backgrounds").glob("*")
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp"}
    }
    for scene in scenes:
        if scene.get("id") != "S11" and "E08" in json.dumps(scene, ensure_ascii=False):
            fail(errors, f"E08 不得出现在 {scene.get('id')} 的调查、入场或复查内容中")
        background = scene.get("background", "")
        if background and background not in backgrounds:
            fail(errors, f"{scene.get('id')} 背景不存在：{background}")
        for action in scene.get("interactions", []) + scene.get("topics", []):
            for line in action.get("lines", []):
                grant = line.get("grant")
                grants = [grant] if isinstance(grant, str) else grant or []
                grants += line.get("grants", [])
                for clue_id in grants + action.get("grants", []):
                    if clue_id not in clue_map:
                        fail(errors, f"{scene.get('id')}/{action.get('id')} 授予未知线索 {clue_id}")
                    if clue_id == "E08":
                        fail(errors, "E08 不得在调查场景发放，只能在 S11 第二次追问获得")

    all_text = json.dumps(data, ensure_ascii=False)
    if "E08" not in all_text:
        fail(errors, "对质中没有 E08")
    confrontation = data.get("confrontation", {})
    rounds = confrontation.get("rounds", [])
    if len(rounds) != 4:
        fail(errors, f"对质必须为四回合，实际 {len(rounds)}")
    else:
        if rounds[0].get("correct") != ["E02"]:
            fail(errors, "CN01 正确证据必须为 E02")
        if rounds[1].get("correct") != ["E08"]:
            fail(errors, "CN02 正确证据必须为 E08")
        if not rounds[1].get("must_ask") or len(rounds[1].get("must_ask", [])) != 2:
            fail(errors, "CN02 必须有两次追问")
        if not rounds[2].get("cinematic"):
            fail(errors, "CN03 必须为剧情演出")
        if rounds[3].get("correct") != ["DED02"]:
            fail(errors, "CN04 正确证据必须为 DED02")
        asks = json.dumps(rounds[1].get("asks", []), ensure_ascii=False)
        if "E08" not in asks:
            fail(errors, "E08 应在 CN02 追问内容中授予")
        if "五楼" not in json.dumps(rounds[2], ensure_ascii=False):
            fail(errors, "CN03 缺少陈叔甩‘五楼’的演出")

    layout = data.get("layout", {})
    card_ids = {card.get("id", "") for card in layout.get("cards", [])}
    for required_card in ["zhao_taken", "argument", "window", "alcohol", "register", "blackout"]:
        if required_card not in card_ids:
            fail(errors, f"拼版缺少素材卡 {required_card}")
    slot_ids = {slot.get("id", "") for slot in layout.get("slots", [])}
    for required_slot in ["headline", "quote_left", "quote_right", "corner", "timeline"]:
        if required_slot not in slot_ids:
            fail(errors, f"拼版缺少槽位 {required_slot}")
    ending = data.get("ending", {})
    for branch in ["A", "B", "common"]:
        if not ending.get(branch):
            fail(errors, f"结尾缺少 {branch} 内容")
    common_text = json.dumps(ending.get("common", []), ensure_ascii=False)
    if "1985" not in common_text or "厂徽" not in common_text:
        fail(errors, "共同收尾缺少厂徽 1985")
    for branch in ["A", "B"]:
        branch_text = json.dumps(ending.get(branch, []), ensure_ascii=False)
        if "南方" not in branch_text and "离开本市" not in branch_text:
            fail(errors, f"分支 {branch} 未交代赵志刚去南方/离开本市")
        if "抽屉" not in branch_text or "发黄" not in branch_text:
            fail(errors, f"分支 {branch} 缺少陈叔抽屉里的旧稿伏笔")

    art_config = json.loads(ART_CONFIG.read_text(encoding="utf-8"))
    art_ids = {job["id"] for job in art_config["jobs"]}
    for clue in clues:
        clue_id = clue.get("id", "")
        art_id = clue.get("art", "")
        if art_id not in art_ids:
            fail(errors, f"{clue_id} 的 art 映射不存在：{art_id}")
    for deduction in deductions:
        art_id = deduction.get("art", "")
        if art_id not in art_ids:
            fail(errors, f"{deduction['id']} 的 art 映射不存在：{art_id}")

    characters = data.get("characters", {})
    for speaker in re.findall(r'"speaker"\s*:\s*"([^"]+)"', json.dumps(data, ensure_ascii=False)):
        if speaker and speaker not in characters:
            fail(errors, f"未知 speaker：{speaker}")

    if errors:
        print(f"验证失败：{len(errors)} 项")
        for error in errors:
            print(" - " + error)
        return 1
    topics = sum(len(scene.get("topics", [])) for scene in scenes if isinstance(scene, dict))
    interactions = sum(len(scene.get("interactions", [])) for scene in scenes if isinstance(scene, dict))
    print(
        f"验证通过：{len(clues)} 线索 / {len(deductions)} 推论 / {len(scenes)} 场景 / "
        f"{topics} 话题 / {interactions} 调查点 / 4 对质回合 / A+B 双结局"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
