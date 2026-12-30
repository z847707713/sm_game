extends Control

## 采访本：线索档案。直接展示已收录的物证、证词和档案；线索指向的
## 地点在这里提示，但仍需相关角色对话确认后才会出现在地图与出口栏。

const NoticeCard := preload("res://scripts/notice_card.gd")

var game: BylineMain
var selected_clue := ""
var counts_label: Label
var list_box: VBoxContainer
var detail_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	add_child(center)
	var panel := BylineUI.panel(Color("1b222e", 0.99), Color("4a5568"))
	panel.anchor_left = 0.045
	panel.anchor_right = 0.955
	panel.anchor_top = 0.065
	panel.anchor_bottom = 0.935
	panel.custom_minimum_size = Vector2(1080, 610)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	header.add_child(BylineUI.title("采访本", 28))
	header.add_child(BylineUI.spacer())
	header.add_child(BylineUI.label("线索档案", 15, BylineUI.GOLD))
	header.add_child(BylineUI.small_button("关闭 Esc", game.close_modal))
	counts_label = BylineUI.label("", 14, BylineUI.PAPER_DIM)
	vbox.add_child(counts_label)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vbox.add_child(body)

	var left := BylineUI.panel(Color("222b39"), Color("3a4454"))
	left.custom_minimum_size.x = 420
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var left_vbox := VBoxContainer.new()
	left.add_child(left_vbox)
	left_vbox.add_child(BylineUI.label("已收录内容", 15, BylineUI.GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)

	var right := BylineUI.panel(Color("1e2633"), Color("3a4454"))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(right_scroll)
	detail_box = VBoxContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_constant_override("separation", 10)
	right_scroll.add_child(detail_box)
	_refresh()


func _refresh() -> void:
	if counts_label != null and is_instance_valid(counts_label):
		var total_clues: int = game.state.data.get("clues", []).size()
		counts_label.text = "线索 %d / %d" % [game.state.clues.size(), total_clues]
	for child in list_box.get_children():
		child.queue_free()
	for child in detail_box.get_children():
		child.queue_free()
	_build_clues()


func _build_clues() -> void:
	var groups := [
		["evidence", "物证 E"],
		["testimony", "证词 T"],
		["document", "档案 D"],
	]
	for group in groups:
		list_box.add_child(BylineUI.label(group[1], 13, BylineUI.GOLD))
		var any := false
		for clue in game.state.data.get("clues", []):
			if clue.get("type", "") != group[0] or not game.state.has_clue(clue["id"]):
				continue
			any = true
			var button := BylineUI.small_button("%s  %s" % [clue["id"], clue["name"]], func(): _select_clue(clue["id"]))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.clip_text = true
			list_box.add_child(button)
		if not any:
			list_box.add_child(BylineUI.label("尚未获得", 14, Color("6f7888")))
	if selected_clue.is_empty() and not game.state.clues.is_empty():
		selected_clue = game.state.clues.keys()[0]
	if selected_clue.is_empty():
		detail_box.add_child(BylineUI.title("还没有线索", 25))
		detail_box.add_child(BylineUI.wrapped("去现场勘查、和居民交谈。新获得的物证、证词和档案会保存在这里。", 17, BylineUI.PAPER_DIM))
		return
	var clue := game.state.clue_def(selected_clue)
	detail_box.add_child(BylineUI.title("%s · %s" % [clue.get("id"), clue.get("name")], 25))
	var texture := BylineArt.clue(selected_clue, str(clue.get("art", "")))
	if texture:
		detail_box.add_child(_card_image(texture, 230))
	else:
		detail_box.add_child(_paper_placeholder(clue.get("id", ""), clue.get("name", ""), 190))
	detail_box.add_child(BylineUI.wrapped(str(clue.get("desc", "")), 19))
	detail_box.add_child(BylineUI.wrapped(str(clue.get("detail", clue.get("desc", ""))), 16, BylineUI.PAPER_DIM))
	_append_destinations(selected_clue)
	if clue.get("red_herring", false):
		detail_box.add_child(BylineUI.label("存疑线索 · 陈叔：记上吧，别急着下结论，也别急着否定。", 15, BylineUI.GOLD))


func _append_destinations(clue_id: String) -> void:
	for raw_scene_id in game.state.clue_destinations(clue_id):
		var scene_id := str(raw_scene_id)
		var scene := game.state.scene_def(scene_id)
		var title := str(scene.get("title", scene_id))
		var confirmed := game.state.scene_unlocked(scene_id)
		var card := NoticeCard.make(
			NoticeCard.KIND_UNLOCKED if confirmed else NoticeCard.KIND_DESTINATION,
			"已 确 认 · 随 时 能 去" if confirmed else "线 索 指 向",
			[title],
			"已经和知情人确认过，打开「移动」或地图就能过去" if confirmed else "找相关的人问问，确认后就能去"
		)
		card.custom_minimum_size.x = 0
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_box.add_child(card)


func _select_clue(clue_id: String) -> void:
	selected_clue = clue_id
	_refresh()


func _card_image(texture: Texture2D, height: float) -> Control:
	var frame := PanelContainer.new()
	var style := BylineUI.style_box(Color("131822"), Color("4a5568"), 1, 4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	frame.add_theme_stylebox_override("panel", style)
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = Vector2(0, height)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(image)
	return frame


func _paper_placeholder(code: String, name: String, height: float) -> Control:
	var panel := BylineUI.panel(Color("d6d0c2"), Color("4a5568"))
	panel.custom_minimum_size = Vector2(0, height)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	var code_label := BylineUI.label(code, 42, BylineUI.RED)
	code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(code_label)
	var name_label := BylineUI.label(name, 18, Color("1f2632"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)
	return panel
