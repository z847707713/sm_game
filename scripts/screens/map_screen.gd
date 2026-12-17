extends Control

## 改造 E：空间化地图。
## - 左侧：当前位置 + 可走的路（出口列表，硬强制移动）
## - 右侧：小区剖面图（院子 / 五号楼 / 居委会），未解锁节点不画
## - 节点状态：已访问实心、已解锁未访问空心微光、当前位置金色脉冲

var game: BylineMain
var location_title: Label
var location_desc: Label
var exit_box: VBoxContainer
var exit_buttons: Dictionary = {}
var section_canvas: SectionCanvas
var map_area: Control
var node_buttons: Dictionary = {}
var story_button: Button


func _ready() -> void:
	BylineUI.set_full_rect(self)
	_build_background()
	add_child(game.make_top_bar("建设路小区 · 采访地图", "", false))
	_build_objective()
	_build_location_panel()
	_build_section_map()
	game.state.save_game()
	set_process(true)


func _process(delta: float) -> void:
	for raw_id in node_buttons:
		var button: MapNodeButton = node_buttons[raw_id]
		if button != null and is_instance_valid(button) and button.current:
			button.pulse += delta * 3.0
			button.queue_redraw()


func _build_background() -> void:
	var color := ColorRect.new()
	color.color = Color("17130f")
	BylineUI.set_full_rect(color)
	add_child(color)
	var glow := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.36, 0.29, 0.20, 0.35))
	gradient.set_color(1, Color(0.05, 0.04, 0.03, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 1.0)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 128
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	BylineUI.set_full_rect(glow)
	add_child(glow)


func _build_objective() -> void:
	var panel := BylineUI.panel(Color("211b15", 0.95), Color("6b573e"))
	panel.anchor_left = 0.02
	panel.anchor_right = 0.98
	panel.offset_top = 84
	panel.offset_bottom = 154
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	row.add_child(BylineUI.label("当前方向", 15, BylineUI.GOLD))
	var goal := BylineUI.wrapped(_goal_text(), 16)
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(goal)
	var unvisited := game.state.unlocked_unvisited_map_scenes().size()
	var unvisited_text := "这栋楼还有 %d 处没去看过" % unvisited if unvisited > 0 else "解锁的地方都去过了"
	row.add_child(BylineUI.label(unvisited_text, 14, BylineUI.PAPER_DIM))
	if not game.state.gate_ready():
		var missing_count := game.state.missing_gate().size()
		row.add_child(BylineUI.small_button("推理板 · 缺 %d" % missing_count, func(): game.open_notebook("deductions")))
	elif not game.state.confrontation_done:
		row.add_child(BylineUI.label("证据链已齐", 15, BylineUI.GREEN))
	elif not game.state.layout_ready():
		row.add_child(BylineUI.small_button("发稿检查 · 缺 %d" % game.state.missing_before_layout().size(), func(): game.open_notebook("deductions")))
	else:
		row.add_child(BylineUI.label("证据链已齐", 15, BylineUI.GREEN))


func _goal_text() -> String:
	var state: BylineState = game.state
	if not state.gate_ready():
		return "走访院子、五楼和周边；线索凑齐后按 R 判断推论。对质前还差 %d 条关键推论。" % state.missing_gate().size()
	if not state.confrontation_done:
		return "四条关键推论已齐。离开小区，去街边小饭馆见钱进。"
	if not state.layout_ready():
		return "对质结束。发稿前还有一条线没理清：回推理板想想赵志刚那晚到底在哪儿。"
	if not state.signed:
		return "回报社拼版面；卡片的摆法会决定读者怎么理解这起案子。"
	return "去报社巷口，看看那篇报道留下了什么。"


func _build_location_panel() -> void:
	var panel := BylineUI.panel(Color("1d1813", 0.94), Color("5c4a37"))
	panel.anchor_left = 0.02
	panel.anchor_right = 0.30
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_top = 166
	panel.offset_bottom = -24
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.label("当前位置", 13, BylineUI.GOLD))
	location_title = BylineUI.label("", 22, BylineUI.PAPER)
	location_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(location_title)
	location_desc = BylineUI.wrapped("", 14, BylineUI.PAPER_DIM)
	location_desc.custom_minimum_size.y = 44
	vbox.add_child(location_desc)
	vbox.add_child(HSeparator.new())
	vbox.add_child(BylineUI.label("可走的路", 14, BylineUI.GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	exit_box = VBoxContainer.new()
	exit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_box.add_theme_constant_override("separation", 8)
	scroll.add_child(exit_box)
	story_button = BylineUI.button("", _on_story_pressed, true)
	vbox.add_child(story_button)
	_refresh_location()


func _refresh_location() -> void:
	for child in exit_box.get_children():
		child.queue_free()
	exit_buttons.clear()
	var current_location := str(game.state.location)
	if current_location.is_empty() or current_location in ["map", "title"]:
		current_location = "S03" if game.state.scene_unlocked("S03") else "S01"
	var scene := game.state.scene_def(current_location)
	location_title.text = str(scene.get("title", "建设路小区"))
	location_desc.text = str(scene.get("map_description", ""))
	var any := false
	var exits := game.state.scene_exits(current_location)
	for raw_exit in exits:
		if typeof(raw_exit) != TYPE_DICTIONARY:
			continue
		var exit_data: Dictionary = raw_exit
		var to_scene := str(exit_data.get("to", ""))
		if to_scene.is_empty() or not game.state.scene_unlocked(to_scene):
			continue
		var target := game.state.scene_def(to_scene)
		var target_title := str(target.get("title", to_scene))
		var button := BylineUI.button(str(exit_data.get("label", target_title)), func(): _travel_to(to_scene))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 42
		button.focus_mode = Control.FOCUS_NONE
		exit_box.add_child(button)
		var status := "去过 · %s" % target_title if game.state.visited_scene(to_scene) else "还没去过 · %s" % target_title
		var status_label := BylineUI.label(status, 12, BylineUI.PAPER_DIM)
		status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		exit_box.add_child(status_label)
		exit_buttons[to_scene] = button
		any = true
	if not any:
		exit_box.add_child(BylineUI.label("这里暂时没有别的出口。", 14, BylineUI.PAPER_DIM))
	_update_story_button()


func _update_story_button() -> void:
	if story_button == null:
		return
	if not game.state.confrontation_done:
		if game.state.gate_ready():
			story_button.text = "离开小区 · 去小饭馆对质"
		else:
			story_button.text = "离开小区 · 街边小饭馆"
	elif not game.state.signed:
		story_button.text = "回报社拼版面"
	else:
		story_button.text = "去报社巷口"


func _on_story_pressed() -> void:
	if not game.state.confrontation_done:
		game.show_scene("S11")
	elif not game.state.signed:
		game.show_layout()
	else:
		game.show_scene("S13")


func _build_section_map() -> void:
	map_area = Control.new()
	map_area.anchor_left = 0.315
	map_area.anchor_right = 0.985
	map_area.anchor_top = 0.0
	map_area.anchor_bottom = 1.0
	map_area.offset_top = 166
	map_area.offset_bottom = -24
	map_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_area)
	section_canvas = SectionCanvas.new()
	section_canvas.game = game
	BylineUI.set_full_rect(section_canvas)
	section_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_area.add_child(section_canvas)
	for raw_scene in game.state.available_map_scenes():
		var scene: Dictionary = raw_scene
		var scene_id := str(scene.get("id", ""))
		if not game.state.scene_unlocked(scene_id):
			continue
		var pos: Dictionary = scene.get("map_pos", {})
		if pos.is_empty():
			continue
		var button := MapNodeButton.new()
		button.setup(
			str(scene.get("title", scene_id)),
			game.state.visited_scene(scene_id),
			str(game.state.location) == scene_id
		)
		button.pressed.connect(func(): _on_node_pressed(scene_id))
		button.anchor_left = clampf(float(pos.get("x", 0.5)), 0.02, 0.95)
		button.anchor_right = button.anchor_left
		button.anchor_top = clampf(float(pos.get("y", 0.5)), 0.05, 0.95)
		button.anchor_bottom = button.anchor_top
		button.offset_left = -20
		button.offset_right = 210
		button.offset_top = -22
		button.offset_bottom = 22
		map_area.add_child(button)
		node_buttons[scene_id] = button


func _on_node_pressed(scene_id: String) -> void:
	if game.dialogue.visible or game.dialogue.active:
		return
	game.travel_to(scene_id)


func _travel_to(scene_id: String) -> void:
	if game.dialogue.visible or game.dialogue.active:
		return
	game.travel_to(scene_id)


func pulse_scene(scene_id: String) -> void:
	var button: MapNodeButton = node_buttons.get(scene_id)
	if button != null and is_instance_valid(button):
		var tween := create_tween()
		tween.tween_property(button, "modulate", Color(1.45, 1.28, 0.78, 1.0), 0.15)
		tween.tween_property(button, "modulate", Color(1, 1, 1, 1), 0.15)


## 剖面图底层：地面、五号楼剖面、楼层线与已解锁节点之间的连线。
class SectionCanvas extends Control:
	var game: BylineMain
	var pulse := 0.0

	func _process(delta: float) -> void:
		pulse = fmod(pulse + delta, TAU)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 1.0 or h <= 1.0:
			return
		var ink := Color("4b3d2e")
		var dim_ink := Color("3a2e23")
		var gold := Color("c7a15b")
		var font := get_theme_default_font()
		# 地面与小区边界
		draw_line(Vector2(0, h * 0.86), Vector2(w, h * 0.86), ink, 2.0)
		draw_line(Vector2(w * 0.02, h * 0.88), Vector2(w * 0.84, h * 0.88), dim_ink, 1.0)
		# 五号楼剖面
		var bx := w * 0.46
		var by := h * 0.06
		var bw := w * 0.30
		var bh := h * 0.80
		draw_rect(Rect2(bx, by, bw, bh), Color(0.22, 0.18, 0.14, 0.72), true)
		draw_rect(Rect2(bx, by, bw, bh), ink, false, 2.0)
		var floor_h := bh / 5.0
		for floor_index in range(1, 5):
			var y := by + floor_h * floor_index
			draw_line(Vector2(bx, y), Vector2(bx + bw, y), dim_ink, 1.0)
		for floor_index in range(5):
			var label := "%dF" % (5 - floor_index)
			draw_string(font, Vector2(bx + 8, by + floor_h * floor_index + 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.72, 0.63, 0.48, 0.7))
		# 院子与小区外的简笔
		draw_rect(Rect2(w * 0.04, h * 0.24, w * 0.12, h * 0.10), Color(0.20, 0.17, 0.13, 0.65), true)
		draw_rect(Rect2(w * 0.04, h * 0.24, w * 0.12, h * 0.10), dim_ink, false, 1.0)
		draw_line(Vector2(w * 0.10, h * 0.86), Vector2(w * 0.10, h * 0.34), Color(0.42, 0.34, 0.25, 0.5), 3.0)
		draw_line(Vector2(w * 0.10, h * 0.58), Vector2(w * 0.46, h * 0.58), Color(0.42, 0.34, 0.25, 0.35), 2.0)
		# 空间连线：只在两端都已解锁时画
		var drawn := {}
		for raw_scene in game.state.available_map_scenes():
			var scene: Dictionary = raw_scene
			var from_id := str(scene.get("id", ""))
			if not game.state.scene_unlocked(from_id):
				continue
			var from_pos: Dictionary = scene.get("map_pos", {})
			if from_pos.is_empty():
				continue
			for raw_exit in game.state.scene_exits(from_id):
				if typeof(raw_exit) != TYPE_DICTIONARY:
					continue
				var to_id := str(raw_exit.get("to", ""))
				if to_id.is_empty() or to_id == from_id or not game.state.scene_unlocked(to_id):
					continue
				var pair := [from_id, to_id]
				pair.sort()
				var key := "%s|%s" % [pair[0], pair[1]]
				if drawn.has(key):
					continue
				var to_scene := game.state.scene_def(to_id)
				var to_pos: Dictionary = to_scene.get("map_pos", {})
				if to_pos.is_empty():
					continue
				drawn[key] = true
				var a := Vector2(float(from_pos.get("x", 0.5)) * w, float(from_pos.get("y", 0.5)) * h)
				var b := Vector2(float(to_pos.get("x", 0.5)) * w, float(to_pos.get("y", 0.5)) * h)
				draw_line(a, b, Color(gold.r, gold.g, gold.b, 0.22), 2.0, true)
		# 当前位置的呼吸圈由节点按钮绘制，这里补一层柔光
		var loc := str(game.state.location)
		var loc_scene := game.state.scene_def(loc)
		if not loc_scene.is_empty() and loc_scene.has("map_pos") and game.state.scene_unlocked(loc):
			var pos: Dictionary = loc_scene.get("map_pos", {})
			var center := Vector2(float(pos.get("x", 0.5)) * w, float(pos.get("y", 0.5)) * h)
			var radius := 18.0 + sin(pulse) * 4.0
			draw_arc(center, radius, 0, TAU, 32, Color(gold.r, gold.g, gold.b, 0.45), 2.0, true)


class MapNodeButton extends Button:
	var node_title := ""
	var visited := false
	var current := false
	var pulse := 0.0

	func setup(title_text: String, is_visited: bool, is_current: bool) -> void:
		node_title = title_text
		visited = is_visited
		current = is_current
		text = ""
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = title_text + ("（当前位置）" if is_current else ("（去过）" if is_visited else "（还没去过）"))
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)
		var hover := BylineUI.style_box(Color(0.78, 0.64, 0.38, 0.14), Color(0.78, 0.64, 0.38, 0.35), 1, 4)
		hover.content_margin_left = 0
		hover.content_margin_right = 0
		hover.content_margin_top = 0
		hover.content_margin_bottom = 0
		add_theme_stylebox_override("hover", hover)

	func _draw() -> void:
		var center := Vector2(20, size.y * 0.5)
		var gold := Color("c7a15b")
		var paper := Color("d8c39a")
		if current:
			draw_circle(center, 15.0 + sin(pulse) * 2.5, Color(gold.r, gold.g, gold.b, 0.22))
			draw_circle(center, 8.0, gold)
			draw_arc(center, 13.0, 0, TAU, 28, Color(gold.r, gold.g, gold.b, 0.8), 2.0, true)
		elif visited:
			draw_circle(center, 13.0, Color(gold.r, gold.g, gold.b, 0.10))
			draw_circle(center, 8.0, paper)
		else:
			draw_circle(center, 15.0 + sin(pulse * 0.7) * 2.0, Color(gold.r, gold.g, gold.b, 0.10))
			draw_circle(center, 11.0, Color(gold.r, gold.g, gold.b, 0.12))
			draw_arc(center, 8.0, 0, TAU, 28, gold, 2.5, true)
		var font := get_theme_default_font()
		var color := gold if current else paper
		if not current and not visited:
			color = Color("e8d5b0")
		draw_string(font, Vector2(38, size.y * 0.5 + 6), node_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, color)
