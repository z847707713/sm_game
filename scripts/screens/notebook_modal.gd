extends Control

var game: BylineMain
var initial_tab := "clues"
var tab := "clues"
var selected_clue := ""
var combo_first := ""
var combo_second := ""
var feedback := ""
var feedback_color := BylineUI.PAPER
var list_box: VBoxContainer
var detail_box: VBoxContainer


func _ready() -> void:
	tab = initial_tab
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	add_child(center)
	var panel := BylineUI.panel(Color("1c1712", 0.99), Color("806849"))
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
	header.add_child(BylineUI.small_button("线索档案", func(): _switch_tab("clues"), tab == "clues"))
	header.add_child(BylineUI.small_button("推理板", func(): _switch_tab("deductions"), tab == "deductions"))
	header.add_child(BylineUI.small_button("关闭 Esc", game.close_modal))
	var counts := "线索 %d / 25    推论 %d / 8" % [game.state.clues.size(), game.state.deductions.size()]
	vbox.add_child(BylineUI.label(counts, 14, BylineUI.PAPER_DIM))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vbox.add_child(body)

	var left := BylineUI.panel(Color("251f19"), Color("4d4032"))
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

	var right := BylineUI.panel(Color("211b16"), Color("4d4032"))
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


func _switch_tab(new_tab: String) -> void:
	tab = new_tab
	selected_clue = ""
	combo_first = ""
	combo_second = ""
	feedback = ""
	game.close_modal()
	game.open_notebook(tab)


func _refresh() -> void:
	for child in list_box.get_children():
		child.queue_free()
	for child in detail_box.get_children():
		child.queue_free()
	if tab == "clues":
		_build_clues()
	else:
		_build_deductions()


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
			list_box.add_child(button)
		if not any:
			list_box.add_child(BylineUI.label("尚未获得", 14, Color("756b5e")))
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
		var image := TextureRect.new()
		image.texture = texture
		image.custom_minimum_size = Vector2(0, 250)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		detail_box.add_child(image)
	else:
		detail_box.add_child(_paper_placeholder(clue.get("id", ""), clue.get("name", ""), 210))
	detail_box.add_child(BylineUI.wrapped(str(clue.get("desc", "")), 19))
	detail_box.add_child(BylineUI.wrapped(str(clue.get("detail", clue.get("desc", ""))), 16, BylineUI.PAPER_DIM))
	if clue.get("red_herring", false):
		detail_box.add_child(BylineUI.label("陈叔：记上吧，别急着下结论，也别急着否定。", 15, BylineUI.GOLD))


func _select_clue(clue_id: String) -> void:
	selected_clue = clue_id
	_refresh()


func _build_deductions() -> void:
	detail_box.add_child(BylineUI.title("两条线拧到一起，才叫证据", 24))
	detail_box.add_child(BylineUI.wrapped("依次选择两条已获得的线索，再点击“组合”。顺序不影响结果；搭不上的线不会被强行解释。", 15, BylineUI.PAPER_DIM))
	var selection := HBoxContainer.new()
	selection.add_theme_constant_override("separation", 8)
	detail_box.add_child(selection)
	selection.add_child(BylineUI.label("A：%s" % _clue_name(combo_first), 15, BylineUI.GOLD))
	selection.add_child(BylineUI.label("B：%s" % _clue_name(combo_second), 15, BylineUI.GOLD))
	var combine := BylineUI.button("组合这两条线索", _combine, true)
	combine.disabled = combo_first.is_empty() or combo_second.is_empty() or combo_first == combo_second
	detail_box.add_child(combine)
	if not feedback.is_empty():
		detail_box.add_child(BylineUI.wrapped(feedback, 17, feedback_color))
	if not game.state.gate_ready():
		var missing := game.state.missing_gate()
		detail_box.add_child(BylineUI.label("对质门控：关键推论还差 %d 条" % missing.size(), 15, BylineUI.RED_BRIGHT))
		var hint_button := BylineUI.small_button("请陈叔给一个方向", _show_gate_hint)
		detail_box.add_child(hint_button)
	else:
		detail_box.add_child(BylineUI.label("四条关键推论已成立，可以去小饭馆。", 16, BylineUI.GREEN))
	detail_box.add_child(HSeparator.new())
	detail_box.add_child(BylineUI.label("已成立的推论", 17, BylineUI.GOLD))
	if game.state.deductions.is_empty():
		detail_box.add_child(BylineUI.label("还没有组合成功的推论。", 15, BylineUI.PAPER_DIM))
	for deduction_id in game.state.deductions:
		var deduction := game.state.deduction_def(deduction_id)
		var title_text := str(deduction.get("result", deduction_id))
		if deduction.get("false_deduction", false):
			title_text += "（此路不通）"
		detail_box.add_child(BylineUI.wrapped("◆ " + title_text, 17, BylineUI.PAPER))
		detail_box.add_child(BylineUI.wrapped(str(deduction.get("desc", "")), 14, BylineUI.PAPER_DIM))

	for clue in game.state.data.get("clues", []):
		if not game.state.has_clue(clue["id"]):
			continue
		var clue_id := str(clue["id"])
		var is_selected := clue_id in [combo_first, combo_second]
		var text := "%s  %s" % [clue_id, clue["name"]]
		if is_selected:
			text = "✓ " + text
		var button := BylineUI.small_button(text, func(): _toggle_combo_clue(clue_id), is_selected)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list_box.add_child(button)


func _toggle_combo_clue(clue_id: String) -> void:
	if clue_id == combo_first:
		combo_first = ""
	elif clue_id == combo_second:
		combo_second = ""
	elif combo_first.is_empty():
		combo_first = clue_id
	elif combo_second.is_empty():
		combo_second = clue_id
	else:
		combo_first = combo_second
		combo_second = clue_id
	feedback = ""
	_refresh()


func _combine() -> void:
	if combo_first.is_empty() or combo_second.is_empty():
		return
	var result := game.state.combine_clues(combo_first, combo_second)
	if result.is_empty():
		feedback = "这条线搭不上。单条可疑线索撑不起一个推论；换两个细节试试。"
		feedback_color = BylineUI.PAPER_DIM
	else:
		feedback = "%s\n%s" % [result.get("result", ""), result.get("desc", "")]
		feedback_color = BylineUI.GREEN if not result.get("false_deduction", false) else Color("d6a071")
		game.toast("推论成立 · %s" % result.get("result", ""), feedback_color)
		game.state.save_game()
	_refresh()


func _show_gate_hint() -> void:
	var missing := game.state.missing_gate()
	if missing.is_empty():
		feedback = "证据链已经齐了，去小饭馆吧。"
		feedback_color = BylineUI.GREEN
	else:
		var deduction_id := str(missing[0])
		var gate_hints: Dictionary = game.state.data.get("gate", {}).get("hints", {})
		feedback = "陈叔：%s" % gate_hints.get(deduction_id, "再看看已有的物证和证词，哪两条能互相印证？")
		feedback_color = BylineUI.GOLD
		game.state.hints_used += 1
	game.state.save_game()
	_refresh()


func _clue_name(clue_id: String) -> String:
	if clue_id.is_empty():
		return "未选择"
	return "%s %s" % [clue_id, game.state.clue_def(clue_id).get("name", "")]


func _paper_placeholder(code: String, name: String, height: float) -> Control:
	var panel := BylineUI.panel(Color("c8b184"), Color("806a49"))
	panel.custom_minimum_size = Vector2(0, height)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	var code_label := BylineUI.label(code, 42, Color("5d3028"))
	code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(code_label)
	var name_label := BylineUI.label(name, 18, Color("3d3025"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)
	return panel
