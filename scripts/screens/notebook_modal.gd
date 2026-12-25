extends Control

## 采访本：线索档案 + 推理板。
## 改造 B：推论不会自动成立。两条输入线索到手后进入「待判断」，玩家在三选一里
## 说出自己的判断；选错不扣信心、不重来，但会记进页边的 wrong_notes，并留到
## 对质时被钱进引用。红鲱鱼推论（DED07 / DED08）只有「存疑」，等条件满足后由
## 玩家亲手划掉。

var game: BylineMain
var initial_tab := "clues"
var tab := "clues"
var selected_clue := ""
var selected_deduction := ""
var feedback := ""
var feedback_color := BylineUI.PAPER
var counts_label: Label
var list_box: VBoxContainer
var detail_box: VBoxContainer


func _ready() -> void:
	tab = initial_tab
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
	header.add_child(BylineUI.small_button("线索档案", func(): _switch_tab("clues"), tab == "clues"))
	header.add_child(BylineUI.small_button("推理板", func(): _switch_tab("deductions"), tab == "deductions"))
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


func _switch_tab(new_tab: String) -> void:
	tab = new_tab
	selected_clue = ""
	selected_deduction = ""
	feedback = ""
	_refresh()


func _refresh() -> void:
	if counts_label != null and is_instance_valid(counts_label):
		var total_clues: int = game.state.data.get("clues", []).size()
		var total_deductions: int = game.state.data.get("deductions", []).size()
		counts_label.text = "线索 %d / %d    推论 %d / %d" % [
			game.state.clues.size(),
			total_clues,
			game.state.deductions.size(),
			total_deductions,
		]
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
			button.clip_text = true
			list_box.add_child(button)
		if not any:
			list_box.add_child(BylineUI.label("尚未获得", 14, Color("6f7888")))
	if selected_clue.is_empty() and not game.state.clues.is_empty():
		selected_clue = game.state.clues.keys()[0]
	if selected_clue.is_empty():
		detail_box.add_child(BylineUI.title("还没有线索", 25))
		detail_box.add_child(BylineUI.wrapped("去现场勘查、和居民交谈。新获得的物证、证词和档案会保存在这里。", 17, BylineUI.PAPER_DIM))
		_append_wrong_notes()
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
	if clue.get("red_herring", false):
		detail_box.add_child(BylineUI.label("陈叔：记上吧，别急着下结论，也别急着否定。", 15, BylineUI.GOLD))
	_append_wrong_notes()


func _select_clue(clue_id: String) -> void:
	selected_clue = clue_id
	_refresh()


func _deduction_sort_key(deduction_id: String) -> int:
	match game.state.deduction_state(deduction_id):
		"pending":
			return 0
		"doubt":
			return 1
		"established":
			return 2
		"crossed":
			return 3
	return 4


func _ensure_selected_deduction() -> void:
	if not selected_deduction.is_empty():
		return
	var deductions: Array = game.state.data.get("deductions", [])
	if deductions.is_empty():
		return
	var best_id := str(deductions[0].get("id", ""))
	var best_key := 99
	for deduction in deductions:
		var deduction_id := str(deduction.get("id", ""))
		var key := _deduction_sort_key(deduction_id)
		if key < best_key:
			best_key = key
			best_id = deduction_id
	selected_deduction = best_id


func _deduction_list_text(deduction: Dictionary, state_name: String) -> String:
	var deduction_id := str(deduction.get("id", ""))
	match state_name:
		"established":
			return "◆ " + str(deduction.get("result", deduction_id))
		"crossed":
			return "✕ " + str(deduction.get("result", deduction_id)) + "（已划掉）"
		"pending":
			var names: Array = []
			for clue_id in deduction.get("inputs", []):
				names.append(str(game.state.clue_def(str(clue_id)).get("name", str(clue_id))))
			return "？ 待判断 · %s" % " + ".join(names)
		"doubt":
			return "◇ 存疑 · " + str(deduction.get("result", deduction_id))
	return "· 线索未齐"


func _deduction_list_color(state_name: String) -> Color:
	match state_name:
		"established":
			return BylineUI.GREEN
		"pending":
			return BylineUI.GOLD
		"crossed":
			return Color("6f7888")
		"doubt":
			return BylineUI.RED_BRIGHT
	return Color("6f7888")


func _build_deductions() -> void:
	_ensure_selected_deduction()
	var all_deductions: Array = game.state.data.get("deductions", [])
	list_box.add_child(BylineUI.label("推论清单", 13, BylineUI.GOLD))
	for raw in all_deductions:
		var deduction: Dictionary = raw
		var deduction_id := str(deduction.get("id", ""))
		var state_name := game.state.deduction_state(deduction_id)
		var text := _deduction_list_text(deduction, state_name)
		var button := BylineUI.small_button(text, func(): _select_deduction(deduction_id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.tooltip_text = text
		button.add_theme_color_override("font_color", _deduction_list_color(state_name))
		if deduction_id == selected_deduction:
			button.modulate = Color(1.18, 1.12, 0.98, 1.0)
		list_box.add_child(button)

	detail_box.add_child(BylineUI.title("推理板", 24))
	detail_box.add_child(BylineUI.wrapped(
		"两条线凑到一块儿，不会自己成立。你来判断这两条能推出什么——选错不扣信心，但会记在页边；对质时，钱进会拿你写下的话堵你。",
		15,
		BylineUI.PAPER_DIM
	))
	if not game.state.gate_ready():
		detail_box.add_child(BylineUI.label(
			"对质门控：关键判断还差 %d 条" % game.state.missing_gate().size(),
			15,
			BylineUI.RED_BRIGHT
		))
		detail_box.add_child(BylineUI.small_button("请陈叔给一个方向", _show_gate_hint))
	elif not game.state.confrontation_done:
		detail_box.add_child(BylineUI.label("四条关键判断已成立，可以去小饭馆了。", 16, BylineUI.GREEN))
	elif not game.state.layout_ready():
		detail_box.add_child(BylineUI.label(
			"对质结束，发稿前还差 %d 条判断。" % game.state.missing_before_layout().size(),
			15,
			BylineUI.GOLD
		))
		detail_box.add_child(BylineUI.small_button("请陈叔给一个方向", _show_layout_hint))
	else:
		detail_box.add_child(BylineUI.label("证据链已齐，可以发稿。", 16, BylineUI.GREEN))
	if not feedback.is_empty():
		detail_box.add_child(BylineUI.wrapped(feedback, 16, feedback_color))
	detail_box.add_child(HSeparator.new())

	var selected := game.state.deduction_def(selected_deduction)
	if selected.is_empty():
		detail_box.add_child(BylineUI.label("还没有可以判断的推论。", 15, BylineUI.PAPER_DIM))
	else:
		_build_deduction_detail(selected)
	_append_wrong_notes()


func _select_deduction(deduction_id: String) -> void:
	selected_deduction = deduction_id
	feedback = ""
	_refresh()


func _build_deduction_detail(deduction: Dictionary) -> void:
	var deduction_id := str(deduction.get("id", ""))
	var state_name := game.state.deduction_state(deduction_id)
	match state_name:
		"pending":
			_build_pending_detail(deduction)
		"doubt":
			_build_doubt_detail(deduction)
		"established":
			_build_established_detail(deduction)
		"crossed":
			detail_box.add_child(BylineUI.wrapped("✕ " + str(deduction.get("result", deduction_id)), 21, Color("8f97a5")))
			detail_box.add_child(BylineUI.wrapped(str(deduction.get("desc", "")), 15, BylineUI.PAPER_DIM))
			detail_box.add_child(BylineUI.label("这条判断已经划掉了。能推翻自己写下的判断，也是推理的一部分。", 15, BylineUI.GOLD))
		_:
			var missing := 0
			for clue_id in deduction.get("inputs", []):
				if not game.state.has_clue(str(clue_id)):
					missing += 1
			detail_box.add_child(BylineUI.wrapped("线索还没凑齐", 21, BylineUI.PAPER_DIM))
			detail_box.add_child(BylineUI.wrapped(
				"这一组还缺 %d 条线索。回现场看看，或者找该问的人聊聊。" % missing,
				15,
				BylineUI.PAPER_DIM
			))


func _append_inputs_line(deduction: Dictionary) -> void:
	var names: Array = []
	for clue_id in deduction.get("inputs", []):
		names.append(str(game.state.clue_def(str(clue_id)).get("name", str(clue_id))))
	detail_box.add_child(BylineUI.label("手上的两条：%s" % " + ".join(names), 13, BylineUI.PAPER_DIM))


func _build_pending_detail(deduction: Dictionary) -> void:
	var deduction_id := str(deduction.get("id", ""))
	detail_box.add_child(BylineUI.label("陈叔：这两条摆一块儿，你想说什么？", 18, BylineUI.GOLD))
	_append_inputs_line(deduction)
	var options: Array = deduction.get("options", [])
	var marks := ["A", "B", "C", "D"]
	for index in range(options.size()):
		var option_index := index
		var mark: String = marks[index] if index < marks.size() else str(index + 1)
		var button := BylineUI.button("%s. %s" % [mark, str(options[index])], func(): _judge(deduction_id, option_index))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 46
		button.focus_mode = Control.FOCUS_NONE
		detail_box.add_child(button)
	detail_box.add_child(BylineUI.label("选错会记进页边，不扣信心；想清楚了再选。", 13, BylineUI.PAPER_DIM))


func _build_doubt_detail(deduction: Dictionary) -> void:
	var deduction_id := str(deduction.get("id", ""))
	detail_box.add_child(BylineUI.wrapped("◇ " + str(deduction.get("result", deduction_id)), 21, BylineUI.GOLD))
	_append_inputs_line(deduction)
	detail_box.add_child(BylineUI.wrapped(str(deduction.get("desc", "")), 15, BylineUI.PAPER_DIM))
	if game.state.can_cross_out(deduction_id):
		var button := BylineUI.button("划掉这条判断", func(): _cross_out(deduction_id), true)
		button.focus_mode = Control.FOCUS_NONE
		detail_box.add_child(button)
		detail_box.add_child(BylineUI.label("先别急着下结论，也别急着否定——现在你可以亲手划掉它。", 14, BylineUI.PAPER_DIM))
	else:
		var hint := "先别急着下结论，也别急着否定。手里的线索还不够，回头再来处理它。"
		if deduction_id == "DED07":
			hint = "等你弄明白赵志刚昨晚到底在哪儿，再回来处理这条。"
		elif deduction_id == "DED08":
			hint = "先把窗边到底发生了什么想明白，再回来看这条。"
		detail_box.add_child(BylineUI.wrapped(hint, 14, BylineUI.PAPER_DIM))


func _build_established_detail(deduction: Dictionary) -> void:
	var deduction_id := str(deduction.get("id", ""))
	detail_box.add_child(BylineUI.wrapped("◆ " + str(deduction.get("result", deduction_id)), 21, BylineUI.GREEN))
	_append_inputs_line(deduction)
	var texture := BylineArt.deduction(deduction_id, str(deduction.get("art", "")))
	if texture:
		detail_box.add_child(_card_image(texture, 150))
	detail_box.add_child(BylineUI.wrapped(str(deduction.get("desc", "")), 15, BylineUI.PAPER_DIM))


func _judge(deduction_id: String, choice: int) -> void:
	var deduction := game.state.deduction_def(deduction_id)
	var outcome := game.state.judge_deduction(deduction_id, choice)
	if bool(outcome.get("ok", false)):
		feedback = "成立：%s" % str(deduction.get("result", ""))
		feedback_color = BylineUI.GREEN
	else:
		var note := str(outcome.get("wrong_note", ""))
		if note.is_empty():
			feedback = "这条判断不成立，再想想。"
		else:
			feedback = "记上一笔：%s 换个说法再想。" % note
		feedback_color = BylineUI.RED_BRIGHT
	game.state.save_game()
	_refresh()


func _cross_out(deduction_id: String) -> void:
	if game.state.cross_out_deduction(deduction_id):
		var note := str(game.state.deduction_def(deduction_id).get("wrong_note", ""))
		feedback = "划掉了：%s" % (note if not note.is_empty() else "这条判断先放一边。")
		feedback_color = BylineUI.GOLD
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


func _show_layout_hint() -> void:
	var missing := game.state.missing_before_layout()
	if missing.is_empty():
		feedback = "证据链已经齐了，可以发稿。"
		feedback_color = BylineUI.GREEN
	else:
		var deduction_id := str(missing[0])
		var gate_hints: Dictionary = game.state.data.get("gate", {}).get("hints", {})
		feedback = "陈叔：%s" % gate_hints.get(deduction_id, "发稿前还有一条线没理清。")
		feedback_color = BylineUI.GOLD
		game.state.hints_used += 1
	game.state.save_game()
	_refresh()


func _append_wrong_notes() -> void:
	if game.state.wrong_notes.is_empty():
		return
	detail_box.add_child(HSeparator.new())
	detail_box.add_child(BylineUI.label("页边的错话", 15, BylineUI.GOLD))
	for raw_note in game.state.wrong_notes:
		detail_box.add_child(BylineUI.wrapped("✕ " + str(raw_note), 14, Color("8f97a5")))
	detail_box.add_child(BylineUI.label("你写下的每个字，最后都会被人拿起来打你。", 12, Color("6f7888")))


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
