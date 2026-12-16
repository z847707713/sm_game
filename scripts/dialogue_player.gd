class_name BylineDialogue
extends Control

## Sequential dialogue player. Click / Enter completes the typewriter effect,
## then advances. Grants are applied exactly once when their line appears.

signal clue_granted(clue_id: String)
signal finished

var state: BylineState
var lines: Array = []
var line_index := 0
var typing := false
var chars_per_second := 55.0
var done_callback: Callable
var active := false

var dim: ColorRect
var panel: PanelContainer
var speaker_label: Label
var text_label: Label
var hint_label: Label
var portrait: TextureRect
var current_line: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.18)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	BylineUI.set_full_rect(dim)
	add_child(dim)

	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.anchor_left = 0.70
	portrait.anchor_top = 0.06
	portrait.anchor_right = 0.98
	portrait.anchor_bottom = 0.86
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)

	panel = BylineUI.panel(Color("1c1712", 0.98), Color("756044"))
	panel.anchor_left = 0.035
	panel.anchor_top = 0.69
	panel.anchor_right = 0.965
	panel.anchor_bottom = 0.965
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 300)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)
	speaker_label = BylineUI.label("", 19, BylineUI.GOLD)
	vbox.add_child(speaker_label)
	text_label = BylineUI.wrapped("", 20, BylineUI.PAPER)
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(text_label)
	hint_label = BylineUI.label("点击或按 Enter 继续", 13, BylineUI.PAPER_DIM)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vbox.add_child(hint_label)
	visible = false


func setup(game_state: BylineState) -> void:
	state = game_state


func play(new_lines: Array, on_done: Callable = Callable()) -> void:
	lines = new_lines
	line_index = 0
	done_callback = on_done
	active = true
	visible = true
	if lines.is_empty():
		_finish()
		return
	_show_line()


func stop() -> void:
	active = false
	visible = false
	lines.clear()
	done_callback = Callable()


func _show_line() -> void:
	if line_index >= lines.size():
		_finish()
		return
	current_line = lines[line_index]
	var speaker := str(current_line.get("speaker", ""))
	var character: Dictionary = state.character_def(speaker)
	var display_name := str(character.get("name", speaker))
	if speaker.is_empty():
		speaker_label.text = "旁 白"
		speaker_label.add_theme_color_override("font_color", BylineUI.PAPER_DIM)
	else:
		speaker_label.text = display_name
		speaker_label.add_theme_color_override("font_color", BylineUI.GOLD)
	var expression := str(current_line.get("expression", "neutral"))
	portrait.texture = BylineArt.portrait(character, expression) if not character.is_empty() else null
	portrait.visible = portrait.texture != null
	text_label.text = str(current_line.get("text", ""))
	text_label.visible_characters = 0
	typing = true
	hint_label.text = "点击显示完整文字"
	_apply_grants(current_line)


func _apply_grants(line: Dictionary) -> void:
	var ids: Array = []
	if line.has("grant"):
		if typeof(line["grant"]) == TYPE_ARRAY:
			ids = line["grant"]
		else:
			ids = [line["grant"]]
	if line.has("grants") and typeof(line["grants"]) == TYPE_ARRAY:
		ids.append_array(line["grants"])
	for raw_id in ids:
		var clue_id := str(raw_id)
		if state.grant_clue(clue_id):
			clue_granted.emit(clue_id)


func _process(delta: float) -> void:
	if not active or not typing:
		return
	text_label.visible_characters += int(chars_per_second * delta)
	if text_label.visible_characters >= text_label.text.length():
		text_label.visible_characters = -1
		typing = false
		hint_label.text = "点击或按 Enter 继续"


func advance() -> void:
	if not active:
		return
	if typing:
		text_label.visible_characters = -1
		typing = false
		hint_label.text = "点击或按 Enter 继续"
		return
	line_index += 1
	if line_index >= lines.size():
		_finish()
	else:
		_show_line()


func _finish() -> void:
	active = false
	visible = false
	var callback := done_callback
	done_callback = Callable()
	lines.clear()
	if callback.is_valid():
		callback.call_deferred()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		advance()
		get_viewport().set_input_as_handled()
