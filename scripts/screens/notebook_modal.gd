extends Control

var game: BylineMain
var initial_tab := "clues"
var tab := "clues"
var selected_clue := ""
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
	detail_box.add_child(BylineUI.title("线索到手，自动连线", 24))
	detail_box.add_child(BylineUI.wrapped("两条相关的线索同时到手，推论就会自动成立；同一条线索可以参与多个推论。你要判断的是——哪条推论真的撑得住指控。", 15, BylineUI.PAPER_DIM))
	if not game.state.gate_ready():
		var missing := game.state.missing_gate()
		detail_box.add_child(BylineUI.label("对质门控：关键推论还差 %d 条" % missing.size(), 15, BylineUI.RED_BRIGHT))
		detail_box.add_child(BylineUI.small_button("请陈叔给一个方向", _show_gate_hint))
	else:
		detail_box.add_child(BylineUI.label("四条关键推论已成立，可以去小饭馆。", 16, BylineUI.GREEN))
	if not feedback.is_empty():
		detail_box.add_child(BylineUI.wrapped(feedback, 17, feedback_color))
	detail_box.add_child(HSeparator.new())
	var all_deductions: Array = game.state.data.get("deductions", [])
	var established := 0
	for deduction in all_deductions:
		if not game.state.has_deduction(str(deduction.get("id", ""))):
			continue
		established += 1
		detail_box.add_child(BylineUI.wrapped("◆ " + str(deduction.get("result", deduction.get("id", ""))), 17, BylineUI.PAPER))
		detail_box.add_child(BylineUI.wrapped(str(deduction.get("desc", "")), 14, BylineUI.PAPER_DIM))
	if established == 0:
		detail_box.add_child(BylineUI.label("还没有成立的推论。", 15, BylineUI.PAPER_DIM))

	list_box.add_child(BylineUI.label("推论清单", 13, BylineUI.GOLD))
	for deduction in all_deductions:
		var deduction_id := str(deduction.get("id", ""))
		var done := game.state.has_deduction(deduction_id)
		var text := "%s  %s" % [deduction_id, "已成立" if done else "待补线索"]
		list_box.add_child(BylineUI.label(text, 14, BylineUI.GREEN if done else Color("756b5e")))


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
