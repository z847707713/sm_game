#!/usr/bin/env python3
"""Validate chapter data against the design's hard clue/deduction contracts."""

from __future__ import annotations

import json
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA_PATH = ROOT / "data" / "chapter01.json"
DOC_PATH = ROOT / "docs" / "01-序章-豆腐块.md"
ART_CONFIG = ROOT / "art" / "generation-clues.json"

ID_PATTERN = re.compile(r"\b(?:DED\d{2}|[ETD]\d{2})\b")


def fail(errors: list[str], message: str) -> None:
    errors.append(message)


def collect_lines(scene: dict) -> list[dict]:
    lines: list[dict] = []
    for key in ("entry",):
        lines.extend(scene.get(key, []))
    for action in scene.get("interactions", []) + scene.get("topics", []):
        lines.extend(action.get("lines", []))
    return [line for line in lines if isinstance(line, dict)]


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    errors: list[str] = []
    data = json.loads(DATA_PATH.read_text(encoding="utf-8"))
    clues = data.get("clues", [])
    clue_ids = [item.get("id", "") for item in clues]
    expected_ids = [f"E{i:02d}" for i in range(1, 12)]
    expected_ids += [f"T{i:02d}" for i in range(1, 13)]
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
    d01_text = json.dumps(clue_map.get("D01", {}), ensure_ascii=False)
    if "赵志刚" not in d01_text and "赵某" not in d01_text:
        fail(errors, "D01 必须保留派出所对同楼邻居赵志刚的初步结论")
    if "排除" not in d01_text:
        fail(errors, "D01 必须写明赵某已排除刑嫌")

    doc = DOC_PATH.read_text(encoding="utf-8")

    def normalize_name(value: str) -> str:
        return re.sub(r'[\s"\'“”‘’]', "", value)

    for clue_id in expected_ids:
        match = re.search(
            rf"^\|\s*{clue_id}\s*\|\s*([^|]+?)\s*\|",
            doc,
            re.MULTILINE,
        )
        if not match:
            fail(errors, f"文档中找不到 {clue_id}")
            continue
        doc_name = normalize_name(match.group(1))
        actual_name = normalize_name(clue_map.get(clue_id, {}).get("name", ""))
        if doc_name not in actual_name and actual_name not in doc_name:
            fail(errors, f"{clue_id} 名称不一致：文档={doc_name!r} 数据={actual_name!r}")

    deductions = data.get("deductions", [])
    deduction_ids = [item.get("id", "") for item in deductions]
    if deduction_ids != [f"DED{i:02d}" for i in range(1, 10)]:
        fail(errors, f"推论 ID/顺序不符：{deduction_ids}")
    deduction_map = {item.get("id", ""): item for item in deductions if item.get("id")}
    expected_inputs = {
        "DED01": {"E02", "T01"},
        "DED02": {"E03", "E05"},
        "DED03": {"T02", "E11"},
        "DED04": {"E07", "T02"},
        "DED05": {"E10", "E03"},
        "DED06": {"T10", "E11"},
        "DED07": {"T06", "T07"},
        "DED08": {"E01", "E04"},
        "DED09": {"E07", "T12"},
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
        expected_false = ded_id in {"DED07", "DED08"}
        if bool(deduction.get("false_deduction", False)) != expected_false:
            fail(errors, f"{ded_id} false_deduction 应为 {expected_false}")
        judgeable = bool(deduction.get("judgeable", True))
        if expected_false:
            if judgeable:
                fail(errors, f"{ded_id} 是不可判断的红鲱鱼，judgeable 应为 false")
            if deduction.get("options", []) != [] or int(deduction.get("answer_index", 0)) != -1:
                fail(errors, f"{ded_id} 不应有三选一选项与正解下标")
        else:
            if not judgeable:
                fail(errors, f"{ded_id} 应为可判断推论")
            options = deduction.get("options", [])
            answer_index = int(deduction.get("answer_index", -1))
            if len(options) != 3 or len(set(map(str, options))) != 3:
                fail(errors, f"{ded_id} 必须有 3 个不同选项，实际 {len(options)}")
            if answer_index < 0 or answer_index >= len(options):
                fail(errors, f"{ded_id} answer_index 越界：{answer_index}")
        if not str(deduction.get("wrong_note", "")).strip():
            fail(errors, f"{ded_id} 缺少 wrong_note")

    gate = data.get("gate", {})
    if gate.get("required", []) != ["DED01", "DED02", "DED03", "DED04"]:
        fail(errors, f"gate.required 不符：{gate.get('required')}")
    if gate.get("required_before_layout", []) != ["DED09"]:
        fail(errors, f"gate.required_before_layout 应为 ['DED09']，实际 {gate.get('required_before_layout')}")
    gate_hints = gate.get("hints", {})
    for required_id in gate.get("required", []) + gate.get("required_before_layout", []):
        hint = str(gate_hints.get(required_id, ""))
        if not hint:
            fail(errors, f"gate.hints 缺少 {required_id}")
        if ID_PATTERN.search(hint):
            fail(errors, f"gate.hints[{required_id}] 不得出现线索/推论 ID：{hint}")

    scenes = data.get("scenes", [])
    scene_ids = [scene.get("id", "") for scene in scenes]
    expected_scenes = {
        "S01", "S03", "S04", "S05", "S06", "S07", "S08", "S09",
        "S10a", "S10b", "S11", "S12", "S13",
    }
    if len(scenes) != 13 or set(scene_ids) != expected_scenes:
        fail(errors, f"场景 ID/数量不符：{scene_ids}")
    scene_map = {scene.get("id", ""): scene for scene in scenes}

    story_scene_ids = {"S01", "S11", "S12", "S13"}
    no_exit_scene_ids = {"S11", "S12", "S13"}
    unlock_expected = {
        "S03": "unlocked_S03",
        "S04": "unlocked_S04",
        "S05": "unlocked_S05",
        "S06": "unlocked_S06",
        "S07": "unlocked_S07",
        "S08": "unlocked_S08",
        "S09": "unlocked_S09",
        "S10b": "unlocked_S10b",
    }
    for scene in scenes:
        scene_id = scene.get("id", "")
        unlock = scene.get("unlock")
        if scene_id in unlock_expected:
            if unlock != unlock_expected[scene_id]:
                fail(errors, f"{scene_id} unlock 应为 {unlock_expected[scene_id]}，实际 {unlock}")
        elif unlock is not None:
            fail(errors, f"{scene_id} 不应有 unlock 字段，实际 {unlock}")
        if scene_id in no_exit_scene_ids:
            if scene.get("exits"):
                fail(errors, f"剧情场景 {scene_id} 不应有小区出口")
        else:
            if scene_id not in no_exit_scene_ids and scene_id != "S01":
                if not isinstance(scene.get("map_pos"), dict):
                    fail(errors, f"{scene_id} 缺少 map_pos")
                else:
                    pos = scene["map_pos"]
                    for axis in ("x", "y"):
                        value = float(pos.get(axis, -1))
                        if value < 0.0 or value > 1.0:
                            fail(errors, f"{scene_id} map_pos.{axis} 超出范围：{value}")
            if not scene.get("exits"):
                fail(errors, f"{scene_id} 必须有小区出口")

    unlock_refs: dict[str, str] = {}
    backgrounds = {
        path.stem
        for path in (ROOT / "assets" / "art" / "backgrounds").glob("*")
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp"}
    }
    for scene in scenes:
        scene_id = scene.get("id", "")
        if scene_id != "S11" and "E08" in json.dumps(scene, ensure_ascii=False):
            fail(errors, f"E08 不得出现在 {scene_id} 的调查、入场或复查内容中")
        background = scene.get("background", "")
        if background and background not in backgrounds:
            fail(errors, f"{scene_id} 背景不存在：{background}")
        for line in collect_lines(scene):
            unlock_targets = line.get("unlock", [])
            if isinstance(unlock_targets, str):
                unlock_targets = [unlock_targets]
            for target in unlock_targets:
                if target not in scene_map:
                    fail(errors, f"{scene_id} 解锁了不存在的场景 {target}")
                unlock_refs[str(target)] = scene_id
        for action in scene.get("interactions", []) + scene.get("topics", []):
            for line in action.get("lines", []):
                grant = line.get("grant")
                grants = [grant] if isinstance(grant, str) else grant or []
                grants += line.get("grants", [])
                for clue_id in grants + action.get("grants", []):
                    if clue_id not in clue_map:
                        fail(errors, f"{scene_id}/{action.get('id')} 授予未知线索 {clue_id}")
                    if clue_id == "E08":
                        fail(errors, "E08 不得在调查场景发放，只能在 S11 第二次追问获得")

    for scene_id in unlock_expected:
        if scene_id not in unlock_refs:
            fail(errors, f"没有剧情台词解锁 {scene_id}")
    for scene in scenes:
        for raw_exit in scene.get("exits", []):
            if not isinstance(raw_exit, dict):
                fail(errors, f"{scene.get('id')} exits 含非对象项")
                continue
            target = raw_exit.get("to", "")
            if target not in scene_map:
                fail(errors, f"{scene.get('id')} 的出口指向不存在的场景 {target}")
            if not str(raw_exit.get("label", "")).strip():
                fail(errors, f"{scene.get('id')} → {target} 缺少人话 label")
            if raw_exit.get("dir") not in {"up", "down", "left", "right"}:
                fail(errors, f"{scene.get('id')} → {target} dir 不合法")
            transition = raw_exit.get("transition", [])
            if not isinstance(transition, list) or len(transition) < 2:
                fail(errors, f"{scene.get('id')} → {target} 至少需要两句轮换旁白")
            elif any(not str(text).strip() for text in transition):
                fail(errors, f"{scene.get('id')} → {target} 旁白不能为空")

    # 空间拓扑：解锁后任意两个可调查地点之间 ≤ 3 步。
    spatial_nodes = sorted((expected_scenes - {"S11", "S12", "S13"}))
    adjacency: dict[str, set[str]] = {node: set() for node in spatial_nodes}
    for scene in scenes:
        scene_id = scene.get("id", "")
        if scene_id not in adjacency:
            continue
        for raw_exit in scene.get("exits", []):
            target = str(raw_exit.get("to", "")) if isinstance(raw_exit, dict) else ""
            if target in adjacency:
                adjacency[scene_id].add(target)
                adjacency[target].add(scene_id)

    def distance(start: str, goal: str) -> int:
        if start == goal:
            return 0
        queue = deque([(start, 0)])
        seen = {start}
        while queue:
            node, dist = queue.popleft()
            for nxt in adjacency.get(node, set()):
                if nxt == goal:
                    return dist + 1
                if nxt not in seen:
                    seen.add(nxt)
                    queue.append((nxt, dist + 1))
        return 999

    for start in spatial_nodes:
        for goal in spatial_nodes:
            if distance(start, goal) > 3:
                fail(errors, f"空间拓扑超过 3 步：{start} → {goal}")
    if distance("S03", "S10b") != 2:
        fail(errors, f"院子到楼顶应为 2 步，实际 {distance('S03', 'S10b')}")

    # 人情门槛与 D 线：T12 必须由拿到 T06 后才能问出。
    t12_topics = [
        topic
        for scene in scenes
        for topic in scene.get("topics", [])
        if "T12" in topic.get("grants", [])
    ]
    if len(t12_topics) != 1:
        fail(errors, f"T12 应只由一个小卖部话题授予，实际 {len(t12_topics)}")
    else:
        t12_topic = t12_topics[0]
        requires = t12_topic.get("requires", {})
        if "T06" not in requires.get("clues", []):
            fail(errors, "T12 话题必须要求先拿到 T06")
        if t12_topic.get("npc") != "zhangjie":
            fail(errors, "T12 话题应属于张姐")
    e07_topics = [
        topic
        for scene in scenes
        for topic in scene.get("topics", [])
        if "E07" in topic.get("grants", [])
    ]
    if not e07_topics or not e07_topics[0].get("requires", {}).get("clues"):
        fail(errors, "E07 登记本应有前置条件（先问出昨晚谁来过）")

    all_text = json.dumps(data, ensure_ascii=False)
    if "E08" not in all_text:
        fail(errors, "对质中没有 E08")
    confrontation = data.get("confrontation", {})
    rounds = confrontation.get("rounds", [])
    if len(rounds) != 4:
        fail(errors, f"对质必须为四回合，实际 {len(rounds)}")
    else:
        if [r.get("id") for r in rounds] != ["CN01", "CN02", "CN03", "CN04"]:
            fail(errors, f"对质回合 ID 不符：{[r.get('id') for r in rounds]}")
        presentable = set(clue_map) | set(deduction_map)
        for index, round_data in enumerate(rounds):
            round_id = round_data.get("id", "")
            hint = str(round_data.get("hint", ""))
            if ID_PATTERN.search(hint):
                fail(errors, f"{round_id} hint 不得出现线索/推论 ID：{hint}")
            if round_id == "CN03":
                if not str(round_data.get("prompt", "")).strip():
                    fail(errors, "CN03 缺少 prompt")
                options = round_data.get("options", [])
                if len(options) < 3:
                    fail(errors, f"CN03 至少需要 3 个选项，实际 {len(options)}")
                if "五楼" not in json.dumps(round_data.get("common_lines", []), ensure_ascii=False):
                    fail(errors, "CN03 缺少陈叔甩‘五楼’的演出")
                if round_data.get("testimony"):
                    fail(errors, "CN03 应是选项分支，不是证词句列表")
                continue
            testimony = round_data.get("testimony", [])
            if len(testimony) < 3:
                fail(errors, f"{round_id} 证词至少需要 3 句，实际 {len(testimony)}")
            sentence_ids = [str(item.get("id", "")) for item in testimony]
            if len(set(sentence_ids)) != len(sentence_ids) or any(not sid for sid in sentence_ids):
                fail(errors, f"{round_id} 证词句 id 非法：{sentence_ids}")
            present = round_data.get("present", {})
            for sentence_id, entry in present.items():
                if sentence_id not in sentence_ids:
                    fail(errors, f"{round_id} present 指向不存在的证词句 {sentence_id}")
                accepted_clues = entry.get("clues", [])
                if not accepted_clues:
                    fail(errors, f"{round_id}/{sentence_id} 缺少可出示材料")
                for entry_id in accepted_clues:
                    if entry_id not in presentable:
                        fail(errors, f"{round_id}/{sentence_id} 出示了未知材料 {entry_id}")
                if entry.get("result") not in {"break", "round"}:
                    fail(errors, f"{round_id}/{sentence_id} result 必须是 break 或 round")
                if not entry.get("lines"):
                    fail(errors, f"{round_id}/{sentence_id} 缺少结果台词")
                if entry.get("result") == "round" and len(entry.get("lines", [])) < 2:
                    fail(errors, f"{round_id}/{sentence_id} 圆场台词必须夹带新信息")
                if entry.get("missing_clue") and not entry.get("missing_lines"):
                    fail(errors, f"{round_id}/{sentence_id} 缺少 missing_clue 对应的 missing_lines")
            press = round_data.get("press", {})
            for sentence_id in press:
                if sentence_id not in sentence_ids:
                    fail(errors, f"{round_id} press 指向不存在的证词句 {sentence_id}")
                if not press[sentence_id].get("lines"):
                    fail(errors, f"{round_id}/{sentence_id} 追问缺少台词")
        cn01 = rounds[0]
        cn02 = rounds[1]
        cn04 = rounds[3]
        if "T08" not in cn01.get("present", {}).get("s2", {}).get("clues", []) \
                or cn01.get("present", {}).get("s2", {}).get("result") != "break":
            fail(errors, "CN01 破口必须为 (s2, T08) → break")
        if cn01.get("present", {}).get("s2", {}).get("missing_clue") != "T08":
            fail(errors, "CN01 s2 缺少 T08 时必须走 missing_lines 提示张姐")
        if "E08" not in cn02.get("present", {}).get("s4", {}).get("clues", []) \
                or cn02.get("present", {}).get("s4", {}).get("result") != "break":
            fail(errors, "CN02 破口必须为 (s4, E08) → break")
        press_s2 = cn02.get("press", {}).get("s2", {})
        if "E08" not in press_s2.get("grants", []) and "E08" not in json.dumps(press_s2, ensure_ascii=False):
            fail(errors, "E08 应在 CN02 追问 s2 中授予")
        if "DED02" not in cn04.get("present", {}).get("s3", {}).get("clues", []) \
                or cn04.get("present", {}).get("s3", {}).get("result") != "break":
            fail(errors, "CN04 破口必须为 (s3, DED02) → break")
        ratings = confrontation.get("ratings", {})
        for key in ("S", "A", "C", "rescue", "zero_confidence_hint"):
            if not str(ratings.get(key, "")).strip():
                fail(errors, f"对质结语缺少 ratings.{key}")
        for text_key in ("rescue", "zero_confidence_hint"):
            if ID_PATTERN.search(str(ratings.get(text_key, ""))):
                fail(errors, f"ratings.{text_key} 不得出现线索/推论 ID")
        if len(ratings.get("rescue_lines", [])) < 2:
            fail(errors, "ratings.rescue_lines 缺少陈叔救场台词")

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
