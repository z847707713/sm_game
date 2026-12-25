extends Control

## 对质时出示材料的弹窗。标题固定为「出示什么」，把已获得的线索和已经
## 成立的推论卡一起列出来；选中的材料会带着目标证词句回传给对质界面。

var game: BylineMain
var use_deductions := false
var correct_ids: Array = []
var target_sentence := ""
var selected_callback: Callable
var cancel_callback: Callable
var handled := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	add_child(center)
	var panel := BylineUI.panel(Color("1b222e", 0.99), Color("4a5568"))
	panel.custom_minimum_size = Vector2(1040, 620)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.title("出示什么", 28))
	vbox.add_child(BylineUI.wrapped(
		"选一条材料，撞向选中的那句证词。出示后不能收回；选错会降低信心，但不会结束对质。",
		15,
		BylineUI.PAPER_DIM
	))
	if not target_sentence.is_empty():
		vbox.add_child(BylineUI.label("目标证词：%s" % _sentence_title(target_sentence), 14, BylineUI.GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)

	var clue_entries: Array = []
	for clue in game.state.data.get("clues", []):
		if game.state.has_clue(clue["id"]):
			clue_entries.append({
				"id": clue["id"],
				"kind": "clue",
				"art": str(clue.get("art", "")),
				"title": str(clue.get("name", clue["id"])),
				"desc": str(clue.get("desc", "")),
			})
	var deduction_entries: Array = []
	for deduction in game.state.data.get("deductions", []):
		var deduction_id := str(deduction.get("id", ""))
		if game.state.has_deduction(deduction_id):
			deduction_entries.append({
				"id": deduction_id,
				"kind": "deduction",
				"art": str(deduction.get("art", "")),
				"title": "推论卡 · %s" % str(deduction.get("result", deduction_id)),
				"desc": str(deduction.get("desc", "")),
			})
	if not deduction_entries.is_empty():
		content.add_child(BylineUI.label("已成立的推论", 14, BylineUI.GOLD))
		content.add_child(_build_grid(deduction_entries))
	content.add_child(BylineUI.label("已得到的线索", 14, BylineUI.GOLD))
	if clue_entries.is_empty() and deduction_entries.is_empty():
		content.add_child(BylineUI.label("没有可用材料。", 17, BylineUI.RED_BRIGHT))
	elif not clue_entries.is_empty():
		content.add_child(_build_grid(clue_entries))
	else:
		content.add_child(BylineUI.label("手里还没有可以出示的线索。", 15, BylineUI.PAPER_DIM))
	if use_deductions and deduction_entries.is_empty() and not clue_entries.is_empty():
		content.add_child(BylineUI.label("还没有成立的推论卡，先用心里的线索。", 13, BylineUI.PAPER_DIM))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(bottom)
	bottom.add_child(BylineUI.small_button("收起材料", _cancel))


func _build_grid(entries: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for entry in entries:
		var button := BylineUI.button("", func(): _select(str(entry["id"])))
		button.custom_minimum_size = Vector2(300, 104)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		row.offset_top = 8
		row.offset_bottom = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var texture := _entry_texture(entry)
		if texture:
			var frame := PanelContainer.new()
			var frame_style := BylineUI.style_box(Color("131822"), Color("3c4656"), 1, 3)
			frame_style.content_margin_left = 3
			frame_style.content_margin_right = 3
			frame_style.content_margin_top = 3
			frame_style.content_margin_bottom = 3
			frame.add_theme_stylebox_override("panel", frame_style)
			frame.custom_minimum_size = Vector2(78, 78)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var thumb := TextureRect.new()
			thumb.texture = texture
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(thumb)
			row.add_child(frame)
		var button_vbox := VBoxContainer.new()
		button_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button_vbox.add_theme_constant_override("separation", 4)
		row.add_child(button_vbox)
		var title_label := BylineUI.label(str(entry["title"]), 16, BylineUI.PAPER)
		title_label.clip_text = true
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button_vbox.add_child(title_label)
		var desc := BylineUI.wrapped(str(entry["desc"]), 13, BylineUI.PAPER_DIM)
		desc.max_lines_visible = 3
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button_vbox.add_child(desc)
		grid.add_child(button)
	return grid


func _entry_texture(entry: Dictionary) -> Texture2D:
	var entry_id := str(entry.get("id", ""))
	var art := str(entry.get("art", ""))
	if str(entry.get("kind", "clue")) == "deduction":
		return BylineArt.deduction(entry_id, art)
	return BylineArt.clue(entry_id, art)


## 把证词句编号换成看得懂的提示，避免把 s1/s2 这类内部编号直接甩给玩家。
func _sentence_title(sentence_id: String) -> String:
	match sentence_id:
		"":
			return "未选择"
	return "第 %s 句" % sentence_id.trim_prefix("s")


func _select(entry_id: String) -> void:
	if handled:
		return
	handled = true
	game.close_modal()
	if selected_callback.is_valid():
		selected_callback.call(entry_id, target_sentence)


func _cancel() -> void:
	if handled:
		return
	handled = true
	game.close_modal()
	if cancel_callback.is_valid():
		cancel_callback.call()
