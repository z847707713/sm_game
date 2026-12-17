class_name BylineState
extends RefCounted

## All mutable progress lives here. Scene scripts and UI never invent clue IDs
## or story gates; chapter01.json owns content and this object owns save data.

const SAVE_VERSION := 3

var save_path := ""
var data: Dictionary = {}
var clues: Dictionary = {}
var deductions: Dictionary = {}
var flags: Dictionary = {}
var asked: Dictionary = {}
var layout_slots: Dictionary = {}
var wrong_notes: Array[String] = []
var crossed_out: Dictionary = {}
var current_scene := "S01"
var location := "S01"
var reporter_name := ""
var confidence := 3
var present_mistakes := 0
var judge_mistakes := 0
var hints_used := 0
var rescued := false
var confrontation_round := 0
var confrontation_done := false
var signed := false
var branch := ""
var ending_done := false
var play_seconds := 0.0
var transition_cursor: Dictionary = {}


func _init() -> void:
	if OS.has_feature("editor"):
		save_path = ProjectSettings.globalize_path("res://builds/saves/chapter01.json")
	else:
		save_path = OS.get_executable_path().get_base_dir().path_join("saves/chapter01.json")
	var file := FileAccess.open("res://data/chapter01.json", FileAccess.READ)
	if file == null:
		push_error("无法读取 res://data/chapter01.json")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("chapter01.json 不是合法 JSON 对象")
		return
	data = parsed
	reset_progress()


func reset_progress() -> void:
	clues.clear()
	deductions.clear()
	flags.clear()
	asked.clear()
	layout_slots.clear()
	wrong_notes.clear()
	crossed_out.clear()
	current_scene = "S01"
	location = "S01"
	reporter_name = ""
	confidence = 3
	present_mistakes = 0
	judge_mistakes = 0
	hints_used = 0
	rescued = false
	confrontation_round = 0
	confrontation_done = false
	signed = false
	branch = ""
	ending_done = false
	play_seconds = 0.0
	transition_cursor.clear()


func clue_def(clue_id: String) -> Dictionary:
	for clue in data.get("clues", []):
		if clue.get("id", "") == clue_id:
			return clue
	return {}


func deduction_def(deduction_id: String) -> Dictionary:
	for deduction in data.get("deductions", []):
		if deduction.get("id", "") == deduction_id:
			return deduction
	return {}


func scene_def(scene_id: String) -> Dictionary:
	for scene in data.get("scenes", []):
		if scene.get("id", "") == scene_id:
			return scene
	return {}


func character_def(character_id: String) -> Dictionary:
	return data.get("characters", {}).get(character_id, {})


func grant_clue(clue_id: String) -> bool:
	if clue_id.is_empty() or clues.has(clue_id):
		return false
	if clue_def(clue_id).is_empty():
		push_warning("剧本授予了未定义线索：%s" % clue_id)
		return false
	clues[clue_id] = true
	return true


func grant_all(ids: Array) -> Array:
	var newly: Array = []
	for raw_id in ids:
		var clue_id := str(raw_id)
		if grant_clue(clue_id):
			newly.append(clue_id)
	return newly


func has_clue(clue_id: String) -> bool:
	return clues.has(clue_id)


func has_deduction(deduction_id: String) -> bool:
	return deductions.has(deduction_id)


func set_flag(flag: String, value: bool = true) -> void:
	if not flag.is_empty():
		flags[flag] = value


func require_flags(values: Array) -> bool:
	for value in values:
		if not bool(flags.get(str(value), false)):
			return false
	return true


func requirements_met(requirements: Dictionary) -> bool:
	if requirements.is_empty():
		return true
	for value in requirements.get("flags", []):
		if not bool(flags.get(str(value), false)):
			return false
	for value in requirements.get("not_flags", []):
		if bool(flags.get(str(value), false)):
			return false
	for value in requirements.get("clues", []):
		if not has_clue(str(value)):
			return false
	for value in requirements.get("deductions", []):
		if not has_deduction(str(value)):
			return false
	return true


func requirement_hint(requirements: Dictionary) -> String:
	if requirements.is_empty():
		return ""
	for value in requirements.get("flags", []):
		if not bool(flags.get(str(value), false)):
			return "需要先完成相关对话或调查：%s" % str(value)
	for value in requirements.get("clues", []):
		if not has_clue(str(value)):
			var clue := clue_def(str(value))
			return "还缺少：%s" % clue.get("name", str(value))
	for value in requirements.get("deductions", []):
		if not has_deduction(str(value)):
			var deduction := deduction_def(str(value))
			return "还未推导出：%s" % deduction.get("result", str(value))
	return "现在还不能进行这项调查。"


func action_is_done(action: Dictionary) -> bool:
	var flag := str(action.get("flag", ""))
	return not flag.is_empty() and bool(flags.get(flag, false))


## Deductions are never auto-created anymore. Once both inputs are owned the
## deduction waits for the player's judgment.
func pending_deductions() -> Array:
	var result: Array = []
	for deduction in data.get("deductions", []):
		var deduction_id := str(deduction.get("id", ""))
		if deduction_state(deduction_id) == "pending":
			result.append(deduction)
	return result


func deduction_inputs_met(deduction_id: String) -> bool:
	var deduction := deduction_def(deduction_id)
	var inputs: Array = deduction.get("inputs", [])
	if inputs.size() != 2:
		return false
	return has_clue(str(inputs[0])) and has_clue(str(inputs[1]))


func deduction_state(deduction_id: String) -> String:
	if deductions.has(deduction_id):
		return "established"
	if crossed_out.has(deduction_id):
		return "crossed"
	if not deduction_inputs_met(deduction_id):
		return "locked"
	var deduction := deduction_def(deduction_id)
	if not bool(deduction.get("judgeable", true)):
		return "doubt"
	return "pending"


func judge_deduction(deduction_id: String, choice: int) -> Dictionary:
	var deduction := deduction_def(deduction_id)
	if deduction.is_empty() or deduction_state(deduction_id) != "pending":
		return {"ok": false, "wrong_note": ""}
	if choice == int(deduction.get("answer_index", 0)):
		deductions[deduction_id] = true
		return {"ok": true, "wrong_note": ""}
	judge_mistakes += 1
	var note := str(deduction.get("wrong_note", ""))
	if not note.is_empty() and not wrong_notes.has(note):
		wrong_notes.append(note)
	return {"ok": false, "wrong_note": note}


func can_cross_out(deduction_id: String) -> bool:
	if deduction_state(deduction_id) != "doubt":
		return false
	match deduction_id:
		"DED07":
			return has_clue("T12")
		"DED08":
			return has_deduction("DED02")
		_:
			return false


func cross_out_deduction(deduction_id: String) -> bool:
	if not can_cross_out(deduction_id):
		return false
	crossed_out[deduction_id] = true
	var note := str(deduction_def(deduction_id).get("wrong_note", ""))
	if not note.is_empty() and not wrong_notes.has(note):
		wrong_notes.append(note)
	return true


func missing_gate() -> Array:
	var missing: Array = []
	for deduction_id in data.get("gate", {}).get("required", []):
		if not has_deduction(str(deduction_id)):
			missing.append(str(deduction_id))
	return missing


func gate_ready() -> bool:
	return missing_gate().is_empty()


func missing_before_layout() -> Array:
	var missing: Array = []
	for deduction_id in data.get("gate", {}).get("required_before_layout", []):
		if not has_deduction(str(deduction_id)):
			missing.append(str(deduction_id))
	return missing


func layout_ready() -> bool:
	return missing_before_layout().is_empty()


## Locked scenes are never shown on the map, so this is only a defensive fallback.
func scene_lock_hint(_scene_id: String) -> String:
	return "这里还没有线索指向。"


func scene_unlocked(scene_id: String) -> bool:
	match scene_id:
		"S01", "S11":
			return true
		"S12":
			return confrontation_done
		"S13":
			return signed
	var scene := scene_def(scene_id)
	if scene.is_empty():
		return false
	var unlock_flag := str(scene.get("unlock", ""))
	if unlock_flag.is_empty():
		return true
	return bool(flags.get(unlock_flag, false))


func unlock_scene(scene_id: String) -> bool:
	if scene_id in ["S01", "S11", "S12", "S13"]:
		return false
	var scene := scene_def(scene_id)
	if scene.is_empty():
		return false
	if scene_unlocked(scene_id):
		return false
	var unlock_flag := str(scene.get("unlock", ""))
	if unlock_flag.is_empty():
		return false
	flags[unlock_flag] = true
	return true


func visited_scene(scene_id: String) -> bool:
	return bool(flags.get("visited_" + scene_id, false))


func scene_exits(scene_id: String) -> Array:
	var scene := scene_def(scene_id)
	var result: Array = scene.get("exits", [])
	return result if typeof(result) == TYPE_ARRAY else []


func exit_to(from_scene: String, to_scene: String) -> Dictionary:
	for raw_exit in scene_exits(from_scene):
		if typeof(raw_exit) != TYPE_DICTIONARY:
			continue
		if str(raw_exit.get("to", "")) == to_scene:
			return raw_exit
	return {}


func can_move(from_scene: String, to_scene: String) -> bool:
	if from_scene.is_empty() or to_scene.is_empty():
		return false
	if exit_to(from_scene, to_scene).is_empty():
		return false
	return scene_unlocked(to_scene)


func transition_line(from_scene: String, to_scene: String) -> String:
	var exit := exit_to(from_scene, to_scene)
	var raw = exit.get("transition", [])
	var lines: Array = []
	if typeof(raw) == TYPE_ARRAY:
		lines = raw
	elif typeof(raw) == TYPE_STRING and not str(raw).is_empty():
		lines = [raw]
	if lines.is_empty():
		return ""
	var key := "%s>%s" % [from_scene, to_scene]
	var index := int(transition_cursor.get(key, 0))
	transition_cursor[key] = index + 1
	return str(lines[index % lines.size()])


## Breadth-first path along the spatial graph. Locked destinations are treated
## as walls, so the map can only walk edges the player has actually unlocked.
func shortest_path(from_scene: String, to_scene: String) -> Array:
	if from_scene == to_scene:
		return [to_scene]
	if from_scene.is_empty() or to_scene.is_empty():
		return []
	var queue: Array = [[from_scene]]
	var seen := {from_scene: true}
	while not queue.is_empty():
		var path: Array = queue.pop_front()
		var current := str(path[path.size() - 1])
		for raw_exit in scene_exits(current):
			if typeof(raw_exit) != TYPE_DICTIONARY:
				continue
			var next_id := str(raw_exit.get("to", ""))
			if next_id.is_empty() or seen.has(next_id):
				continue
			if not scene_unlocked(next_id):
				continue
			var next_path: Array = path.duplicate()
			next_path.append(next_id)
			if next_id == to_scene:
				return next_path
			seen[next_id] = true
			queue.append(next_path)
	return []


func available_map_scenes() -> Array:
	var result: Array = []
	for scene in data.get("scenes", []):
		var scene_id := str(scene.get("id", ""))
		if scene_id in ["S01", "S11", "S12", "S13"]:
			continue
		if scene.has("map_pos"):
			result.append(scene)
	return result


func unlocked_unvisited_map_scenes() -> Array:
	var result: Array = []
	for scene in available_map_scenes():
		var scene_id := str(scene.get("id", ""))
		if scene_unlocked(scene_id) and not visited_scene(scene_id):
			result.append(scene)
	return result


func register_present_mistake() -> void:
	present_mistakes += 1
	confidence = maxi(0, confidence - 1)


func register_judge_mistake() -> void:
	judge_mistakes += 1


## R3 wrong choices lower the final rating without spending a confidence pip.
func register_downgrade() -> void:
	present_mistakes += 1


func register_mistake() -> void:
	register_present_mistake()


func rescue_if_needed() -> bool:
	if confidence > 0:
		return false
	rescued = true
	hints_used += 1
	confidence = 1
	return true


func total_mistakes() -> int:
	return present_mistakes + judge_mistakes


func confrontation_grade() -> String:
	if rescued:
		return "C"
	var total := total_mistakes()
	if total == 0:
		return "S"
	if total <= 2:
		return "A"
	return "C"


func evaluate_layout() -> String:
	if not branch.is_empty():
		return branch
	var zhao_slots: Array = []
	var argument_slots: Array = []
	for slot_id in layout_slots:
		var card_id := str(layout_slots[slot_id])
		if card_id == "zhao_taken":
			zhao_slots.append(str(slot_id))
		elif card_id == "argument":
			argument_slots.append(str(slot_id))
	var headline := str(layout_slots.get("headline", ""))
	if headline == "zhao_taken":
		return "A"
	if not zhao_slots.is_empty() and not argument_slots.is_empty():
		for zhao_slot in zhao_slots:
			for argument_slot in argument_slots:
				if slots_are_adjacent(zhao_slot, argument_slot):
					return "A"
	var subtitle := str(flags.get("selected_subtitle", ""))
	var layout_data: Dictionary = data.get("layout", {})
	for option in layout_data.get("subtitle_options", []):
		if subtitle in [str(option.get("id", "")), str(option.get("text", ""))] \
				and bool(option.get("suggestive", false)):
			return "A"
	for title in layout_data.get("suggestive_titles", []):
		if subtitle == str(title):
			return "A"
	return "B"


func slots_are_adjacent(first: String, second: String) -> bool:
	if first == second:
		return false
	var pair := [first, second]
	pair.sort()
	var adjacent_pairs := [
		["quote_left", "quote_right"],
		["headline", "quote_left"],
		["headline", "quote_right"],
		["headline", "argument"],
	]
	for candidate in adjacent_pairs:
		candidate.sort()
		if pair == candidate:
			return true
	# Data-defined slot positions also count when their rectangles touch.
	var layout: Dictionary = data.get("layout", {})
	var first_rect := slot_rect(layout, first)
	var second_rect := slot_rect(layout, second)
	if first_rect.has("x") and second_rect.has("x"):
		var a := Rect2(float(first_rect.x), float(first_rect.y), float(first_rect.w), float(first_rect.h))
		var b := Rect2(float(second_rect.x), float(second_rect.y), float(second_rect.w), float(second_rect.h))
		return a.grow(0.025).intersects(b)
	return false


func slot_rect(layout: Dictionary, slot_id: String) -> Dictionary:
	for slot in layout.get("slots", []):
		if slot.get("id", "") == slot_id:
			return slot
	return {}


func save_game() -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"clues": clues.keys(),
		"deductions": deductions.keys(),
		"flags": flags,
		"asked": asked,
		"layout_slots": layout_slots,
		"wrong_notes": wrong_notes,
		"crossed_out": crossed_out.keys(),
		"current_scene": current_scene,
		"location": location,
		"reporter_name": reporter_name,
		"confidence": confidence,
		"present_mistakes": present_mistakes,
		"judge_mistakes": judge_mistakes,
		"hints_used": hints_used,
		"rescued": rescued,
		"confrontation_round": confrontation_round,
		"confrontation_done": confrontation_done,
		"signed": signed,
		"branch": branch,
		"ending_done": ending_done,
		"play_seconds": play_seconds,
		"transition_cursor": transition_cursor,
	}
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("存档写入失败：%s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(payload, "  "))
	return true


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var version := int(parsed.get("version", 0))
	if version <= 0 or version > SAVE_VERSION:
		return false
	reset_progress()
	for clue_id in parsed.get("clues", []):
		if not clue_def(str(clue_id)).is_empty():
			clues[str(clue_id)] = true
	# Older saves treated deductions as automatic facts. Keep their clues and
	# world progress, but drop deductions so the player judges them again.
	if version >= 3:
		for deduction_id in parsed.get("deductions", []):
			if not deduction_def(str(deduction_id)).is_empty():
				deductions[str(deduction_id)] = true
		for note in parsed.get("wrong_notes", []):
			var text := str(note)
			if not text.is_empty() and not wrong_notes.has(text):
				wrong_notes.append(text)
		for deduction_id in parsed.get("crossed_out", []):
			if not deduction_def(str(deduction_id)).is_empty():
				crossed_out[str(deduction_id)] = true
	for key in parsed.get("flags", {}):
		flags[str(key)] = parsed["flags"][key]
	if version < 3:
		# Pre-spatial saves had every non-story scene open; keep them reachable.
		for scene_id in ["S03", "S04", "S05", "S06", "S07", "S08", "S09", "S10b"]:
			var flag := str(scene_def(scene_id).get("unlock", ""))
			if not flag.is_empty():
				flags[flag] = true
	for key in parsed.get("asked", {}):
		asked[str(key)] = parsed["asked"][key]
	for key in parsed.get("layout_slots", {}):
		layout_slots[str(key)] = str(parsed["layout_slots"][key])
	for key in parsed.get("transition_cursor", {}):
		transition_cursor[str(key)] = int(parsed["transition_cursor"][key])
	current_scene = str(parsed.get("current_scene", "S01"))
	location = str(parsed.get("location", current_scene))
	if location in ["S02", "S10", "map", "", "title"]:
		location = "S03"
	if current_scene in ["S02", "S10"]:
		current_scene = "S03"
	reporter_name = str(parsed.get("reporter_name", ""))
	confidence = int(parsed.get("confidence", 3))
	present_mistakes = int(parsed.get("present_mistakes", parsed.get("mistakes", 0)))
	judge_mistakes = int(parsed.get("judge_mistakes", 0)) if version >= 3 else 0
	hints_used = int(parsed.get("hints_used", 0))
	rescued = bool(parsed.get("rescued", false))
	confrontation_round = int(parsed.get("confrontation_round", 0))
	confrontation_done = bool(parsed.get("confrontation_done", false))
	signed = bool(parsed.get("signed", false))
	branch = str(parsed.get("branch", ""))
	ending_done = bool(parsed.get("ending_done", false))
	play_seconds = float(parsed.get("play_seconds", 0.0))
	if version < SAVE_VERSION:
		save_game()
	return true
