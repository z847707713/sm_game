extends PanelContainer

## 顶部线索通知卡：线索入档 / 线索指向 / 对话确认解锁地点。
## 深灰蓝档案底 + 左侧色条 + 自绘线描图标，与采访本、命令栏同一套视觉语言。

const KIND_CLUE := "clue"
const KIND_DESTINATION := "destination"
const KIND_UNLOCKED := "unlocked"

var kind := KIND_CLUE
var accent := BylineUI.GOLD
var card_style: StyleBoxFlat


static func make(kind_: String, overline: String, headlines: Array, subtitle: String = "") -> PanelContainer:
	var card = new()
	card._build(kind_, overline, headlines, subtitle)
	return card


func _build(kind_: String, overline: String, headlines: Array, subtitle: String) -> void:
	kind = kind_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(440, 0)
	var bg := Color("18202c", 0.97)
	var border := Color("465062")
	match kind:
		KIND_CLUE:
			accent = BylineUI.RED_BRIGHT
			border = Color("6b3b36")
		KIND_DESTINATION:
			accent = BylineUI.GOLD
			border = Color(0.79, 0.66, 0.47, 0.62)
		KIND_UNLOCKED:
			accent = BylineUI.GREEN
			border = Color(0.58, 0.72, 0.63, 0.55)
	card_style = BylineUI.style_box(bg, border, 1, 4)
	card_style.content_margin_left = 12
	card_style.content_margin_right = 18
	card_style.content_margin_top = 10
	card_style.content_margin_bottom = 12
	card_style.shadow_color = Color(0, 0, 0, 0.42)
	card_style.shadow_size = 8
	card_style.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override("panel", card_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(3, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_style := BylineUI.style_box(accent, accent, 0, 2)
	bar_style.content_margin_left = 0
	bar_style.content_margin_right = 0
	bar_style.content_margin_top = 0
	bar_style.content_margin_bottom = 0
	bar.add_theme_stylebox_override("panel", bar_style)
	row.add_child(bar)

	var icon := BylineNoticeIcon.new()
	icon.setup(kind, accent)
	row.add_child(icon)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 2)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)
	var overline_label := BylineUI.label(overline, 12, accent)
	overline_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(overline_label)
	var title_size := 21 if kind == KIND_DESTINATION else 18
	for raw_line in headlines:
		var line_text := str(raw_line)
		if line_text.is_empty():
			continue
		var headline := BylineUI.title(line_text, title_size)
		headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		headline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_box.add_child(headline)
	if not subtitle.is_empty():
		var sub := BylineUI.label(subtitle, 13, BylineUI.PAPER_DIM)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_box.add_child(sub)


## 入场时让边框亮一下，提示「有新东西」。
func flash() -> void:
	if card_style == null:
		return
	var base := card_style.border_color
	var bright := Color(accent.r, accent.g, accent.b, 0.95)
	card_style.border_color = bright
	var tween := create_tween()
	tween.tween_method(func(color: Color): card_style.border_color = color, bright, base, 0.9).set_trans(Tween.TRANS_SINE)


## 通知卡左侧的线描图标（折角档案页 / 指向箭头 / 地点图钉）。
class BylineNoticeIcon extends Control:
	var kind := "clue"
	var ink := BylineUI.GOLD

	func setup(kind_: String, color: Color) -> void:
		kind = kind_
		ink = color
		custom_minimum_size = Vector2(40, 40)
		size = Vector2(40, 40)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y) / 32.0
		var center := Vector2(16, 16) * s
		draw_circle(center, 14.0 * s, Color(ink.r, ink.g, ink.b, 0.10))
		draw_arc(center, 14.0 * s, 0.0, TAU, 36, Color(ink.r, ink.g, ink.b, 0.55), 1.4 * s, true)
		match kind:
			"clue":
				var page := PackedVector2Array([
					Vector2(10, 8) * s, Vector2(19, 8) * s, Vector2(22, 11) * s,
					Vector2(22, 24) * s, Vector2(10, 24) * s, Vector2(10, 8) * s,
				])
				draw_polyline(page, ink, 1.6 * s, true)
				draw_polyline(PackedVector2Array([
					Vector2(19, 8) * s, Vector2(19, 11) * s, Vector2(22, 11) * s,
				]), ink, 1.4 * s, true)
				draw_line(Vector2(13, 16) * s, Vector2(19.5, 16) * s, ink, 1.3 * s, true)
				draw_line(Vector2(13, 20) * s, Vector2(17, 20) * s, ink, 1.3 * s, true)
			"destination":
				draw_circle(Vector2(10, 22) * s, 2.2 * s, ink)
				draw_line(Vector2(10, 22) * s, Vector2(21.5, 10.5) * s, ink, 2.0 * s, true)
				draw_polyline(PackedVector2Array([
					Vector2(15.5, 10.5) * s, Vector2(21.5, 10.5) * s, Vector2(21.5, 16.5) * s,
				]), ink, 2.0 * s, true)
			"unlocked":
				draw_arc(Vector2(16, 13) * s, 6.0 * s, PI, TAU, 20, ink, 1.8 * s, true)
				draw_line(Vector2(10, 13) * s, Vector2(16, 25) * s, ink, 1.8 * s, true)
				draw_line(Vector2(22, 13) * s, Vector2(16, 25) * s, ink, 1.8 * s, true)
				draw_circle(Vector2(16, 13) * s, 2.2 * s, ink)
