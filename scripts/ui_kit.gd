class_name BylineUI
extends RefCounted

## Shared visual language for all screens. Keep styling here rather than in
## individual gameplay scripts.

const INK := Color("17130f")
const PAPER := Color("d8c39a")
const PAPER_DIM := Color("b8a582")
const GOLD := Color("c7a15b")
const RED := Color("8e3d32")
const RED_BRIGHT := Color("b95747")
const PANEL := Color("241e18", 0.96)
const PANEL_SOFT := Color("30271f", 0.92)
const GREEN := Color("9daf86")


static func install_theme(control: Control) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Arial Unicode MS"])
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["KaiTi", "STKaiti", "SimSun", "Noto Serif CJK SC"])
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


static func style_box(bg: Color = PANEL, border: Color = Color("594936"), width: int = 1, radius: int = 5) -> StyleBoxFlat:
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


static func panel(bg: Color = PANEL, border: Color = Color("594936")) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", style_box(bg, border))
	return result


static func button(text: String, action: Callable = Callable(), primary: bool = false) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(0, 42)
	result.add_theme_font_size_override("font_size", 17)
	var normal := style_box(Color("493226") if primary else Color("332a22"), RED if primary else Color("65523d"), 1)
	var hover := style_box(Color("63402e") if primary else Color("44372b"), GOLD, 1)
	var pressed := style_box(Color("2a211a"), RED_BRIGHT, 1)
	var disabled := style_box(Color("28231e"), Color("423a31"), 1)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", hover)
	result.add_theme_stylebox_override("pressed", pressed)
	result.add_theme_stylebox_override("disabled", disabled)
	result.add_theme_color_override("font_color", PAPER)
	result.add_theme_color_override("font_hover_color", Color("fff0cd"))
	result.add_theme_color_override("font_disabled_color", Color("756b5e"))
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
