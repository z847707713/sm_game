class_name BylineDialogue
extends Control

## Sequential dialogue player.
##
## Presentation rules (see docs/02-对话演出规范.md):
## - Lines are grouped into "chunks" before playing. Consecutive lines from the
##   same speaker with the same expression merge into one screen, so the player
##   clicks once per block instead of once per sentence.
## - Text is revealed in punctuation-delimited segments rather than character by
##   character. Chinese has no letter rhythm, so per-character typing breaks word
##   recognition; segment reveal keeps the beat without cutting words apart.
## - Narration gets its own look (serif face, dimmer ink, indented) so the player
##   can tell stage direction from spoken dialogue at a glance.
## - Click / Enter / Space completes the current chunk, then advances.
##   An optional auto-play mode advances after a readable pause.

signal clue_granted(clue_id: String)
signal finished

const PAUSE_SENTENCE := 0.16
const PAUSE_COMMA := 0.06
const PAUSE_BREAK := 0.09
const PAUSE_ELLIPSIS := 0.24
const PAUSE_DASH := 0.16

const CHUNK_LIMIT_DIALOGUE := 74
const CHUNK_LIMIT_NARRATION := 92

var state: BylineState
var chunks: Array = []
var chunk_index := 0
var typing := false
var chars_per_second := 78.0
var done_callback: Callable
var active := false

var dim: ColorRect
var panel: PanelContainer
var speaker_label: Label
var text_label: Label
var hint_label: Label
var auto_button: Button
var portrait_frame: Control
var portrait: TextureRect
var current_chunk: Dictionary = {}

var reveal_pos := 0.0
var stops: Array = []
var stop_cursor := 0
var pause_left := 0.0
var auto_play := false
var auto_wait := 0.0

var _last_portrait_key := ""
var _last_narration := false
var _text_tween: Tween
var _portrait_tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.28)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	BylineUI.set_full_rect(dim)
	add_child(dim)

	# The portrait stands on the scene floor: its feet are clipped by the dialogue
	# panel instead of floating on a paper card above it. Character art is exported
	# with an alpha channel (see tools/cutout_characters.py).
	portrait_frame = Control.new()
	portrait_frame.anchor_left = 0.66
	portrait_frame.anchor_top = 0.12
	portrait_frame.anchor_right = 1.0
	portrait_frame.anchor_bottom = 0.72
	portrait_frame.clip_contents = true
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait_frame)

	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.anchor_left = 0.0
	portrait.anchor_top = 0.0
	portrait.anchor_right = 1.0
	portrait.anchor_bottom = 0.0
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait)

	panel = BylineUI.panel(Color("1c1712", 0.98), Color("756044"))
	panel.anchor_left = 0.035
	panel.anchor_top = 0.69
	panel.anchor_right = 0.965
	panel.anchor_bottom = 0.965
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	# Soft fade so the clipped legs dissolve into the panel instead of ending on
	# a hard horizontal line.
	var fade := TextureRect.new()
	var fade_gradient := Gradient.new()
	fade_gradient.set_color(0, Color(0.11, 0.09, 0.07, 0.0))
	fade_gradient.set_color(1, Color(0.11, 0.09, 0.07, 0.98))
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade_gradient
	fade_texture.fill_from = Vector2(0, 0)
	fade_texture.fill_to = Vector2(0, 1)
	fade_texture.width = 8
	fade_texture.height = 64
	fade.texture = fade_texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.anchor_left = 0.035
	fade.anchor_right = 0.965
	fade.anchor_top = 0.648
	fade.anchor_bottom = 0.688
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 300)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)
	speaker_label = BylineUI.label("", 19, BylineUI.GOLD)
	speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(speaker_label)
	auto_button = BylineUI.small_button("自动 ▶", _toggle_auto)
	auto_button.custom_minimum_size = Vector2(74, 24)
	auto_button.add_theme_font_size_override("font_size", 12)
	head.add_child(auto_button)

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
	chunks = _build_chunks(new_lines)
	chunk_index = 0
	done_callback = on_done
	active = true
	visible = true
	_last_portrait_key = ""
	_last_narration = false
	if chunks.is_empty():
		_finish()
		return
	_show_chunk()


func stop() -> void:
	active = false
	visible = false
	typing = false
	chunks.clear()
	done_callback = Callable()


## Group raw lines into display chunks. A chunk ends when the speaker changes,
## the expression changes, a clue is granted, or the text budget runs out.
## Grant-bearing lines always stand alone so reward timing stays line-accurate.
func _build_chunks(lines: Array) -> Array:
	var result: Array = []
	var current: Dictionary = {}
	var can_append := false
	for raw in lines:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var line: Dictionary = raw
		var speaker := str(line.get("speaker", ""))
		var text := str(line.get("text", ""))
		if text.is_empty():
			continue
		var expression := str(line.get("expression", "neutral"))
		var grants := _line_grants(line)
		var narration := speaker.is_empty()
		var limit := CHUNK_LIMIT_NARRATION if narration else CHUNK_LIMIT_DIALOGUE
		var same_speaker := can_append and not current.is_empty() and str(current.get("speaker", "")) == speaker
		var same_face := narration or str(current.get("expression", "")) == expression
		var fits := int(str(current.get("text", "")).length()) + text.length() + 1 <= limit
		if grants.is_empty() and same_speaker and same_face and fits:
			current["text"] = str(current.get("text", "")) + "\n" + text
		else:
			current = {
				"speaker": speaker,
				"expression": expression,
				"text": text,
				"grants": [],
			}
			result.append(current)
		var bucket: Array = current.get("grants", [])
		bucket.append_array(grants)
		current["grants"] = bucket
		can_append = grants.is_empty()
	return result


func _line_grants(line: Dictionary) -> Array:
	var ids: Array = []
	if line.has("grant"):
		var raw = line["grant"]
		if typeof(raw) == TYPE_ARRAY:
			ids.append_array(raw)
		else:
			ids.append(raw)
	if line.has("grants") and typeof(line["grants"]) == TYPE_ARRAY:
		ids.append_array(line["grants"])
	return ids


func _show_chunk() -> void:
	if chunk_index >= chunks.size():
		_finish()
		return
	current_chunk = chunks[chunk_index]
	var speaker := str(current_chunk.get("speaker", ""))
	var narration := speaker.is_empty()
	var character: Dictionary = {} if narration else state.character_def(speaker)
	if narration:
		speaker_label.text = "旁 白"
		speaker_label.add_theme_color_override("font_color", BylineUI.PAPER_DIM)
	else:
		speaker_label.text = str(character.get("name", speaker))
		speaker_label.add_theme_color_override("font_color", BylineUI.GOLD)

	var expression := str(current_chunk.get("expression", "neutral"))
	var texture: Texture2D = null
	if not character.is_empty():
		texture = BylineArt.portrait(character, expression)
	portrait.texture = texture
	portrait.visible = texture != null
	if texture != null:
		_fit_portrait()
	var portrait_key := "%s|%s" % [speaker, expression]
	if texture != null and portrait_key != _last_portrait_key:
		_pulse_portrait()
	_last_portrait_key = portrait_key

	var body := str(current_chunk.get("text", ""))
	if narration:
		body = "　　" + body.replace("\n", "\n　　")
	_apply_text_style(narration)
	text_label.text = body
	text_label.visible_characters = 0
	reveal_pos = 0.0
	stops = _build_stops(body)
	stop_cursor = 0
	pause_left = 0.0
	typing = true
	auto_wait = 0.0
	hint_label.text = "点击显示完整文字"
	_apply_grants(current_chunk)
	_fade_text_in()


func _apply_text_style(narration: bool) -> void:
	if narration == _last_narration and text_label.has_theme_font_override("font"):
		return
	_last_narration = narration
	if narration:
		text_label.add_theme_font_override("font", get_theme_font("title_font", "Label"))
		text_label.add_theme_color_override("font_color", BylineUI.PAPER_DIM)
	else:
		text_label.remove_theme_font_override("font")
		text_label.add_theme_color_override("font_color", BylineUI.PAPER)


## Punctuation positions where the reveal pauses. Segment boundaries, not
## characters, are what make Chinese text feel paced instead of machine-gunned.
func _build_stops(text: String) -> Array:
	var result: Array = []
	var index := 0
	var total := text.length()
	while index < total:
		var ch := text[index]
		if ch == "\n":
			result.append({"at": index + 1, "pause": PAUSE_BREAK})
		elif ch in "。？！":
			result.append({"at": index + 1, "pause": PAUSE_SENTENCE})
		elif ch == "…":
			if index + 1 < total and text[index + 1] == "…":
				result.append({"at": index + 2, "pause": PAUSE_ELLIPSIS})
				index += 1
			else:
				result.append({"at": index + 1, "pause": PAUSE_ELLIPSIS * 0.7})
		elif ch == "—":
			if index + 1 < total and text[index + 1] == "—":
				result.append({"at": index + 2, "pause": PAUSE_DASH})
				index += 1
		elif ch in "，、；：":
			result.append({"at": index + 1, "pause": PAUSE_COMMA})
		index += 1
	return result


func _apply_grants(chunk: Dictionary) -> void:
	for raw_id in chunk.get("grants", []):
		var clue_id := str(raw_id)
		if state.grant_clue(clue_id):
			clue_granted.emit(clue_id)


func _process(delta: float) -> void:
	if not active:
		return
	if typing:
		if pause_left > 0.0:
			pause_left = maxf(0.0, pause_left - delta)
			return
		reveal_pos += chars_per_second * delta
		var total := text_label.text.length()
		var target := int(reveal_pos)
		if stop_cursor < stops.size():
			var stop: Dictionary = stops[stop_cursor]
			var at := int(stop.get("at", 0))
			if target >= at:
				target = at
				reveal_pos = float(at)
				pause_left = float(stop.get("pause", 0.0))
				stop_cursor += 1
		text_label.visible_characters = mini(target, total)
		if target >= total:
			_mark_ready()
		return
	if auto_play:
		auto_wait -= delta
		if auto_wait <= 0.0:
			_next_chunk()


func _mark_ready() -> void:
	typing = false
	pause_left = 0.0
	text_label.visible_characters = -1
	hint_label.text = "自动播放中 · 点击加速" if auto_play else "点击或按 Enter 继续"
	auto_wait = 0.9 + text_label.text.length() * 0.03


func advance() -> void:
	if not active:
		return
	if typing:
		_mark_ready()
		return
	_next_chunk()


func _next_chunk() -> void:
	chunk_index += 1
	if chunk_index >= chunks.size():
		_finish()
	else:
		_show_chunk()


func _finish() -> void:
	active = false
	visible = false
	typing = false
	var callback := done_callback
	done_callback = Callable()
	chunks.clear()
	finished.emit()
	if callback.is_valid():
		callback.call_deferred()


func _toggle_auto() -> void:
	auto_play = not auto_play
	auto_button.text = "自动 ⏸" if auto_play else "自动 ▶"
	if not active:
		return
	if auto_play and not typing:
		auto_wait = 0.5
		hint_label.text = "自动播放中 · 点击加速"
	elif not auto_play:
		hint_label.text = "点击或按 Enter 继续" if not typing else "点击显示完整文字"


func _fade_text_in() -> void:
	text_label.modulate.a = 0.55
	if _text_tween != null and _text_tween.is_valid():
		_text_tween.kill()
	_text_tween = create_tween()
	_text_tween.tween_property(text_label, "modulate:a", 1.0, 0.09)


## Scale the portrait to the frame width, anchored to the top: the head stays
## visible and the legs run behind the dialogue panel, which reads as "standing
## in the scene" instead of "a card floating above it".
func _fit_portrait() -> void:
	if portrait.texture == null:
		return
	var viewport_width := get_viewport_rect().size.x
	var frame_width := viewport_width * (1.0 - portrait_frame.anchor_left)
	if frame_width <= 1.0:
		frame_width = 460.0
	var aspect := float(portrait.texture.get_height()) / float(portrait.texture.get_width())
	var target_height := frame_width * aspect
	portrait.offset_bottom = target_height
	portrait.pivot_offset = Vector2(frame_width * 0.5, target_height)


func _pulse_portrait() -> void:
	portrait.modulate.a = 0.0
	portrait.offset_left = 26.0
	portrait.offset_right = 26.0
	portrait.scale = Vector2(1.015, 1.015)
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
	_portrait_tween = create_tween()
	_portrait_tween.set_parallel(true)
	_portrait_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_portrait_tween.tween_property(portrait, "modulate:a", 1.0, 0.18)
	_portrait_tween.tween_property(portrait, "offset_left", 0.0, 0.18)
	_portrait_tween.tween_property(portrait, "offset_right", 0.0, 0.18)
	_portrait_tween.tween_property(portrait, "scale", Vector2.ONE, 0.18)


func _input(event: InputEvent) -> void:
	if not visible or not active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if auto_button.get_global_rect().has_point(event.position):
			return
		advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		advance()
		get_viewport().set_input_as_handled()
