class_name BylineUI
extends RefCounted

## Shared visual language for all screens. Keep styling here rather than in
## individual gameplay scripts.

## Palette follows the anime art master style: deep slate-blue backgrounds,
## flat color blocks, warm cream text, and thin dark-red / slate borders.
const INK := Color("131822")
const PAPER := Color("ebe4d6")
const PAPER_DIM := Color("a6adba")
const GOLD := Color("c9a978")
const RED := Color("8f3a33")
const RED_BRIGHT := Color("c25f52")
const PANEL := Color("1b222e", 0.96)
const PANEL_SOFT := Color("242d3b", 0.92)
const BORDER := Color("3c4656")
const GREEN := Color("93b7a0")


static func install_theme(control: Control) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial Unicode MS"])
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial Unicode MS"])
	title_font.font_weight = 700
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	theme.set_font("title_font", "Label", title_font)
	control.theme = theme


static func label(text: String, size: int = 18, color: Color = PAPER) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	return result


static func title(text: String, size: int = 34) -> Label:
	var result := label(text, size, PAPER)
	result.add_theme_font_override("font", result.get_theme_font("title_font", "Label"))
	return result


static func wrapped(text: String, size: int = 18, color: Color = PAPER) -> Label:
	var result := label(text, size, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


static func style_box(bg: Color = PANEL, border: Color = BORDER, width: int = 1, radius: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


static func panel(bg: Color = PANEL, border: Color = BORDER) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", style_box(bg, border))
	return result


static func button(text: String, action: Callable = Callable(), primary: bool = false) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(0, 42)
	result.add_theme_font_size_override("font_size", 17)
	var normal := style_box(Color("5f2824") if primary else Color("2b3444"), RED_BRIGHT if primary else Color("465062"), 1)
	var hover := style_box(Color("76332c") if primary else Color("374254"), GOLD, 1)
	var pressed := style_box(Color("1f2632"), RED_BRIGHT, 1)
	var disabled := style_box(Color("202631"), Color("303846"), 1)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", hover)
	result.add_theme_stylebox_override("pressed", pressed)
	result.add_theme_stylebox_override("disabled", disabled)
	result.add_theme_color_override("font_color", PAPER)
	result.add_theme_color_override("font_hover_color", Color("fff6e4"))
	result.add_theme_color_override("font_disabled_color", Color("6b7382"))
	if action.is_valid():
		result.pressed.connect(action)
	return result


static func small_button(text: String, action: Callable = Callable(), primary: bool = false) -> Button:
	var result := button(text, action, primary)
	result.custom_minimum_size = Vector2(0, 34)
	result.add_theme_font_size_override("font_size", 15)
	return result


static func spacer(vertical: bool = false) -> Control:
	var result := Control.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not vertical else Control.SIZE_SHRINK_BEGIN
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL if vertical else Control.SIZE_SHRINK_BEGIN
	return result


static func clear_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()


static func set_full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func set_anchor_rect(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0


## Semi-transparent breathing circle used for scene investigation hotspots.
## The name only appears on hover; there is no number badge.
static func hotspot_dot(caption: String, action: Callable) -> Button:
	var dot := HotspotDot.new()
	dot.setup(caption, action)
	return dot


## Round button with an optional count badge in the corner (investigation lens).
static func badge_button(icon_text: String, count: int, action: Callable) -> Button:
	var result := button(icon_text, action)
	result.custom_minimum_size = Vector2(64, 52)
	result.size = Vector2(64, 52)
	result.focus_mode = Control.FOCUS_NONE
	result.add_theme_font_size_override("font_size", 22)
	var normal := style_box(Color("1f2836", 0.88), Color("8f3a33"), 2, 26)
	var hover := style_box(Color("2d394b", 0.96), GOLD, 2, 26)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", hover)
	if count > 0:
		var badge := label(str(count), 12, Color("fff6e4"))
		badge.name = "Badge"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var badge_style := style_box(RED_BRIGHT, Color("3a1a17"), 1, 10)
		badge_style.content_margin_left = 0
		badge_style.content_margin_right = 0
		badge_style.content_margin_top = 0
		badge_style.content_margin_bottom = 0
		badge.add_theme_stylebox_override("normal", badge_style)
		badge.anchor_left = 1.0
		badge.anchor_top = 0.0
		badge.anchor_right = 1.0
		badge.anchor_bottom = 0.0
		badge.offset_left = -22
		badge.offset_top = 2
		badge.offset_right = 0
		badge.offset_bottom = 22
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		result.add_child(badge)
	return result


class HotspotDot extends Button:
	var name_label: Label
	var pulse_tween: Tween

	func setup(caption: String, action: Callable) -> void:
		custom_minimum_size = Vector2(56, 56)
		size = Vector2(56, 56)
		text = ""
		tooltip_text = caption
		focus_mode = Control.FOCUS_NONE
		var normal := BylineUI.style_box(Color(0.80, 0.62, 0.38, 0.26), Color(0.92, 0.78, 0.52, 0.9), 2, 28)
		var hover := BylineUI.style_box(Color(0.86, 0.68, 0.40, 0.48), Color(1.0, 0.92, 0.74, 1.0), 2, 28)
		var pressed_style := BylineUI.style_box(Color(0.64, 0.44, 0.28, 0.58), Color(1.0, 0.92, 0.74, 1.0), 2, 28)
		add_theme_stylebox_override("normal", normal)
		add_theme_stylebox_override("hover", hover)
		add_theme_stylebox_override("pressed", pressed_style)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if action.is_valid():
			pressed.connect(action)
		name_label = BylineUI.label(caption, 15, Color("fff4de"))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.add_theme_color_override("font_outline_color", Color("141a24"))
		name_label.add_theme_constant_override("outline_size", 6)
		name_label.visible = false
		add_child(name_label)
		mouse_entered.connect(func(): name_label.visible = true)
		mouse_exited.connect(func(): name_label.visible = false)

	func _ready() -> void:
		name_label.position = Vector2(size.x + 8, 14)
		self_modulate.a = 0.72
		pulse_tween = create_tween().set_loops()
		pulse_tween.set_trans(Tween.TRANS_SINE)
		pulse_tween.tween_property(self, "self_modulate:a", 1.0, 0.7)
		pulse_tween.tween_property(self, "self_modulate:a", 0.5, 0.7)
