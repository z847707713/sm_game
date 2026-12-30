class_name BylineMain
extends Control

## Application router and global services: modal stack, toasts, save/continue.

const NoticeCard := preload("res://scripts/notice_card.gd")

var state: BylineState
var screen_layer: Control
var modal_layer: Control
var toast_layer: Control
var dialogue: BylineDialogue
var current_screen: Control = null
var active_modal: Control = null
var modal_dismissable := true
var title_screen: Control = null
var last_save_time := 0.0


func _ready() -> void:
	BylineUI.install_theme(self)
	state = BylineState.new()
	BylineArt.load_catalog()
	screen_layer = Control.new()
	BylineUI.set_full_rect(screen_layer)
	add_child(screen_layer)
	modal_layer = Control.new()
	BylineUI.set_full_rect(modal_layer)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)
	toast_layer = VBoxContainer.new()
	toast_layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_layer.offset_top = 76
	toast_layer.offset_bottom = 220
	toast_layer.alignment = BoxContainer.ALIGNMENT_CENTER
	toast_layer.add_theme_constant_override("separation", 6)
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_layer)
	dialogue = BylineDialogue.new()
	dialogue.setup(state)
	dialogue.clue_granted.connect(_on_clue_granted)
	dialogue.scenes_unlocked.connect(_on_scenes_unlocked)
	add_child(dialogue)
	# 通知层放在对话之上，保证对话中触发的线索/地点提示不被立绘挡住。
	move_child(toast_layer, get_child_count() - 1)
	show_title()


func _process(delta: float) -> void:
	if current_screen != null and not state.current_scene.is_empty():
		state.play_seconds += delta
	if state.current_scene not in ["", "title"]:
		last_save_time += delta
		if last_save_time >= 60.0:
			last_save_time = 0.0
			state.save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state.current_scene not in ["", "title"]:
			state.save_game()
		get_tree().quit()
		state.save_game()


func replace_screen(screen: Control) -> void:
	# Leaving a screen mid-dialogue must not leave the pending done callback
	# pointing at a freed node (e.g. pressing M while text is still playing).
	if dialogue != null:
		dialogue.stop()
	if current_screen != null:
		current_screen.queue_free()
	current_screen = screen
	screen_layer.add_child(screen)


func show_title() -> void:
	close_modal()
	dialogue.stop()
	state.current_scene = "title"
	var title = preload("res://scripts/screens/title_screen.gd").new()
	title.game = self
	replace_screen(title)


func new_game() -> void:
	state.reset_progress()
	state.current_scene = "S01"
	state.location = "S01"
	show_scene("S01")


func continue_game() -> void:
	if not state.load_game():
		show_title()
		return
	if state.signed:
		show_ending()
	elif state.confrontation_done and state.current_scene == "S12":
		show_layout()
	else:
		show_map()


func show_map() -> void:
	if state.location in ["", "title", "map", "S12", "S13", "S11"]:
		state.location = "S03" if state.scene_unlocked("S03") else "S01"
	state.current_scene = "map"
	state.save_game()
	var map_screen = preload("res://scripts/screens/map_screen.gd").new()
	map_screen.game = self
	replace_screen(map_screen)


## Move along the spatial graph. Direct exits play one transition; a node on
## the section map reached through intermediate rooms plays every edge's
## narration in order (never landing in the intermediate investigation screen).
func travel_to(to_scene: String) -> void:
	if dialogue.visible or active_modal != null:
		return
	var from_scene := state.location
	if from_scene.is_empty() or from_scene == to_scene \
			or from_scene in ["map", "S11", "S12", "S13", "title"]:
		show_scene(to_scene)
		return
	var path := state.shortest_path(from_scene, to_scene)
	if path.is_empty():
		toast(state.scene_lock_hint(to_scene))
		return
	var lines: Array = []
	for index in range(path.size() - 1):
		var line := state.transition_line(str(path[index]), str(path[index + 1]))
		if not line.is_empty():
			lines.append({"speaker": "", "text": line})
	if lines.is_empty():
		show_scene(to_scene)
		return
	play_lines(lines, func(): show_scene(to_scene))


func show_scene(scene_id: String) -> void:
	if scene_id == "S11":
		if not state.gate_ready():
			show_gate_check()
			return
		show_confrontation()
		return
	if scene_id == "S12":
		if state.confrontation_done:
			show_layout()
		return
	if scene_id == "S13":
		if state.signed:
			show_ending()
		return
	var scene := state.scene_def(scene_id)
	if scene.is_empty():
		toast("场景数据不存在：%s" % scene_id)
		return
	if scene_id != "S01" and not state.scene_unlocked(scene_id):
		toast(state.scene_lock_hint(scene_id))
		return
	state.current_scene = scene_id
	state.location = scene_id
	var investigation = preload("res://scripts/screens/investigation_screen.gd").new()
	investigation.game = self
	replace_screen(investigation)


func show_confrontation() -> void:
	if not state.gate_ready():
		show_gate_check()
		return
	state.current_scene = "S11"
	state.location = "S11"
	state.save_game()
	var confrontation = preload("res://scripts/screens/confrontation_screen.gd").new()
	confrontation.game = self
	replace_screen(confrontation)


func show_layout() -> void:
	if not state.confrontation_done:
		show_map()
		return
	if not state.layout_ready():
		show_layout_block()
		return
	state.current_scene = "S12"
	state.location = "S12"
	state.save_game()
	var layout = preload("res://scripts/screens/layout_screen.gd").new()
	layout.game = self
	replace_screen(layout)


func show_layout_block() -> void:
	var missing := state.missing_before_layout()
	var lines: Array = [{
		"speaker": "chenjianguo",
		"text": "别急着排版。发稿之前，还有一条线没理清。",
		"expression": "stern",
	}]
	for raw_entry in missing:
		var entry: Dictionary = raw_entry
		var hint := str(entry.get("hint", "再回现场看看，有没有谁还没问过。"))
		lines.append({"speaker": "chenjianguo", "text": hint, "expression": "neutral"})
	play_lines(lines, show_map)


func show_ending() -> void:
	state.current_scene = "S13"
	state.location = "S13"
	var ending = preload("res://scripts/screens/ending_screen.gd").new()
	ending.game = self
	replace_screen(ending)


func play_lines(lines: Array, on_done: Callable = Callable()) -> void:
	_set_screen_dialogue_mode(true)
	dialogue.play(lines, func():
		if on_done.is_valid():
			on_done.call()
		# Chained play_lines (confession -> aftermath) keeps the mode on until the
		# last line is done.
		if not dialogue.active:
			_set_screen_dialogue_mode(false)
	)


## Screens that draw their own portrait or chrome step aside while dialogue owns
## the screen, so the two portraits never stack on top of each other.
func _set_screen_dialogue_mode(active: bool) -> void:
	if current_screen != null and is_instance_valid(current_screen) \
			and current_screen.has_method("set_dialogue_active"):
		current_screen.set_dialogue_active(active)


func show_gate_check() -> void:
	var missing := state.missing_gate()
	var lines: Array = [{
		"speaker": "chenjianguo",
		"text": "要去见那个姓钱的？链子还断着。你现在去，等于教人家怎么编故事。",
		"expression": "stern",
	}]
	for raw_entry in missing:
		var entry: Dictionary = raw_entry
		var hint := str(entry.get("hint", "再回现场看看，还有哪组线索没凑齐。"))
		lines.append({"speaker": "chenjianguo", "text": hint})
	play_lines(lines, show_map)


func open_notebook(_initial_tab: String = "clues") -> void:
	if active_modal != null:
		return
	var notebook = preload("res://scripts/screens/notebook_modal.gd").new()
	notebook.game = self
	open_modal(notebook)


func open_evidence_picker(correct_ids: Array, on_selected: Callable, on_cancel: Callable = Callable(), target_sentence: String = "") -> void:
	if active_modal != null:
		return
	var picker = preload("res://scripts/screens/evidence_picker.gd").new()
	picker.game = self
	picker.correct_ids = correct_ids
	picker.target_sentence = target_sentence
	picker.selected_callback = on_selected
	picker.cancel_callback = on_cancel
	open_modal(picker)


func open_modal(content: Control, dismissable: bool = true) -> void:
	close_modal()
	modal_dismissable = dismissable
	active_modal = Control.new()
	BylineUI.set_full_rect(active_modal)
	active_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.028, 0.045, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	BylineUI.set_full_rect(dim)
	active_modal.add_child(dim)
	content.mouse_filter = Control.MOUSE_FILTER_STOP
	active_modal.add_child(content)
	modal_layer.add_child(active_modal)


func close_modal() -> void:
	if active_modal != null:
		active_modal.queue_free()
		active_modal = null
	modal_dismissable = true


func toast(message: String, color: Color = BylineUI.PAPER) -> void:
	if message.is_empty():
		return
	var panel := BylineUI.panel(Color("1f2734", 0.96), Color("4a5568"))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := BylineUI.label(message, 16, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 360
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	toast_layer.add_child(panel)
	var tween := create_tween()
	tween.tween_interval(2.8)
	tween.tween_property(panel, "modulate:a", 0.0, 0.45)
	tween.tween_callback(panel.queue_free)


## 精致的顶部通知卡：淡入 + 轻微放大，停留后淡出。
func _show_notice_card(card: NoticeCard, hold: float) -> void:
	toast_layer.add_child(card)
	card.modulate.a = 0.0
	card.scale = Vector2(0.97, 0.97)
	card.resized.connect(func(): card.pivot_offset = card.size * 0.5)
	card.pivot_offset = card.size * 0.5
	card.flash()
	var tween := create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(hold)
	tween.tween_property(card, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(card.queue_free)


func _on_clue_granted(clue_id: String) -> void:
	var clue := state.clue_def(clue_id)
	state.save_game()
	var type_names := {"evidence": "物证", "testimony": "证词", "document": "档案"}
	var type_name := str(type_names.get(str(clue.get("type", "")), "线索"))
	var clue_title := "%s %s" % [str(clue.get("id", clue_id)), str(clue.get("name", clue_id))]
	_show_notice_card(NoticeCard.make(
		NoticeCard.KIND_CLUE,
		"线 索 入 档 · %s" % type_name,
		[clue_title],
		"已收入采访本 · 按 N 查看"
	), 3.0)
	# 线索只「指向」某处；地点要等相关角色对话确认后才解锁。
	var pending := state.pending_clue_destinations(clue_id)
	if not pending.is_empty():
		var places: Array = []
		for raw_id in pending:
			var scene := state.scene_def(str(raw_id))
			places.append(str(scene.get("title", str(raw_id))))
		_show_notice_card(NoticeCard.make(
			NoticeCard.KIND_DESTINATION,
			"线 索 指 向 · 来 自 %s" % str(clue.get("id", clue_id)),
			places,
			"找相关的人问问，确认后就能去"
		), 4.4)


func _on_scenes_unlocked(ids: Array) -> void:
	state.save_game()
	var places: Array = []
	for raw_id in ids:
		var scene_id := str(raw_id)
		var scene := state.scene_def(scene_id)
		places.append(str(scene.get("title", scene_id)))
		if current_screen != null and is_instance_valid(current_screen) \
				and current_screen.has_method("pulse_scene"):
			current_screen.pulse_scene(scene_id)
	if not places.is_empty():
		_show_notice_card(NoticeCard.make(
			NoticeCard.KIND_UNLOCKED,
			"对 话 确 认 · 新 增 可 去 地 点",
			places,
			"打开「移动」或地图就能过去"
		), 3.8)


func make_top_bar(screen_title: String, subtitle: String = "", show_map: bool = true) -> Control:
	var bar := PanelContainer.new()
	var style := BylineUI.style_box(Color("1b222e", 0.96), Color("3c4656"))
	style.content_margin_left = 20
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", style)
	bar.anchor_left = 0
	bar.anchor_right = 1
	bar.offset_left = 18
	bar.offset_right = -18
	bar.offset_top = 14
	bar.offset_bottom = 72
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	bar.add_child(hbox)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	hbox.add_child(title_box)
	title_box.add_child(BylineUI.label(screen_title, 22, BylineUI.PAPER))
	if not subtitle.is_empty():
		title_box.add_child(BylineUI.label(subtitle, 12, BylineUI.PAPER_DIM))
	if show_map:
		hbox.add_child(BylineUI.small_button("小区地图 M", show_map_pressed))
	return bar


func show_map_pressed() -> void:
	if dialogue.visible:
		return
	if active_modal != null:
		close_modal()
	show_map()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if dialogue.visible:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.keycode == KEY_ESCAPE and active_modal != null:
		if modal_dismissable:
			close_modal()
		get_viewport().set_input_as_handled()
		return
	if active_modal != null:
		return
	if event.keycode == KEY_N:
		open_notebook()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_M and state.current_scene not in ["map", "S11", "S12", "S13", "title"]:
		show_map()
		get_viewport().set_input_as_handled()
