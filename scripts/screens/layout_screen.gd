extends Control

var game: BylineMain

## The layout is intentionally not scored as "correct". Card proximity and the
## subtitle decide whether Zhao is framed; free placement remains available.

var cards: Dictionary = {}
var slots: Array = []
var selected_card := ""
var selected_slot := ""
var slot_buttons: Dictionary = {}
var card_buttons: Dictionary = {}
var preview_label: Label
var editor_label: Label
var subtitle_option: OptionButton
var top_bar: Control
var body: HBoxContainer
var signing := false


func _ready() -> void:
	BylineUI.set_full_rect(self)
	var layout: Dictionary = game.state.data.get("layout", {})
	for card in layout.get("cards", []):
		cards[str(card["id"])] = card
	slots = layout.get("slots", [])
	_build_background()
	top_bar = game.make_top_bar("S12 · 深夜拼版桌", "你摆的顺序，就是读者脑子里的因果", false)
	add_child(top_bar)
	_build_body(layout)
	game.state.save_game()
	# Play the intro last so the screen can step aside for the dialogue portrait.
	if not game.state.require_flags(["layout_intro_done"]):
		game.state.set_flag("layout_intro_done")
		game.state.save_game()
		game.play_lines(layout.get("intro", []))


## Dialogue (intro / signing) owns the screen: hide the desk so the portrait and
## the text are not fighting a busy layout board.
func set_dialogue_active(active: bool) -> void:
	for node in [top_bar, body]:
		if node != null and is_instance_valid(node):
			node.visible = not active


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.texture = BylineArt.background("S12_layout")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.40, 0.37, 0.32, 1)
	BylineUI.set_full_rect(bg)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.045, 0.035, 0.027, 0.58)
	BylineUI.set_full_rect(shade)
	add_child(shade)


func _build_body(layout: Dictionary) -> void:
	body = HBoxContainer.new()
	body.anchor_left = 0.025
	body.anchor_right = 0.975
	body.anchor_top = 0.13
	body.anchor_bottom = 0.96
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var palette := BylineUI.panel(Color("1d1813", 0.97), Color("66523a"))
	palette.custom_minimum_size.x = 320
	body.add_child(palette)
	var palette_vbox := VBoxContainer.new()
	palette.add_child(palette_vbox)
	palette_vbox.add_child(BylineUI.title("素材卡", 24))
	palette_vbox.add_child(BylineUI.wrapped("先点卡片，再点右侧版位；也可以直接拖入。已摆放的卡可在新版位放下，或从当前版位取下。", 14, BylineUI.PAPER_DIM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	palette_vbox.add_child(scroll)
	var card_list := VBoxContainer.new()
	card_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_list.add_theme_constant_override("separation", 7)
	scroll.add_child(card_list)
	for card_id in cards:
		var card: Dictionary = cards[card_id]
		var button := BylineUI.small_button(str(card.get("label", card_id)), func(): _select_card(card_id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 46
		button.set_meta("card_id", card_id)
		card_list.add_child(button)
		card_buttons[card_id] = button
	palette_vbox.add_child(BylineUI.small_button("取下所选版位的卡片", _remove_selected_slot))
	palette_vbox.add_child(BylineUI.label("标题选择", 15, BylineUI.GOLD))
	subtitle_option = OptionButton.new()
	subtitle_option.add_theme_font_size_override("font_size", 15)
	subtitle_option.custom_minimum_size.y = 40
	var options: Array = layout.get("subtitle_options", [])
	if options.is_empty():
		var neutral := str(layout.get("neutral_title", "坠楼案疑点待查"))
		options = [{"id": neutral, "text": neutral, "suggestive": false}]
		for title in layout.get("suggestive_titles", []):
			options.append({"id": str(title), "text": str(title), "suggestive": true})
	var default_subtitle := ""
	for option in options:
		if not bool(option.get("suggestive", false)):
			default_subtitle = str(option.get("id", option.get("text", "")))
			break
	if default_subtitle.is_empty() and not options.is_empty():
		default_subtitle = str(options[0].get("id", options[0].get("text", "")))
	var current_subtitle := str(game.state.flags.get("selected_subtitle", default_subtitle))
	var selected_index := 0
	for option in options:
		var option_id := str(option.get("id", option.get("text", "")))
		var option_text := str(option.get("text", option_id))
		subtitle_option.add_item(option_text)
		subtitle_option.set_item_metadata(subtitle_option.item_count - 1, option_id)
		if option_id == current_subtitle or option_text == current_subtitle:
			selected_index = subtitle_option.item_count - 1
	if not game.state.flags.has("selected_subtitle"):
		game.state.flags["selected_subtitle"] = default_subtitle
	subtitle_option.select(selected_index)
	subtitle_option.item_selected.connect(func(_index: int):
		game.state.flags["selected_subtitle"] = str(subtitle_option.get_item_metadata(subtitle_option.selected))
		_update_preview()
		game.state.save_game()
	)
	palette_vbox.add_child(subtitle_option)

	var newspaper := BylineUI.panel(Color("c9b58c", 0.98), Color("8c7350"))
	newspaper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(newspaper)
	var paper_margin := MarginContainer.new()
	paper_margin.add_theme_constant_override("margin_left", 24)
	paper_margin.add_theme_constant_override("margin_right", 24)
	paper_margin.add_theme_constant_override("margin_top", 18)
	paper_margin.add_theme_constant_override("margin_bottom", 18)
	newspaper.add_child(paper_margin)
	var paper_vbox := VBoxContainer.new()
	paper_vbox.add_theme_constant_override("separation", 10)
	paper_margin.add_child(paper_vbox)
	var masthead := BylineUI.label("晚 报 · 社 会 新 闻 版", 24, Color("30261e"))
	masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper_vbox.add_child(masthead)
	var rule := HSeparator.new()
	paper_vbox.add_child(rule)
	var slot_scroll := ScrollContainer.new()
	slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper_vbox.add_child(slot_scroll)
	var slot_grid := GridContainer.new()
	slot_grid.columns = 2
	slot_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_grid.add_theme_constant_override("h_separation", 12)
	slot_grid.add_theme_constant_override("v_separation", 12)
	slot_scroll.add_child(slot_grid)
	for slot in slots:
		# Subtitle is an OptionButton and byline is the fixed signature row;
		# neither is a card drop target.
		if slot.get("accepts", []).is_empty():
			continue
		slot_grid.add_child(_make_slot(slot))
	preview_label = BylineUI.wrapped("", 15, Color("47362a"))
	paper_vbox.add_child(preview_label)
	editor_label = BylineUI.wrapped("", 14, Color("6b3028"))
	paper_vbox.add_child(editor_label)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	paper_vbox.add_child(bottom)
	bottom.add_child(BylineUI.label("署名：本报记者 ________", 17, Color("30261e")))
	bottom.add_child(BylineUI.spacer())
	var sign_button := BylineUI.button("核对并签发", _open_signing, true)
	sign_button.custom_minimum_size = Vector2(180, 42)
	bottom.add_child(sign_button)
	_update_preview()


func _make_slot(slot: Dictionary) -> Button:
	var slot_id := str(slot["id"])
	var button = LayoutSlot.new()
	button.screen = self
	button.slot_data = slot
	button.custom_minimum_size = Vector2(350, 116 if slot_id != "headline" else 100)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_color_override("font_color", Color("34281f"))
	button.add_theme_color_override("font_hover_color", Color("1c140f"))
	button.add_theme_stylebox_override("normal", _paper_slot_style(Color("ddcda9"), Color("8c7656")))
	button.add_theme_stylebox_override("hover", _paper_slot_style(Color("eadbb9"), Color("6d3028")))
	button.add_theme_stylebox_override("pressed", _paper_slot_style(Color("d4bf95"), Color("6d3028")))
	button.pressed.connect(func(): _on_slot_pressed(slot_id))
	slot_buttons[slot_id] = button
	_update_slot(slot_id)
	return button


func _paper_slot_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _update_slot(slot_id: String) -> void:
	var button: Button = slot_buttons.get(slot_id)
	if button == null:
		return
	var slot := _slot_def(slot_id)
	var card_id := str(game.state.layout_slots.get(slot_id, ""))
	var position_name := str(slot.get("label", slot_id))
	var selection_mark := "● " if slot_id == selected_slot else ""
	if card_id.is_empty():
		button.text = "%s【%s】\n点击或拖入素材卡" % [selection_mark, position_name]
	else:
		button.text = "%s【%s】\n%s" % [selection_mark, position_name, cards.get(card_id, {}).get("label", card_id)]


func _slot_def(slot_id: String) -> Dictionary:
	for slot in slots:
		if str(slot["id"]) == slot_id:
			return slot
	return {}


func _select_card(card_id: String) -> void:
	selected_card = "" if selected_card == card_id else card_id
	selected_slot = ""
	_refresh_selection()


func _refresh_selection() -> void:
	for current_id in card_buttons:
		var button: Button = card_buttons[current_id]
		var card: Dictionary = cards.get(current_id, {})
		var prefix := "● " if current_id == selected_card else ""
		button.text = prefix + str(card.get("label", current_id))
	for current_slot in slot_buttons:
		_update_slot(str(current_slot))


func _on_slot_pressed(slot_id: String) -> void:
	selected_slot = slot_id
	if not selected_card.is_empty():
		place_card(slot_id, selected_card)
		return
	if game.state.layout_slots.has(slot_id):
		var card_id := str(game.state.layout_slots[slot_id])
		selected_card = card_id
		_refresh_selection()
		game.toast("已拿起卡片，再点另一个版位移动；也可点左侧“取下”。", BylineUI.GOLD)
	else:
		_refresh_selection()


func place_card(slot_id: String, card_id: String) -> void:
	var slot := _slot_def(slot_id)
	if slot.is_empty() or not cards.has(card_id):
		return
	var accepts: Array = slot.get("accepts", [])
	if not accepts.is_empty() and card_id not in accepts:
		game.toast("这张卡不适合放在“%s”。" % slot.get("label", slot_id), Color("e0a06f"))
		return
	for other_slot in game.state.layout_slots.keys():
		if str(game.state.layout_slots[other_slot]) == card_id:
			game.state.layout_slots.erase(other_slot)
	game.state.layout_slots[slot_id] = card_id
	selected_card = ""
	selected_slot = slot_id
	_refresh_selection()
	_update_preview()
	game.state.save_game()


func _remove_selected_slot() -> void:
	if selected_slot.is_empty() or not game.state.layout_slots.has(selected_slot):
		game.toast("先点一个放了卡片的版位，再取下其中的素材。")
		return
	var removed_slot := selected_slot
	game.state.layout_slots.erase(removed_slot)
	selected_card = ""
	_refresh_selection()
	_update_slot(removed_slot)
	_update_preview()
	game.state.save_game()


func _placed_count() -> int:
	return game.state.layout_slots.size()


func _update_preview() -> void:
	if preview_label == null:
		return
	if _placed_count() < 2:
		preview_label.text = "读者预览：再多放几张素材，才能看出版面的因果。"
		editor_label.text = ""
		return
	var current_branch := game.state.evaluate_layout()
	var layout: Dictionary = game.state.data.get("layout", {})
	if current_branch == "A":
		preview_label.text = "读者预览：“对门那男的，怕是凶手吧？”"
		editor_label.text = "主编反应：“有爆点，好稿！”"
	else:
		preview_label.text = "读者预览：“哦，意外啊，可怜。”"
		editor_label.text = "主编反应：“嗯……稳当。就是平了点，可惜。”"
	# Keep data-driven variants when provided.
	if current_branch == "A" and layout.has("reader_a"):
		preview_label.text = "读者预览：" + str(layout["reader_a"])
	elif current_branch == "B" and layout.has("reader_b"):
		preview_label.text = "读者预览：" + str(layout["reader_b"])


func _open_signing() -> void:
	if signing:
		return
	if not game.state.layout_slots.has("headline"):
		game.toast("至少要给标题位放一张卡。", Color("e0a06f"))
		return
	if _placed_count() < 3:
		game.toast("版面还太空：至少放置 3 张素材卡。", Color("e0a06f"))
		return
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	var panel := BylineUI.panel()
	panel.custom_minimum_size = Vector2(520, 300)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.title("签发 · 署名行", 28))
	vbox.add_child(BylineUI.wrapped("署的是你的名，就没人替你担错。请输入本报记者姓名：", 17))
	var input := LineEdit.new()
	input.placeholder_text = "沈砚"
	input.text = game.state.reporter_name
	input.custom_minimum_size.y = 44
	input.add_theme_font_size_override("font_size", 20)
	vbox.add_child(input)
	var error := BylineUI.label("", 14, BylineUI.RED_BRIGHT)
	vbox.add_child(error)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	row.add_child(BylineUI.small_button("再想想", game.close_modal))
	var confirm := BylineUI.small_button("铅字付印", Callable(), true)
	row.add_child(confirm)
	confirm.pressed.connect(func(): _confirm_signature(input.text, error))
	input.text_submitted.connect(func(_text: String): _confirm_signature(input.text, error))
	game.open_modal(center)
	input.grab_focus()


func _confirm_signature(raw_name: String, error: Label) -> void:
	var name := raw_name.strip_edges()
	if name.is_empty():
		error.text = "请写下署名。"
		return
	if name != "沈砚":
		error.text = "序章的主角是沈砚，请输入“沈砚”。"
		return
	signing = true
	game.state.reporter_name = name
	game.state.branch = game.state.evaluate_layout()
	game.state.signed = true
	game.state.current_scene = "S13"
	game.state.save_game()
	game.close_modal()
	var signing_lines: Array = game.state.data.get("layout", {}).get("signing", [])
	if signing_lines.is_empty():
		game.show_ending()
	else:
		game.play_lines(signing_lines, game.show_ending)


class LayoutSlot extends Button:
	var screen: Control
	var slot_data: Dictionary

	func _get_drag_data(_at_position: Vector2) -> Variant:
		var slot_id := str(slot_data.get("id", ""))
		var card_id := str(screen.game.state.layout_slots.get(slot_id, ""))
		if card_id.is_empty():
			return null
		var preview := BylineUI.label(str(screen.cards.get(card_id, {}).get("label", card_id)), 15, BylineUI.PAPER)
		preview.add_theme_stylebox_override("normal", BylineUI.style_box())
		set_drag_preview(preview)
		return {"kind": "layout_card", "card_id": card_id}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if typeof(data) != TYPE_DICTIONARY or data.get("kind", "") != "layout_card":
			return false
		var accepts: Array = slot_data.get("accepts", [])
		return accepts.is_empty() or str(data.get("card_id", "")) in accepts

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		screen.place_card(str(slot_data["id"]), str(data["card_id"]))
