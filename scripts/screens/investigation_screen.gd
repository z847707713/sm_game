extends Control

## Spatial investigation screen (改造 F):
## - no right-hand checklist, no numbering, no explanatory footer
## - people stand in the scene; clicking them plays a greeting then topics
## - evidence hotspots are breathing rings on the left, toggled by the lens
## - every hotspot disappears once done, and unmet hotspots never appear.

var game: BylineMain
var scene_data: Dictionary = {}
var scene_id := ""
var top_bar: Control
var story_button: Button
var portrait_layer: Control
var portrait_frame: Control
var portrait_rect: TextureRect
var portrait_button: Button
var npc: Dictionary = {}
var hotspot_layer: Control
var action_root: CenterContainer
var action_dock: PanelContainer
var action_bar: HBoxContainer
var action_cards: Dictionary = {}
var list_button: Button
var exit_bar_open := false
var fallback_layer: Control
var fallback_box: VBoxContainer
var topic_layer: VBoxContainer
var exit_bar: PanelContainer
var exit_box: HFlowContainer
var exit_buttons: Dictionary = {}
var pulse_ids: Array = []
var mode := "look"
var running := false
var entry_playing := false
var topic_open := false
var topic_tween: Tween
var flash_tween: Tween
var reveal_pending := false


func _ready() -> void:
	BylineUI.set_full_rect(self)
	scene_id = game.state.current_scene
	scene_data = game.state.scene_def(scene_id)
	_build_background()
	_build_scene_header()
	_build_portrait()
	_build_hotspot_layer()
	_build_action_bar()
	_build_list_button()
	_build_exit_bar()
	_build_topic_layer()
	_build_fallback_layer()
	game.state.save_game()
	var first_visit := not game.state.require_flags(["visited_" + scene_id])
	if first_visit:
		entry_playing = true
		reveal_pending = true
		game.play_lines(scene_data.get("entry", []), _on_entry_finished)
	else:
		_refresh_scene()


func set_dialogue_active(active: bool) -> void:
	for node in [top_bar, portrait_layer, hotspot_layer, action_root, list_button, exit_bar, topic_layer, fallback_layer]:
		if node != null and is_instance_valid(node):
			node.visible = not active
	if not active:
		_restore_layer_visibility()


func _restore_layer_visibility() -> void:
	if top_bar != null and is_instance_valid(top_bar):
		top_bar.visible = true
	if hotspot_layer != null and is_instance_valid(hotspot_layer):
		hotspot_layer.visible = true
	if portrait_layer != null and is_instance_valid(portrait_layer):
		portrait_layer.visible = true
	if action_root != null and is_instance_valid(action_root):
		action_root.visible = true
	if list_button != null and is_instance_valid(list_button):
		list_button.visible = mode != "look"
	if exit_bar != null and is_instance_valid(exit_bar):
		exit_bar.visible = exit_bar_open and not exit_buttons.is_empty()
	if topic_layer != null and is_instance_valid(topic_layer):
		topic_layer.visible = topic_open
	if fallback_layer != null and is_instance_valid(fallback_layer):
		fallback_layer.visible = false


func _build_background() -> void:
	var texture := BylineArt.background(str(scene_data.get("background", "")))
	if texture:
		var bg := TextureRect.new()
		bg.texture = texture
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var tint: Array = scene_data.get("modulate", [0.82, 0.80, 0.74])
		if tint.size() >= 3:
			bg.modulate = Color(float(tint[0]) + 0.20, float(tint[1]) + 0.20, float(tint[2]) + 0.24, 1)
		else:
			bg.modulate = Color(0.86, 0.86, 0.90, 1)
		BylineUI.set_full_rect(bg)
		add_child(bg)
	else:
		var color := ColorRect.new()
		color.color = Color("1c232f")
		BylineUI.set_full_rect(color)
		add_child(color)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.055, 0.28)
	BylineUI.set_full_rect(shade)
	add_child(shade)


# 参考主视觉：左上角只留一块地点牌、右上角当前目标按钮（离开小区 / 回报社），
# 不再用通栏顶栏，把头顶空间让给居中立绘；底部中央放三张纸卡片按钮（对话 / 调查 / 移动）。
func _build_scene_header() -> void:
	top_bar = Control.new()
	BylineUI.set_full_rect(top_bar)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)
	var plaque := PanelContainer.new()
	var style := BylineUI.style_box(Color("1b222e", 0.84), Color("465062"), 1, 5)
	style.content_margin_left = 16
	style.content_margin_right = 18
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	plaque.add_theme_stylebox_override("panel", style)
	plaque.anchor_left = 0.0
	plaque.anchor_top = 0.0
	plaque.anchor_right = 0.0
	plaque.anchor_bottom = 0.0
	plaque.offset_left = 18
	plaque.offset_top = 16
	plaque.offset_right = 318
	plaque.offset_bottom = 62
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(plaque)
	var title_label := BylineUI.title(str(scene_data.get("title", scene_id)), 21)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	plaque.add_child(title_label)
	story_button = BylineUI.small_button("", _on_story_pressed)
	story_button.focus_mode = Control.FOCUS_NONE
	story_button.anchor_left = 1.0
	story_button.anchor_top = 0.0
	story_button.anchor_right = 1.0
	story_button.anchor_bottom = 0.0
	story_button.offset_left = -280
	story_button.offset_top = 18
	story_button.offset_right = -18
	story_button.offset_bottom = 56
	top_bar.add_child(story_button)
	_update_story_button()


## 右上角剧情目标：对质前离开小区，对质后回报社拼版，发稿后去巷口。
func _update_story_button() -> void:
	if story_button == null or not is_instance_valid(story_button):
		return
	if not game.state.confrontation_done:
		if game.state.gate_ready():
			story_button.text = "离开小区 · 去小饭馆对质"
			story_button.tooltip_text = "证据链已齐，去找钱进"
		else:
			story_button.text = "离开小区 · 街边小饭馆"
			story_button.tooltip_text = "关键线索还差 %d 组" % game.state.missing_gate().size()
	elif not game.state.signed:
		story_button.text = "回报社拼版面"
		if game.state.layout_ready():
			story_button.tooltip_text = "证据链已齐，回拼版桌"
		else:
			story_button.tooltip_text = "发稿前还差 %d 组线索" % game.state.missing_before_layout().size()
	else:
		story_button.text = "去报社巷口"
		story_button.tooltip_text = "去巷口看看"


func _on_story_pressed() -> void:
	if running or entry_playing or game.dialogue.visible or game.dialogue.active:
		return
	if not game.state.confrontation_done:
		game.show_scene("S11")
	elif not game.state.signed:
		game.show_layout()
	else:
		game.show_scene("S13")


func _build_portrait() -> void:
	portrait_layer = Control.new()
	BylineUI.set_full_rect(portrait_layer)
	portrait_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait_layer)
	var npcs: Array = scene_data.get("npcs", [])
	if npcs.is_empty():
		return
	npc = npcs[0]
	# 参考图构图：按框宽放大到露出上半身，头顶贴近画面上沿，下半身延伸到画面底
	# 并被底部卡片遮住；裁切只发生在屏幕底边，不在画面中间留下横切线。
	portrait_frame = Control.new()
	portrait_frame.anchor_left = 0.25
	portrait_frame.anchor_top = 0.0
	portrait_frame.anchor_right = 0.75
	portrait_frame.anchor_bottom = 1.0
	portrait_frame.clip_contents = true
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_layer.add_child(portrait_frame)
	portrait_rect = TextureRect.new()
	portrait_rect.texture = _portrait_texture()
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.anchor_left = 0.0
	portrait_rect.anchor_top = 0.0
	portrait_rect.anchor_right = 1.0
	portrait_rect.anchor_bottom = 0.0
	portrait_rect.offset_left = 0.0
	portrait_rect.offset_right = 0.0
	portrait_rect.offset_top = 0.0
	portrait_frame.add_child(portrait_rect)
	_fit_portrait_rect()

	portrait_button = Button.new()
	portrait_button.flat = true
	portrait_button.text = ""
	portrait_button.focus_mode = Control.FOCUS_NONE
	portrait_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	portrait_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	portrait_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	portrait_button.anchor_left = 0.25
	portrait_button.anchor_top = 0.0
	portrait_button.anchor_right = 0.75
	portrait_button.anchor_bottom = 1.0
	portrait_button.pressed.connect(_on_npc_clicked)
	portrait_layer.add_child(portrait_button)


func _fit_portrait_rect() -> void:
	if portrait_rect == null or portrait_rect.texture == null:
		return
	var frame_width := get_viewport_rect().size.x \
			* (portrait_frame.anchor_right - portrait_frame.anchor_left)
	var texture := portrait_rect.texture
	portrait_rect.offset_bottom = frame_width * float(texture.get_height()) / float(texture.get_width())


func _npc_name() -> String:
	return str(game.state.character_def(str(npc.get("char", ""))).get("name", npc.get("char", "")))


func _npc_expression(entry: Dictionary) -> String:
	var expression := str(entry.get("expression", "neutral"))
	for raw_rule in entry.get("expression_after", []):
		if typeof(raw_rule) != TYPE_DICTIONARY:
			continue
		var rule: Dictionary = raw_rule
		if game.state.requirements_met(rule.get("requires", {})):
			expression = str(rule.get("expression", expression))
	return expression


func _portrait_texture() -> Texture2D:
	if npc.is_empty():
		return null
	var character := game.state.character_def(str(npc.get("char", "")))
	return BylineArt.portrait(character, _npc_expression(npc))


func _build_hotspot_layer() -> void:
	hotspot_layer = Control.new()
	BylineUI.set_full_rect(hotspot_layer)
	hotspot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hotspot_layer)


func _build_action_bar() -> void:
	# 底部中央命令栏：墨色横条像一条剪报底版，三枚档案标签按钮横向排开。
	# 选中项翻成旧纸色并带朱红竖条，像指针一样指出当前所在；不再使用亮色大卡片与彩色 emoji。
	action_root = CenterContainer.new()
	action_root.anchor_left = 0.0
	action_root.anchor_top = 1.0
	action_root.anchor_right = 1.0
	action_root.anchor_bottom = 1.0
	action_root.offset_top = -98
	action_root.offset_bottom = -14
	action_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(action_root)
	action_dock = PanelContainer.new()
	var dock_style := BylineUI.style_box(Color("161c26", 0.88), Color("465062"), 1, 4)
	dock_style.content_margin_left = 10
	dock_style.content_margin_right = 10
	dock_style.content_margin_top = 8
	dock_style.content_margin_bottom = 8
	dock_style.shadow_color = Color(0, 0, 0, 0.45)
	dock_style.shadow_size = 6
	dock_style.shadow_offset = Vector2(0, 3)
	action_dock.add_theme_stylebox_override("panel", dock_style)
	action_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	action_root.add_child(action_dock)
	action_bar = HBoxContainer.new()
	action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	action_bar.add_theme_constant_override("separation", 10)
	action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_dock.add_child(action_bar)
	_rebuild_action_cards()


## 命令栏里的单枚标签：线描图标 + 楷体文字，自制 icon 取代 emoji。
func _make_action_card(key: String, kind: String, caption: String, action: Callable, active: bool, badge_count: int = 0, badge_text: String = "") -> Button:
	var card := Button.new()
	card.name = "Card_" + key
	card.text = ""
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.custom_minimum_size = Vector2(168, 62)
	var ink_color := Color("1a202a") if active else BylineUI.PAPER
	var icon_color := BylineUI.RED if active else Color("c9a978")
	var accent_color := BylineUI.RED if active else Color("465062")
	var normal: StyleBoxFlat
	if active:
		normal = BylineUI.style_box(Color("ded8ca", 0.97), BylineUI.RED_BRIGHT, 2, 3)
	else:
		normal = BylineUI.style_box(Color("202836", 0.94), Color("3c4656"), 1, 3)
	card.add_theme_stylebox_override("normal", normal)
	var hover_bg := Color("efe8da", 0.99) if active else Color("2b3546", 0.97)
	card.add_theme_stylebox_override("hover", BylineUI.style_box(hover_bg, BylineUI.GOLD, 2, 3))
	var pressed_bg := Color("cdc7b8", 0.99) if active else Color("1a212d", 0.98)
	card.add_theme_stylebox_override("pressed", BylineUI.style_box(pressed_bg, BylineUI.RED_BRIGHT, 2, 3))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.pressed.connect(action)

	var accent := ColorRect.new()
	accent.color = accent_color
	accent.anchor_left = 0.0
	accent.anchor_top = 0.0
	accent.anchor_right = 0.0
	accent.anchor_bottom = 1.0
	accent.offset_left = 0
	accent.offset_right = 4
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(accent)

	var row := HBoxContainer.new()
	card.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -10
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := ActionIcon.new()
	icon.setup(kind, icon_color)
	row.add_child(icon)
	var caption_label := BylineUI.title(caption, 21)
	caption_label.add_theme_color_override("font_color", ink_color)
	caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption_label)
	card.mouse_entered.connect(func():
		icon.set_ink(Color("1a202a") if active else Color("f2e3c4"))
		caption_label.add_theme_color_override("font_color", Color("1a202a") if active else Color("fff6e4"))
		accent.color = BylineUI.RED_BRIGHT if active else BylineUI.GOLD
	)
	card.mouse_exited.connect(func():
		icon.set_ink(icon_color)
		caption_label.add_theme_color_override("font_color", ink_color)
		accent.color = accent_color
	)
	var badge_label_text := badge_text if not badge_text.is_empty() else (str(badge_count) if badge_count > 0 else "")
	if not badge_label_text.is_empty():
		var badge := BylineUI.label(badge_label_text, 12, Color("fff6e4"))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_style := BylineUI.style_box(Color("a04037"), Color("3a1a17"), 1, 9)
		badge_style.content_margin_left = 0
		badge_style.content_margin_right = 0
		badge_style.content_margin_top = 0
		badge_style.content_margin_bottom = 0
		badge.add_theme_stylebox_override("normal", badge_style)
		badge.anchor_left = 1.0
		badge.anchor_top = 0.0
		badge.anchor_right = 1.0
		badge.anchor_bottom = 0.0
		badge.offset_left = -30
		badge.offset_top = 5
		badge.offset_right = -5
		badge.offset_bottom = 25
		card.add_child(badge)
	return card


func _rebuild_action_cards() -> void:
	if action_bar == null or not is_instance_valid(action_bar):
		return
	for child in action_bar.get_children():
		action_bar.remove_child(child)
		child.queue_free()
	action_cards.clear()
	var look := mode == "look"
	var move_open := exit_bar_open and not exit_buttons.is_empty()
	if not npc.is_empty():
		var talk := _make_action_card("talk", "talk", "对话", _on_talk_pressed, look and not move_open)
		talk.tooltip_text = "和%s聊聊" % _npc_name()
		action_bar.add_child(talk)
		action_cards["talk"] = talk
	var remaining := _remaining_interactions().size()
	var lens_caption := "调查" if look else "看人"
	var lens_active := not move_open and ((not look) or npc.is_empty())
	var lens := _make_action_card("lens", "lens", lens_caption, _on_lens_pressed, lens_active, remaining)
	lens.tooltip_text = "查物" if look else "看人"
	action_bar.add_child(lens)
	action_cards["lens"] = lens
	var move_badge := "新" if not pulse_ids.is_empty() and not move_open else ""
	var move := _make_action_card("move", "move", "移动", _on_move_pressed, move_open, 0, move_badge)
	move.tooltip_text = "去别处"
	action_bar.add_child(move)
	action_cards["move"] = move


func _on_talk_pressed() -> void:
	if running or entry_playing or game.dialogue.visible or game.dialogue.active or npc.is_empty():
		return
	if mode != "look":
		mode = "look"
		topic_open = false
		_clear_topics()
		_rebuild_hotspots()
		_rebuild_action_cards()
		_apply_mode_visibility(true)
	_on_npc_clicked()


func _on_move_pressed() -> void:
	if running or entry_playing or game.dialogue.visible or game.dialogue.active:
		return
	_set_exit_bar_open(not exit_bar_open)


func _set_exit_bar_open(open: bool) -> void:
	exit_bar_open = open
	if exit_box != null:
		_rebuild_exits()
	if exit_bar != null and is_instance_valid(exit_bar):
		exit_bar.visible = exit_bar_open and not exit_buttons.is_empty() and not entry_playing
	if exit_bar_open and not pulse_ids.is_empty():
		_flash_pulse_exits()
		pulse_ids.clear()
	_rebuild_action_cards()


func _close_exit_bar() -> void:
	if not exit_bar_open:
		return
	exit_bar_open = false
	if exit_bar != null and is_instance_valid(exit_bar):
		exit_bar.visible = false
	_rebuild_action_cards()


func _build_list_button() -> void:
	list_button = BylineUI.small_button("清单", _open_fallback)
	list_button.anchor_left = 0.025
	list_button.anchor_top = 0.845
	list_button.anchor_right = 0.025
	list_button.anchor_bottom = 0.845
	list_button.offset_left = 0
	list_button.offset_top = -17
	list_button.offset_right = 72
	list_button.offset_bottom = 17
	list_button.visible = false
	add_child(list_button)


func _build_exit_bar() -> void:
	exit_bar = PanelContainer.new()
	var style := BylineUI.style_box(Color("1b222e", 0.86), Color("3c4656"))
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	exit_bar.add_theme_stylebox_override("panel", style)
	exit_bar.anchor_left = 0.10
	exit_bar.anchor_top = 0.715
	exit_bar.anchor_right = 0.95
	exit_bar.anchor_bottom = 0.845
	exit_bar.visible = false
	add_child(exit_bar)
	exit_box = HFlowContainer.new()
	exit_box.add_theme_constant_override("h_separation", 8)
	exit_box.add_theme_constant_override("v_separation", 4)
	exit_bar.add_child(exit_box)


func _dir_arrow(dir: String) -> String:
	match dir:
		"up":
			return "↑"
		"down":
			return "↓"
		"left":
			return "←"
		"right":
			return "→"
	return "·"


func _rebuild_exits() -> void:
	if exit_box == null:
		return
	for child in exit_box.get_children():
		child.queue_free()
	exit_buttons.clear()
	var exits := game.state.scene_exits(scene_id)
	var sorted: Array = []
	for raw_exit in exits:
		if typeof(raw_exit) == TYPE_DICTIONARY:
			sorted.append(raw_exit)
	sorted.sort_custom(func(a, b):
		return str(a.get("dir", "")) < str(b.get("dir", ""))
	)
	for raw_exit in sorted:
		var exit_data: Dictionary = raw_exit
		var to_scene := str(exit_data.get("to", ""))
		if to_scene.is_empty() or not game.state.scene_unlocked(to_scene):
			continue
		var label := "%s %s" % [_dir_arrow(str(exit_data.get("dir", ""))), str(exit_data.get("label", to_scene))]
		var button := BylineUI.small_button(label, func(): _on_exit_pressed(to_scene))
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 32
		button.add_theme_font_size_override("font_size", 14)
		exit_box.add_child(button)
		exit_buttons[to_scene] = button
	exit_bar.visible = exit_bar_open and not exit_buttons.is_empty() and not entry_playing


func _on_exit_pressed(to_scene: String) -> void:
	if running or entry_playing or game.dialogue.visible or game.dialogue.active:
		return
	exit_bar_open = false
	if exit_bar != null and is_instance_valid(exit_bar):
		exit_bar.visible = false
	if fallback_layer != null:
		fallback_layer.visible = false
	game.travel_to(to_scene)


## 有新解锁地点时，在命令栏「移动」上挂「新」标；展开出口栏时再对应出口闪一下。
func pulse_scene(scene_id: String) -> void:
	if not scene_id.is_empty() and not (scene_id in pulse_ids):
		pulse_ids.append(scene_id)
	_rebuild_action_cards()


func _flash_pulse_exits() -> void:
	if pulse_ids.is_empty():
		return
	for raw_id in pulse_ids:
		var button: Button = exit_buttons.get(str(raw_id))
		if button == null or not is_instance_valid(button):
			continue
		var tween := create_tween()
		tween.tween_property(button, "modulate", Color(1.3, 1.18, 0.86, 1.0), 0.15)
		tween.tween_property(button, "modulate", Color(1, 1, 1, 1), 0.15)


## 对话选项：借鉴逆转裁判的「底部叠层选项条 + 指针」，但视觉沿用《署名》的墨底、
## 旧纸色与楷体。选项叠在底部命令栏正上方，随条数向上生长，不再是一整块黑色大面板。
func _build_topic_layer() -> void:
	topic_layer = VBoxContainer.new()
	topic_layer.anchor_left = 0.5
	topic_layer.anchor_top = 1.0
	topic_layer.anchor_right = 0.5
	topic_layer.anchor_bottom = 1.0
	topic_layer.offset_left = -236
	topic_layer.offset_right = 236
	topic_layer.offset_top = -318
	topic_layer.offset_bottom = -106
	topic_layer.alignment = BoxContainer.ALIGNMENT_END
	topic_layer.add_theme_constant_override("separation", 8)
	topic_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topic_layer.visible = false
	add_child(topic_layer)


func _make_topic_option(label_text: String, action: Callable) -> Button:
	var option := Button.new()
	option.text = ""
	option.focus_mode = Control.FOCUS_NONE
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	option.custom_minimum_size = Vector2(0, 46)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var normal := BylineUI.style_box(Color("18202b", 0.97), Color("4a5568"), 1, 2)
	normal.shadow_color = Color(0, 0, 0, 0.4)
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0, 2)
	option.add_theme_stylebox_override("normal", normal)
	var hover := BylineUI.style_box(BylineUI.PAPER, BylineUI.RED_BRIGHT, 2, 2)
	hover.shadow_color = Color(0, 0, 0, 0.4)
	hover.shadow_size = 5
	hover.shadow_offset = Vector2(0, 2)
	option.add_theme_stylebox_override("hover", hover)
	var pressed_style := BylineUI.style_box(Color("cdc7b8"), BylineUI.RED_BRIGHT, 2, 2)
	option.add_theme_stylebox_override("pressed", pressed_style)
	option.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	option.pressed.connect(action)
	var accent := ColorRect.new()
	accent.color = Color("4a5568")
	accent.anchor_left = 0.0
	accent.anchor_top = 0.0
	accent.anchor_right = 0.0
	accent.anchor_bottom = 1.0
	accent.offset_left = 0
	accent.offset_right = 3
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.add_child(accent)
	var row := HBoxContainer.new()
	option.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -14
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pointer := BylineUI.label("▶", 13, BylineUI.GOLD)
	pointer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pointer)
	var caption := BylineUI.title(label_text, 19)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	option.mouse_entered.connect(func():
		pointer.add_theme_color_override("font_color", BylineUI.RED_BRIGHT)
		caption.add_theme_color_override("font_color", Color("1a202a"))
		accent.color = BylineUI.RED_BRIGHT
	)
	option.mouse_exited.connect(func():
		pointer.add_theme_color_override("font_color", BylineUI.GOLD)
		caption.add_theme_color_override("font_color", BylineUI.PAPER)
		accent.color = Color("4a5568")
	)
	return option


func _build_fallback_layer() -> void:
	fallback_layer = Control.new()
	BylineUI.set_full_rect(fallback_layer)
	fallback_layer.visible = false
	fallback_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fallback_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.028, 0.045, 0.45)
	BylineUI.set_full_rect(dim)
	fallback_layer.add_child(dim)
	var panel := BylineUI.panel(Color("18202b", 0.95), Color("3c4656"))
	panel.anchor_left = 0.16
	panel.anchor_top = 0.14
	panel.anchor_right = 0.62
	panel.anchor_bottom = 0.88
	fallback_layer.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	header.add_child(BylineUI.label("这 处 可 查", 15, BylineUI.GOLD))
	header.add_child(BylineUI.spacer())
	header.add_child(BylineUI.small_button("收起", _close_fallback))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	fallback_box = VBoxContainer.new()
	fallback_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fallback_box.add_theme_constant_override("separation", 6)
	scroll.add_child(fallback_box)


func _remaining_interactions() -> Array:
	var result: Array = []
	for raw in scene_data.get("interactions", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var action: Dictionary = raw
		if game.state.action_is_done(action):
			continue
		if not game.state.requirements_met(action.get("requires", {})):
			continue
		result.append(action)
	return result


func _available_topics(entry: Dictionary) -> Array:
	var result: Array = []
	var allowed: Array = entry.get("topics", [])
	var npc_id := str(entry.get("char", ""))
	for raw in scene_data.get("topics", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var topic: Dictionary = raw
		if str(topic.get("npc", "")) != npc_id:
			continue
		if not allowed.is_empty() and not (str(topic.get("id", "")) in allowed):
			continue
		if game.state.action_is_done(topic):
			continue
		if not game.state.requirements_met(topic.get("requires", {})):
			continue
		result.append(topic)
	return result


func _refresh_scene() -> void:
	_update_story_button()
	if not entry_playing:
		_rebuild_hotspots()
		_rebuild_action_cards()
		if portrait_rect != null and is_instance_valid(portrait_rect):
			portrait_rect.texture = _portrait_texture()
			_fit_portrait_rect()
		_rebuild_exits()
		_flash_pulse_exits()
	_apply_mode_visibility(false)
	if reveal_pending and not entry_playing:
		reveal_pending = false
		_flash_first_reveal()


func _rebuild_hotspots() -> void:
	if hotspot_layer == null:
		return
	for child in hotspot_layer.get_children():
		child.queue_free()
	for raw in _remaining_interactions():
		var action: Dictionary = raw
		var dot := BylineUI.hotspot_dot(str(action.get("label", "调查")), func(): _start_action(action))
		dot.anchor_left = clampf(float(action.get("x", 0.34)), 0.06, 0.66)
		dot.anchor_right = dot.anchor_left
		dot.anchor_top = clampf(float(action.get("y", 0.50)), 0.20, 0.84)
		dot.anchor_bottom = dot.anchor_top
		dot.offset_left = -28
		dot.offset_right = 28
		dot.offset_top = -28
		dot.offset_bottom = 28
		hotspot_layer.add_child(dot)


func _apply_mode_visibility(animate: bool = true) -> void:
	var look := mode == "look"
	if portrait_layer != null and is_instance_valid(portrait_layer):
		portrait_layer.visible = true
		if animate and portrait_layer.is_inside_tree():
			var tween := create_tween()
			tween.tween_property(portrait_layer, "modulate:a", 1.0 if look else 0.0, 0.2)
		else:
			portrait_layer.modulate.a = 1.0 if look else 0.0
	if portrait_button != null and is_instance_valid(portrait_button):
		portrait_button.mouse_filter = Control.MOUSE_FILTER_STOP if look else Control.MOUSE_FILTER_IGNORE
	if hotspot_layer != null and is_instance_valid(hotspot_layer):
		for child in hotspot_layer.get_children():
			var dot: Control = child
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE if look else Control.MOUSE_FILTER_STOP
			if animate and dot.is_inside_tree():
				var tween := create_tween()
				tween.tween_property(dot, "modulate:a", 0.12 if look else 1.0, 0.2)
			else:
				dot.modulate.a = 0.12 if look else 1.0
	if list_button != null and is_instance_valid(list_button):
		list_button.visible = not look and not running
	if topic_layer != null and is_instance_valid(topic_layer):
		topic_layer.visible = topic_open and look


func _flash_first_reveal() -> void:
	if flash_tween != null and flash_tween.is_valid():
		flash_tween.kill()
	if hotspot_layer != null:
		# Briefly brighten every dot so the player learns "this place is clickable".
		for child in hotspot_layer.get_children():
			var dot: Control = child
			dot.modulate.a = 0.80 if mode == "evidence" else 0.65
	flash_tween = create_tween()
	flash_tween.set_parallel(true)
	if portrait_layer != null:
		portrait_layer.modulate.a = 0.35
		flash_tween.tween_property(portrait_layer, "modulate:a", 1.0, 0.6)
	if hotspot_layer != null:
		for child in hotspot_layer.get_children():
			var dot: Control = child
			var target := 1.0 if mode == "evidence" else 0.12
			flash_tween.tween_property(dot, "modulate:a", target, 0.6)


func _on_lens_pressed() -> void:
	if running or entry_playing or game.dialogue.visible:
		return
	_close_fallback()
	_close_exit_bar()
	if mode == "look":
		mode = "evidence"
		topic_open = false
		_clear_topics()
		_rebuild_hotspots()
	else:
		mode = "look"
		_rebuild_hotspots()
	_rebuild_action_cards()
	_apply_mode_visibility(true)


func _on_npc_clicked() -> void:
	if running or entry_playing or game.dialogue.visible or mode != "look" or npc.is_empty():
		return
	_close_exit_bar()
	if topic_open:
		topic_open = false
		_clear_topics()
		_apply_mode_visibility(false)
		return
	var topics := _available_topics(npc)
	topic_open = true
	var expression := _npc_expression(npc)
	if topics.is_empty():
		var done_text := str(npc.get("done", ""))
		if done_text.is_empty():
			_show_topics()
			return
		running = true
		game.play_lines([{"speaker": str(npc.get("char", "")), "text": done_text, "expression": expression}], func():
			running = false
			topic_open = false
			_clear_topics()
			_apply_mode_visibility(false)
		)
		return
	var greeting := str(npc.get("greeting", ""))
	if greeting.is_empty():
		_show_topics()
		return
	running = true
	game.play_lines([{"speaker": str(npc.get("char", "")), "text": greeting, "expression": expression}], func():
		running = false
		_show_topics()
	)


func _show_topics() -> void:
	if topic_layer == null:
		return
	_clear_topics()
	if npc.is_empty():
		return
	var topics := _available_topics(npc)
	if topics.is_empty():
		topic_open = false
		_apply_mode_visibility(false)
		return
	topic_open = true
	var shown := 0
	for raw in topics:
		if shown >= 3:
			break
		var topic: Dictionary = raw
		topic_layer.add_child(_make_topic_option(str(topic.get("label", "问问")), func(): _start_topic(topic)))
		shown += 1
	topic_layer.visible = true
	if topic_layer.is_inside_tree():
		if topic_tween != null and topic_tween.is_valid():
			topic_tween.kill()
		topic_layer.modulate.a = 0.0
		topic_tween = create_tween()
		topic_tween.tween_property(topic_layer, "modulate:a", 1.0, 0.12)


func _clear_topics() -> void:
	if topic_layer == null:
		return
	if topic_tween != null and topic_tween.is_valid():
		topic_tween.kill()
	for child in topic_layer.get_children():
		topic_layer.remove_child(child)
		child.queue_free()
	topic_layer.modulate.a = 1.0
	topic_layer.visible = false


func _start_topic(topic: Dictionary) -> void:
	if running or entry_playing or game.dialogue.visible:
		return
	var requirements: Dictionary = topic.get("requires", {})
	if not game.state.requirements_met(requirements):
		game.toast(game.state.requirement_hint(requirements), Color("e0a887"))
		return
	if game.state.action_is_done(topic):
		return
	running = true
	topic_open = false
	_clear_topics()
	game.play_lines(topic.get("lines", []), func(): _on_topic_finished(topic))


func _on_topic_finished(topic: Dictionary) -> void:
	var flag := str(topic.get("flag", ""))
	if not flag.is_empty():
		game.state.set_flag(flag)
	var newly := game.state.grant_all(topic.get("grants", []))
	for clue_id in newly:
		game._on_clue_granted(str(clue_id))
	running = false
	game.state.save_game()
	_refresh_scene()
	var npc_done := not npc.is_empty() and _available_topics(npc).is_empty()
	var done_text := str(npc.get("done", "")) if not npc.is_empty() else ""
	if npc_done and not done_text.is_empty():
		running = true
		game.play_lines([{"speaker": str(npc.get("char", "")), "text": done_text, "expression": _npc_expression(npc)}], func():
			running = false
		)


func _start_action(action: Dictionary) -> void:
	if running or entry_playing or game.dialogue.visible:
		return
	_close_exit_bar()
	var requirements: Dictionary = action.get("requires", {})
	if not game.state.requirements_met(requirements):
		game.toast(game.state.requirement_hint(requirements), Color("e0a887"))
		return
	if game.state.action_is_done(action):
		return
	running = true
	_close_fallback()
	var lines: Array = action.get("lines", [])
	if lines.is_empty():
		lines = [{"speaker": "", "text": str(action.get("empty_text", "没有更多发现。"))}]
	game.play_lines(lines, func(): _on_action_finished(action))


func _on_action_finished(action: Dictionary) -> void:
	var flag := str(action.get("flag", ""))
	if not flag.is_empty():
		game.state.set_flag(flag)
	var newly := game.state.grant_all(action.get("grants", []))
	for clue_id in newly:
		game._on_clue_granted(str(clue_id))
	running = false
	game.state.save_game()
	_refresh_scene()


func _on_entry_finished() -> void:
	entry_playing = false
	game.state.set_flag("visited_" + scene_id)
	game.state.save_game()
	if scene_id == "S01":
		game.travel_to("S03")
		return
	_refresh_scene()


func _open_fallback() -> void:
	if running or entry_playing or game.dialogue.visible:
		return
	_close_exit_bar()
	if fallback_box == null:
		return
	for child in fallback_box.get_children():
		child.queue_free()
	var added := 0
	for raw in scene_data.get("interactions", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var action: Dictionary = raw
		var done := game.state.action_is_done(action)
		if not done and not game.state.requirements_met(action.get("requires", {})):
			continue
		var button := BylineUI.small_button(
			("✓ " if done else "◯ ") + str(action.get("label", "调查")),
			func(): _start_action(action)
		)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = done
		fallback_box.add_child(button)
		added += 1
	if not npc.is_empty():
		for raw in _available_topics(npc):
			var topic: Dictionary = raw
			var button := BylineUI.small_button("对话 · " + str(topic.get("label", "问问")), func(): _start_topic(topic))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fallback_box.add_child(button)
			added += 1
	if added == 0:
		fallback_box.add_child(BylineUI.label("这处已经看完了。", 15, BylineUI.PAPER_DIM))
	else:
		fallback_box.add_child(BylineUI.label("漏掉的可点这里。", 13, BylineUI.PAPER_DIM))
	fallback_layer.visible = true


func _close_fallback() -> void:
	if fallback_layer != null and is_instance_valid(fallback_layer):
		fallback_layer.visible = false


## 自绘线描图标（对话气泡 / 放大镜 / 行进箭头），跟场景手绘墨线同色系，
## 不再借彩色 emoji 表现操作。
class ActionIcon extends Control:
	var kind := "talk"
	var ink := Color("c9a978")

	func setup(icon_kind: String, color: Color) -> void:
		kind = icon_kind
		ink = color
		custom_minimum_size = Vector2(26, 26)
		size = Vector2(26, 26)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func set_ink(color: Color) -> void:
		if color == ink:
			return
		ink = color
		queue_redraw()

	func _p(x: float, y: float, s: float) -> Vector2:
		return Vector2(x * s, y * s)

	func _draw() -> void:
		var s := minf(size.x, size.y) / 26.0
		match kind:
			"talk":
				# 方形对话气泡 + 小尾巴 + 三点
				var bubble := PackedVector2Array([
					_p(4, 5, s), _p(22, 5, s), _p(22, 17, s), _p(13, 17, s),
					_p(9, 22, s), _p(9, 17, s), _p(4, 17, s), _p(4, 5, s),
				])
				draw_polyline(bubble, ink, 2.0 * s, true)
				for x in [9.0, 13.0, 17.0]:
					draw_circle(_p(x, 11, s), 1.5 * s, ink)
			"lens":
				draw_arc(_p(11, 11, s), 6.5 * s, 0.0, TAU, 28, ink, 2.2 * s, true)
				draw_line(_p(16.5, 16.5, s), _p(23.5, 23.5, s), ink, 2.8 * s, true)
				draw_arc(_p(11, 11, s), 3.2 * s, 3.6, 4.9, 10, ink, 1.2 * s, true)
			"move":
				draw_line(_p(4, 13, s), _p(21.5, 13, s), ink, 2.4 * s, true)
				draw_polyline(PackedVector2Array([_p(14.5, 6, s), _p(21.5, 13, s), _p(14.5, 20, s)]), ink, 2.4 * s, true)
