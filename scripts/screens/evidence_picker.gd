extends Control

var game: BylineMain
var use_deductions := false
var correct_ids: Array = []
var selected_callback: Callable
var cancel_callback: Callable
var handled := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	add_child(center)
	var panel := BylineUI.panel(Color("1d1813", 0.99), Color("806849"))
	panel.custom_minimum_size = Vector2(1040, 620)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var title := "选择推论卡" if use_deductions else "选择证据"
	vbox.add_child(BylineUI.title(title, 28))
	vbox.add_child(BylineUI.wrapped(
		"选一条最能回应钱进说法的材料。出示后不能收回；选错会降低信心，但不会结束对质。",
		15,
		BylineUI.PAPER_DIM
	))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var entries: Array = []
	if use_deductions:
		for deduction_id in game.state.deductions:
			var deduction := game.state.deduction_def(deduction_id)
			entries.append({
				"id": deduction_id,
				"title": str(deduction.get("result", deduction_id)),
				"desc": str(deduction.get("desc", "")),
			})
	else:
		for clue in game.state.data.get("clues", []):
			if game.state.has_clue(clue["id"]):
				entries.append({
					"id": clue["id"],
					"title": "%s · %s" % [clue["id"], clue["name"]],
					"desc": str(clue.get("desc", "")),
				})
	if entries.is_empty():
		vbox.add_child(BylineUI.label("没有可用材料。", 17, BylineUI.RED_BRIGHT))
	for entry in entries:
		var button := BylineUI.button("", func(): _select(str(entry["id"])))
		button.custom_minimum_size = Vector2(300, 104)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var button_vbox := VBoxContainer.new()
		button_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(button_vbox)
		button_vbox.add_child(BylineUI.label(entry["title"], 17, BylineUI.PAPER))
		var desc := BylineUI.wrapped(entry["desc"], 13, BylineUI.PAPER_DIM)
		desc.max_lines_visible = 3
		button_vbox.add_child(desc)
		grid.add_child(button)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(bottom)
	bottom.add_child(BylineUI.small_button("收起材料", _cancel))


func _select(entry_id: String) -> void:
	if handled:
		return
	handled = true
	game.close_modal()
	if selected_callback.is_valid():
		selected_callback.call(entry_id)


func _cancel() -> void:
	if handled:
		return
	handled = true
	game.close_modal()
	if cancel_callback.is_valid():
		cancel_callback.call()
