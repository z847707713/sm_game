extends Control

var game: BylineMain
var rounds: Array = []
var round_index := 0
var dock: VBoxContainer
var claim_label: Label
var round_title: Label
var portrait: TextureRect
var header_bar: Control
var claim_panel: Control
var dock_panel: Control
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
	var portrait_rect := TextureRect.new()
	portrait_rect.texture = BylineArt.portrait(game.state.character_def("qianjin"), _qianjin_expression())
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.anchor_left = 0.69
	portrait_rect.anchor_top = 0.12
	portrait_rect.anchor_right = 0.98
	portrait_rect.anchor_bottom = 0.73
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait_rect)
	portrait = portrait_rect


## Dialogue owns the screen during intro / asks / confession: hide the standing
## portrait and the round chrome so nothing stacks or competes with the text.
func set_dialogue_active(active: bool) -> void:
	for node in [header_bar, claim_panel, dock_panel, portrait]:
		if node != null and is_instance_valid(node):
			node.visible = not active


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
	header_bar.add_child(row)
	row.add_child(BylineUI.title("S11 · 小饭馆对质", 23))
	row.add_child(BylineUI.spacer())
	round_title = BylineUI.label("", 15, BylineUI.GOLD)
	row.add_child(round_title)
	row.add_child(BylineUI.spacer())
	var pips := "◆".repeat(game.state.confidence) + "◇".repeat(maxi(0, 3 - game.state.confidence))
	row.add_child(BylineUI.label("信心 " + pips, 18, BylineUI.RED_BRIGHT))
	row.add_child(BylineUI.small_button("采访本 N", func(): game.open_notebook("clues")))


func _build_claim() -> void:
	claim_panel = BylineUI.panel(Color("211a14", 0.95), Color("67523a"))
	claim_panel.anchor_left = 0.045
	claim_panel.anchor_top = 0.14
	claim_panel.anchor_right = 0.66
	claim_panel.anchor_bottom = 0.39
	add_child(claim_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	claim_panel.add_child(vbox)
	vbox.add_child(BylineUI.label("钱进", 16, BylineUI.GOLD))
	claim_label = BylineUI.wrapped("", 23, BylineUI.PAPER)
	vbox.add_child(claim_label)


func _build_dock() -> void:
	dock_panel = BylineUI.panel(Color("1e1813", 0.97), Color("67523a"))
	dock_panel.anchor_left = 0.045
	dock_panel.anchor_top = 0.43
	dock_panel.anchor_right = 0.66
	dock_panel.anchor_bottom = 0.665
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


func _present_round() -> void:
	busy = false
	if round_index >= rounds.size():
		_finish_confrontation()
		return
	var round_data: Dictionary = rounds[round_index]
	round_title.text = str(round_data.get("title", "第 %d 回合" % (round_index + 1)))
	var claim = round_data.get("claim", {})
	if typeof(claim) == TYPE_DICTIONARY:
		claim_label.text = str(claim.get("text", ""))
	elif typeof(claim) == TYPE_ARRAY:
		var texts: Array = []
		for line in claim:
			texts.append(str(line.get("text", "")))
		claim_label.text = "\n".join(texts)
	else:
		claim_label.text = str(claim)
	_clear_dock()
	if bool(round_data.get("cinematic", false)):
		var label := BylineUI.label("剧情演出 · 陈叔接管对话", 16, BylineUI.GOLD)
		dock.add_child(label)
		var button := BylineUI.button("继续", func(): _play_cinematic(round_data), true)
		dock.add_child(button)
		return
	if round_data.has("must_ask"):
		for ask in round_data.get("asks", []):
			var ask_id := str(ask["id"])
			var was_asked := bool(game.state.asked.get(ask_id, false))
			var button := BylineUI.small_button(
				("✓ " if was_asked else "") + str(ask.get("label", ask_id)),
				func(): _ask(ask),
				not was_asked
			)
			button.disabled = was_asked
			dock.add_child(button)
		var required: Array = round_data.get("must_ask", [])
		var asked_count := 0
		for ask_id in required:
			if game.state.asked.has(str(ask_id)):
				asked_count += 1
		dock.add_child(BylineUI.label("追问进度 %d / %d；问对问题，证物才会出现。" % [asked_count, required.size()], 14, BylineUI.PAPER_DIM))
	var evidence_button := BylineUI.button(
		"出示推论卡" if bool(round_data.get("use_deduction", false)) else "出示证据",
		_open_picker,
		true
	)
	dock.add_child(evidence_button)
	dock.add_child(BylineUI.label(str(round_data.get("hint", "听清他的说法，再选择能反驳它的材料。")), 13, BylineUI.PAPER_DIM))


func _play_cinematic(round_data: Dictionary) -> void:
	if busy:
		return
	busy = true
	game.play_lines(round_data.get("lines", []), func():
		_advance_round()
	)


func _ask(ask: Dictionary) -> void:
	if busy:
		return
	var ask_id := str(ask["id"])
	busy = true
	game.play_lines(ask.get("lines", []), func():
		game.state.asked[ask_id] = true
		game.state.grant_all(ask.get("grants", []))
		game.announce_deductions()
		game.state.save_game()
		busy = false
		_rebuild()
	)


func _open_picker() -> void:
	if busy:
		return
	var round_data: Dictionary = rounds[round_index]
	game.open_evidence_picker(
		bool(round_data.get("use_deduction", false)),
		round_data.get("correct", []),
		_on_evidence_selected
	)


func _on_evidence_selected(entry_id: String) -> void:
	if busy or round_index >= rounds.size():
		return
	var round_data: Dictionary = rounds[round_index]
	var required_asks: Array = round_data.get("must_ask", [])
	var missing_asks := false
	for ask_id in required_asks:
		if not game.state.asked.has(str(ask_id)):
			missing_asks = true
	if missing_asks:
		busy = true
		game.play_lines(round_data.get("premature_hint", [{
			"speaker": "chenjianguo",
			"text": "他包里那张纸，你没看见？先把该问的问完。",
		}]), func():
			busy = false
			_rebuild()
		)
		return
	var correct: Array = round_data.get("correct", [])
	var is_correct := false
	for raw_id in correct:
		if str(raw_id) == entry_id:
			is_correct = true
	if is_correct:
		busy = true
		game.play_lines(round_data.get("success", []), _advance_round)
	else:
		game.state.register_mistake()
		var rescued_now := game.state.rescue_if_needed()
		game.state.save_game()
		var lines: Array = round_data.get("wrong", [])
		if typeof(lines) != TYPE_ARRAY or lines.is_empty():
			lines = [{"speaker": "qianjin", "text": "你这证据，说明不了什么。"}]
		if rescued_now:
			lines = lines.duplicate(true)
			var hint := str(round_data.get("rescue_hint", round_data.get("hint", "翻你本子，想想楼道里看见的。")))
			lines.append({"speaker": "chenjianguo", "text": "翻你本子第二页。" + hint, "expression": "stern"})
			game.toast("信心槽归零：陈叔救场，本轮可以继续", BylineUI.GOLD)
		game.state.save_game()
		busy = true
		game.play_lines(lines, func():
			busy = false
			_rebuild()
		)


func _advance_round() -> void:
	round_index += 1
	game.state.confrontation_round = round_index
	game.state.save_game()
	busy = false
	_rebuild()


func _rebuild() -> void:
	game.show_confrontation()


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
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	var panel := BylineUI.panel()
	panel.custom_minimum_size = Vector2(540, 330)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.title("对质结算 · %s" % game.state.confrontation_grade(), 34))
	var grade_text := "一次没岔，出师了。" if game.state.mistakes == 0 else ("还行，就是急了点。" if game.state.mistakes <= 2 else "证据用得有些急，但陈叔把场子接住了。")
	vbox.add_child(BylineUI.wrapped(grade_text, 20, BylineUI.GOLD))
	vbox.add_child(BylineUI.label("出示失误 %d 次 · 陈叔提示 %d 次" % [game.state.mistakes, game.state.hints_used], 16, BylineUI.PAPER_DIM))
	vbox.add_child(BylineUI.wrapped("钱进已说明真相。接下来回报社，决定这块“豆腐块”怎么拼。", 17))
	var button := BylineUI.button("回报社拼版面", func():
		game.close_modal()
		game.show_layout()
	, true)
	vbox.add_child(button)
	game.open_modal(center, false)
