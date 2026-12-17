extends Control

## 改造 C：对质重构。
## - 每回合给出多句证词，玩家先选中一句，再选择「追问」或「出示材料」
## - 正解是（证词句, 材料）二元组；圆场扣一格信心但会给新信息，不推进回合
## - 信心归零由陈叔救场，评价降为 C，不 Game Over
## - 第四回合（反扑）由玩家先选「拦人 / 看陈叔 / 翻本子」，再播陈叔的「五楼」

var game: BylineMain
var rounds: Array = []
var round_index := 0
var dock: VBoxContainer
var claim_box: VBoxContainer
var claim_scroll: ScrollContainer
var claim_label: Label
var round_title: Label
var confidence_label: Label
var portrait: TextureRect
var header_bar: Control
var claim_panel: Control
var dock_panel: Control
var sentence_buttons: Dictionary = {}
var sentence_texts: Dictionary = {}
var selected_sentence := ""
var busy := false


func _ready() -> void:
	BylineUI.set_full_rect(self)
	rounds = game.state.data.get("confrontation", {}).get("rounds", [])
	round_index = clampi(game.state.confrontation_round, 0, rounds.size())
	_build_background()
	_build_header()
	_build_claim()
	_build_dock()
	if not game.state.require_flags(["confrontation_intro_done"]):
		game.state.set_flag("confrontation_intro_done")
		game.state.save_game()
		busy = true
		game.play_lines(game.state.data.get("confrontation", {}).get("intro", []), func():
			busy = false
			_present_round()
		)
	else:
		_present_round()


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.texture = BylineArt.background("S11_restaurant")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.63, 0.59, 0.53, 1)
	BylineUI.set_full_rect(bg)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.035, 0.025, 0.42)
	BylineUI.set_full_rect(shade)
	add_child(shade)
	# 钱进露出上半身：按框宽放大，头顶落在标题栏下方，下半身延伸到屏幕底边。
	var portrait_frame := Control.new()
	portrait_frame.anchor_left = 0.27
	portrait_frame.anchor_top = 0.105
	portrait_frame.anchor_right = 0.73
	portrait_frame.anchor_bottom = 1.0
	portrait_frame.clip_contents = true
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait_frame)
	portrait = TextureRect.new()
	portrait.texture = BylineArt.portrait(game.state.character_def("qianjin"), _qianjin_expression())
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.anchor_left = 0.0
	portrait.anchor_top = 0.0
	portrait.anchor_right = 1.0
	portrait.anchor_bottom = 0.0
	portrait.offset_bottom = _portrait_pixel_height()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait)


## Dialogue owns the screen during intro / asks / confession: hide the standing
## portrait and the round chrome so nothing stacks or competes with the text.
func set_dialogue_active(active: bool) -> void:
	for node in [header_bar, claim_panel, dock_panel, portrait]:
		if node != null and is_instance_valid(node):
			node.visible = not active


func _portrait_pixel_height() -> float:
	if portrait == null or portrait.texture == null:
		return 0.0
	var frame_width := get_viewport_rect().size.x * (0.73 - 0.27)
	var texture := portrait.texture
	return frame_width * float(texture.get_height()) / float(texture.get_width())


func _qianjin_expression() -> String:
	if round_index <= 1:
		return "fakesmile"
	if round_index == 2:
		return "panic"
	return "defeated"


func _build_header() -> void:
	header_bar = BylineUI.panel(Color("1c1712", 0.97), Color("6c563d"))
	header_bar.anchor_left = 0.025
	header_bar.anchor_right = 0.975
	header_bar.offset_top = 14
	header_bar.offset_bottom = 76
	add_child(header_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	header_bar.add_child(row)
	row.add_child(BylineUI.title("S11 · 小饭馆对质", 23))
	row.add_child(BylineUI.spacer())
	round_title = BylineUI.label("", 15, BylineUI.GOLD)
	row.add_child(round_title)
	row.add_child(BylineUI.spacer())
	confidence_label = BylineUI.label("", 18, BylineUI.RED_BRIGHT)
	row.add_child(confidence_label)
	row.add_child(BylineUI.small_button("采访本 N", func(): game.open_notebook("clues")))
	_update_confidence()


func _update_confidence() -> void:
	if confidence_label == null or not is_instance_valid(confidence_label):
		return
	var pips := "◆".repeat(game.state.confidence) + "◇".repeat(maxi(0, 3 - game.state.confidence))
	confidence_label.text = "信心 " + pips


func _build_claim() -> void:
	claim_panel = BylineUI.panel(Color("211a14", 0.95), Color("67523a"))
	claim_panel.anchor_left = 0.025
	claim_panel.anchor_top = 0.14
	claim_panel.anchor_right = 0.315
	claim_panel.anchor_bottom = 0.48
	add_child(claim_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	claim_panel.add_child(vbox)
	vbox.add_child(BylineUI.label("钱进的说法", 16, BylineUI.GOLD))
	claim_label = BylineUI.wrapped("", 21, BylineUI.PAPER)
	claim_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(claim_label)
	claim_scroll = ScrollContainer.new()
	claim_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	claim_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(claim_scroll)
	claim_box = VBoxContainer.new()
	claim_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim_box.add_theme_constant_override("separation", 6)
	claim_scroll.add_child(claim_box)


func _build_dock() -> void:
	dock_panel = BylineUI.panel(Color("1e1813", 0.97), Color("67523a"))
	dock_panel.anchor_left = 0.025
	dock_panel.anchor_top = 0.51
	dock_panel.anchor_right = 0.315
	dock_panel.anchor_bottom = 0.88
	add_child(dock_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dock_panel.add_child(scroll)
	dock = VBoxContainer.new()
	dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock.add_theme_constant_override("separation", 8)
	scroll.add_child(dock)


func _clear_dock() -> void:
	for child in dock.get_children():
		child.queue_free()


func _numbered(index: int) -> String:
	var marks := ["①", "②", "③", "④", "⑤", "⑥"]
	if index >= 0 and index < marks.size():
		return marks[index]
	return "%d." % (index + 1)


func _present_round() -> void:
	busy = false
	if round_index >= rounds.size():
		_finish_confrontation()
		return
	var round_data: Dictionary = rounds[round_index]
	round_title.text = str(round_data.get("title", "第 %d 回合" % (round_index + 1)))
	_update_confidence()
	if portrait != null and is_instance_valid(portrait):
		portrait.texture = BylineArt.portrait(game.state.character_def("qianjin"), _qianjin_expression())
	for child in claim_box.get_children():
		child.queue_free()
	sentence_buttons.clear()
	sentence_texts.clear()
	selected_sentence = ""

	if round_data.has("testimony"):
		claim_label.visible = false
		claim_scroll.visible = true
		var testimony: Array = round_data.get("testimony", [])
		for index in range(testimony.size()):
			var item: Dictionary = testimony[index]
			var sentence_id := str(item.get("id", "s%d" % (index + 1)))
			var base_text := "%s %s" % [_numbered(index), str(item.get("text", ""))]
			sentence_texts[sentence_id] = base_text
			var button := BylineUI.small_button(base_text, func(): _select_sentence(sentence_id))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size.y = 38
			button.focus_mode = Control.FOCUS_NONE
			claim_box.add_child(button)
			sentence_buttons[sentence_id] = button
		if not testimony.is_empty():
			selected_sentence = str(testimony[0].get("id", "s1"))
		_highlight_sentences()
	else:
		claim_scroll.visible = false
		claim_label.visible = true
		claim_label.text = str(round_data.get("prompt", ""))
	_rebuild_dock()


func _select_sentence(sentence_id: String) -> void:
	if busy:
		return
	if not sentence_buttons.has(sentence_id):
		return
	selected_sentence = sentence_id
	_highlight_sentences()
	_rebuild_dock()


func _highlight_sentences() -> void:
	for sentence_id in sentence_buttons:
		var button: Button = sentence_buttons[sentence_id]
		if button == null or not is_instance_valid(button):
			continue
		var is_selected := str(sentence_id) == selected_sentence
		button.text = ("▶ " if is_selected else "   ") + str(sentence_texts.get(str(sentence_id), ""))
		button.modulate = Color(1.12, 1.04, 0.86, 1.0) if is_selected else Color(0.88, 0.86, 0.82, 1.0)


func _selected_sentence_text() -> String:
	var round_data: Dictionary = rounds[round_index]
	for item in round_data.get("testimony", []):
		if str(item.get("id", "")) == selected_sentence:
			return str(item.get("text", ""))
	return ""


func _rebuild_dock() -> void:
	_clear_dock()
	if round_index >= rounds.size():
		return
	var round_data: Dictionary = rounds[round_index]
	if round_data.has("options"):
		dock.add_child(BylineUI.label("你——", 15, BylineUI.GOLD))
		for raw_option in round_data.get("options", []):
			var option: Dictionary = raw_option
			var button := BylineUI.button(str(option.get("label", "继续")), func(): _choose_option(option))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dock.add_child(button)
		return
	if selected_sentence.is_empty():
		dock.add_child(BylineUI.label("先选一句他说过的话。", 16, BylineUI.PAPER_DIM))
		return
	dock.add_child(BylineUI.label("选中的证词：%s" % _selected_sentence_text(), 14, BylineUI.PAPER_DIM))
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	dock.add_child(action_row)
	var press_button := BylineUI.button("追问这句", func(): _press(selected_sentence), false)
	press_button.focus_mode = Control.FOCUS_NONE
	var press_table: Dictionary = round_data.get("press", {})
	var has_press := press_table.has(selected_sentence)
	press_button.disabled = not has_press
	if has_press and game.state.asked.has(_press_key(selected_sentence)):
		press_button.text = "追问这句 ✓"
	action_row.add_child(press_button)
	var present_button := BylineUI.button("出示材料", _open_picker, true)
	present_button.focus_mode = Control.FOCUS_NONE
	action_row.add_child(present_button)
	var hint := str(round_data.get("hint", ""))
	if not hint.is_empty():
		dock.add_child(BylineUI.wrapped("陈叔：%s" % hint, 14, BylineUI.PAPER_DIM))


func _press_key(sentence_id: String) -> String:
	var round_data: Dictionary = rounds[round_index]
	return "press_%s_%s" % [str(round_data.get("id", "")), sentence_id]


func _press(sentence_id: String) -> void:
	if busy or round_index >= rounds.size():
		return
	var round_data: Dictionary = rounds[round_index]
	var press_table: Dictionary = round_data.get("press", {})
	if not press_table.has(sentence_id):
		game.toast("这句话他没更多可说的。")
		return
	var press_entry: Dictionary = press_table[sentence_id]
	busy = true
	game.play_lines(press_entry.get("lines", []), func():
		_grant_list(press_entry.get("grants", []))
		game.state.asked[_press_key(sentence_id)] = true
		game.state.save_game()
		busy = false
		_rebuild_dock()
	)


func _grant_list(grants: Array) -> void:
	var newly := game.state.grant_all(grants)
	for clue_id in newly:
		game._on_clue_granted(str(clue_id))


func _choose_option(option: Dictionary) -> void:
	if busy or round_index >= rounds.size():
		return
	busy = true
	if str(option.get("result", "ok")) == "downgrade":
		game.state.register_downgrade()
	game.state.save_game()
	var round_data: Dictionary = rounds[round_index]
	game.play_lines(option.get("lines", []), func():
		game.play_lines(round_data.get("common_lines", []), func():
			_advance_round()
		)
	)


func _open_picker() -> void:
	if busy or round_index >= rounds.size():
		return
	var round_data: Dictionary = rounds[round_index]
	if not round_data.has("testimony"):
		return
	if selected_sentence.is_empty():
		game.toast("先选一句他的证词，再出示材料。")
		return
	game.open_evidence_picker(true, [], _on_evidence_selected, Callable(), selected_sentence)


func _wrong_quote_lines(round_data: Dictionary) -> Array:
	for raw_rule in round_data.get("wrong_quotes", []):
		if typeof(raw_rule) != TYPE_DICTIONARY:
			continue
		var rule: Dictionary = raw_rule
		var keyword := str(rule.get("keyword", ""))
		if keyword.is_empty():
			continue
		for raw_note in game.state.wrong_notes:
			if str(raw_note).contains(keyword):
				return rule.get("lines", [])
	return []


func _rescue_lines() -> Array:
	var ratings: Dictionary = game.state.data.get("confrontation", {}).get("ratings", {})
	return ratings.get("rescue_lines", [])


func _play_penalty(lines: Array, round_data: Dictionary, include_quotes: bool) -> void:
	game.state.register_present_mistake()
	var rescued_now := game.state.rescue_if_needed()
	var output: Array = []
	if include_quotes:
		for line in _wrong_quote_lines(round_data):
			output.append(line)
	for line in lines:
		output.append(line)
	if output.is_empty():
		output.append({"speaker": "qianjin", "text": "你这材料，跟这句话对不上吧？", "expression": "fakesmile"})
	if rescued_now:
		for line in _rescue_lines():
			output.append(line)
		game.toast("信心槽归零：陈叔救场，本轮可以继续", BylineUI.GOLD)
	game.state.save_game()
	_update_confidence()
	busy = true
	game.play_lines(output, func():
		busy = false
		_update_confidence()
		_rebuild_dock()
	)


func _on_evidence_selected(entry_id: String, target_sentence: String) -> void:
	if busy or round_index >= rounds.size():
		return
	var round_data: Dictionary = rounds[round_index]
	var sentence_id := target_sentence if not target_sentence.is_empty() else selected_sentence
	var present_table: Dictionary = round_data.get("present", {})
	var entry: Dictionary = present_table.get(sentence_id, {})
	if not entry.is_empty():
		var needed_missing := str(entry.get("missing_clue", ""))
		var accepted: Array = entry.get("clues", [])
		if not needed_missing.is_empty() and not game.state.has_clue(needed_missing) \
				and not (entry_id in accepted):
			busy = true
			game.play_lines(entry.get("missing_lines", [{
				"speaker": "qianjin",
				"text": "你问过相关的人没有？",
				"expression": "fakesmile",
			}]), func():
				busy = false
				_rebuild_dock()
			)
			return
		if entry_id in accepted:
			var result := str(entry.get("result", "break"))
			if result == "break":
				busy = true
				game.play_lines(entry.get("lines", []), func():
					_advance_round()
				)
				return
			_play_penalty(entry.get("lines", []), round_data, false)
			return
	_play_penalty(round_data.get("wrong", []), round_data, true)


func _advance_round() -> void:
	round_index += 1
	game.state.confrontation_round = round_index
	game.state.save_game()
	busy = false
	_present_round()


func _finish_confrontation() -> void:
	busy = true
	var data: Dictionary = game.state.data.get("confrontation", {})
	game.play_lines(data.get("confession", []), func():
		game.play_lines(data.get("aftermath", []), _show_result)
	)


func _show_result() -> void:
	busy = false
	game.state.confrontation_done = true
	game.state.confrontation_round = rounds.size()
	game.state.save_game()
	var data: Dictionary = game.state.data.get("confrontation", {})
	var ratings: Dictionary = data.get("ratings", {})
	var grade := game.state.confrontation_grade()
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	var panel := BylineUI.panel()
	panel.custom_minimum_size = Vector2(580, 360)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.title("对质结算 · %s" % grade, 34))
	vbox.add_child(BylineUI.wrapped(str(ratings.get(grade, "")), 20, BylineUI.GOLD))
	vbox.add_child(BylineUI.label(
		"出示失误 %d 次 · 判断失误 %d 次 · 陈叔提示 %d 次" % [
			game.state.present_mistakes,
			game.state.judge_mistakes,
			game.state.hints_used,
		],
		16,
		BylineUI.PAPER_DIM
	))
	vbox.add_child(BylineUI.wrapped("钱进已说明真相。接下来回报社，决定这块“豆腐块”怎么拼。", 17))
	var button := BylineUI.button("回报社拼版面", func():
		game.close_modal()
		game.show_layout()
	, true)
	vbox.add_child(button)
	game.open_modal(center, false)
