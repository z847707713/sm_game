extends Control

var game: BylineMain
var scene_data: Dictionary = {}
var scene_id := ""
var actions_box: VBoxContainer
var top_bar: Control
var header_panel: Control
var hotspot_layer: Control
var action_panel: Control
var running := false
var entry_playing := false


func _ready() -> void:
	BylineUI.set_full_rect(self)
	scene_id = game.state.current_scene
	scene_data = game.state.scene_def(scene_id)
	_build_background()
	top_bar = game.make_top_bar(
		str(scene_data.get("title", scene_id)),
		"现场调查 · 线索会自动收入采访本",
		true
	)
	add_child(top_bar)
	_build_scene_header()
	_build_hotspots()
	_build_action_panel()
	game.state.save_game()
	if not str(scene_data.get("id", "")).is_empty() and not game.state.require_flags(["visited_" + scene_id]):
		entry_playing = true
		game.play_lines(scene_data.get("entry", []), _on_entry_finished)


## Called by main while a dialogue owns the screen: hide the investigation chrome
## so the standing portrait reads against the scene instead of against buttons.
func set_dialogue_active(active: bool) -> void:
	for node in [top_bar, header_panel, hotspot_layer, action_panel]:
		if node != null and is_instance_valid(node):
			node.visible = not active


func _build_background() -> void:
	var texture := BylineArt.background(str(scene_data.get("background", "")))
	if texture:
		var bg := TextureRect.new()
		bg.texture = texture
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.82, 0.80, 0.74, 1)
		BylineUI.set_full_rect(bg)
		add_child(bg)
	else:
		var color := ColorRect.new()
		color.color = Color("2a231b")
		BylineUI.set_full_rect(color)
		add_child(color)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.032, 0.025, 0.24)
	BylineUI.set_full_rect(shade)
	add_child(shade)


func _build_scene_header() -> void:
	header_panel = BylineUI.panel(Color("201a14", 0.91), Color("5f4d38"))
	header_panel.anchor_left = 0.025
	header_panel.anchor_top = 0.13
	header_panel.anchor_right = 0.68
	header_panel.offset_top = 94
	header_panel.offset_bottom = 154
	add_child(header_panel)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	header_panel.add_child(hbox)
	hbox.add_child(BylineUI.label(scene_id, 15, BylineUI.GOLD))
	var desc := BylineUI.wrapped(str(scene_data.get("map_description", "观察现场，和知情人交谈。")), 15, BylineUI.PAPER_DIM)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(desc)


func _build_hotspots() -> void:
	if scene_id == "S01":
		return
	hotspot_layer = Control.new()
	hotspot_layer.anchor_left = 0.025
	hotspot_layer.anchor_top = 0.25
	hotspot_layer.anchor_right = 0.685
	hotspot_layer.anchor_bottom = 0.88
	hotspot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hotspot_layer)
	var index := 0
	for action in scene_data.get("interactions", []):
		if game.state.action_is_done(action) and bool(action.get("once", true)):
			continue
		var marker := BylineUI.small_button(str(index + 1), func(): _start_action(action))
		marker.tooltip_text = str(action.get("label", "调查"))
		marker.custom_minimum_size = Vector2(42, 38)
		marker.anchor_left = clampf(float(action.get("x", 0.12 + (index % 4) * 0.19)), 0.02, 0.90)
		marker.anchor_top = clampf(float(action.get("y", 0.45 + (index % 3) * 0.16)), 0.03, 0.88)
		marker.offset_right = 42
		marker.offset_bottom = 38
		var style := BylineUI.style_box(Color("6d3428", 0.94), BylineUI.GOLD, 1, 19)
		marker.add_theme_stylebox_override("normal", style)
		hotspot_layer.add_child(marker)
		index += 1
	var hint := BylineUI.label("点击场景中的编号勘查；也可以直接使用右侧调查清单。", 13, Color("d0bd99"))
	hint.anchor_left = 0.035
	hint.anchor_top = 0.91
	hint.anchor_right = 0.67
	hint.offset_bottom = 28
	hint.offset_right = 0
	add_child(hint)


func _build_action_panel() -> void:
	action_panel = BylineUI.panel(Color("1d1813", 0.97), Color("66523a"))
	action_panel.anchor_left = 0.715
	action_panel.anchor_top = 0.13
	action_panel.anchor_right = 0.975
	action_panel.anchor_bottom = 0.955
	add_child(action_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	action_panel.add_child(vbox)
	vbox.add_child(BylineUI.title("调查 / 话题", 23))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	actions_box = VBoxContainer.new()
	actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_box.add_theme_constant_override("separation", 8)
	scroll.add_child(actions_box)
	_populate_actions(vbox)


func _populate_actions(parent_vbox: VBoxContainer) -> void:
	for child in actions_box.get_children():
		child.queue_free()
	var interactions: Array = scene_data.get("interactions", [])
	if not interactions.is_empty():
		actions_box.add_child(BylineUI.label("现 场 勘 查", 13, BylineUI.GOLD))
		for action in interactions:
			actions_box.add_child(_action_button(action, "勘查"))
	var topics: Array = scene_data.get("topics", [])
	if not topics.is_empty():
		actions_box.add_child(BylineUI.spacer())
		actions_box.add_child(BylineUI.label("对 话 话 题", 13, BylineUI.GOLD))
		for topic in topics:
			actions_box.add_child(_action_button(topic, "询问"))
	var revisit: Array = scene_data.get("revisit", [])
	if not revisit.is_empty() and game.state.require_flags(["visited_" + scene_id]):
		actions_box.add_child(BylineUI.spacer())
		actions_box.add_child(BylineUI.small_button("再听陈叔说两句", func(): game.play_lines(revisit)))
	if scene_id != "S01":
		actions_box.add_child(BylineUI.spacer())
		actions_box.add_child(BylineUI.small_button("返回采访地图 M", game.show_map))


func _action_button(action: Dictionary, prefix: String) -> Button:
	var done := game.state.action_is_done(action)
	var requirements: Dictionary = action.get("requires", {})
	var available := game.state.requirements_met(requirements)
	var label := str(action.get("label", "调查"))
	var text := "%s · %s" % [prefix, label]
	if done:
		text = "✓ " + text
	elif not available:
		text = "🔒 " + text
	var replayable := bool(action.get("once", true)) == false
	var button := BylineUI.small_button(text, func(): _start_action(action), not done and available)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 42
	button.disabled = (done and not replayable) or not available
	if not available and not done:
		button.tooltip_text = game.state.requirement_hint(requirements)
	return button


func _start_action(action: Dictionary) -> void:
	if running or entry_playing or game.dialogue.visible:
		return
	var requirements: Dictionary = action.get("requires", {})
	if not game.state.requirements_met(requirements):
		game.toast(game.state.requirement_hint(requirements), Color("d9a477"))
		return
	if game.state.action_is_done(action) and bool(action.get("once", true)):
		return
	running = true
	var lines: Array = action.get("lines", [])
	if lines.is_empty():
		lines = [{"speaker": "", "text": str(action.get("empty_text", "没有更多发现。"))}]
	game.play_lines(lines, func(): _on_action_finished(action))


func _on_action_finished(action: Dictionary) -> void:
	game.state.grant_all(action.get("grants", []))
	game.announce_deductions()
	var flag := str(action.get("flag", ""))
	if not flag.is_empty():
		game.state.set_flag(flag)
	running = false
	game.state.save_game()
	_rebuild_screen()


func _rebuild_screen() -> void:
	var new_screen = preload("res://scripts/screens/investigation_screen.gd").new()
	new_screen.game = game
	game.replace_screen(new_screen)


func _on_entry_finished() -> void:
	entry_playing = false
	game.state.set_flag("visited_" + scene_id)
	game.state.save_game()
	if scene_id == "S01":
		game.show_map()
