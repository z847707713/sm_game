extends Control

var game: BylineMain
var busy := false
var top_bar: Control


func _ready() -> void:
	BylineUI.set_full_rect(self)
	var bg := TextureRect.new()
	bg.texture = BylineArt.background("S13_alley")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.62, 0.58, 0.51, 1)
	BylineUI.set_full_rect(bg)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.35)
	BylineUI.set_full_rect(shade)
	add_child(shade)
	top_bar = game.make_top_bar(
		"S13 · 巷口余波",
		"分支 %s · 赵志刚已离开本市" % ("A" if game.state.branch == "A" else "B"),
		false
	)
	add_child(top_bar)
	if game.state.ending_done:
		_show_summary()
	else:
		_play_ending()


func set_dialogue_active(active: bool) -> void:
	if top_bar != null and is_instance_valid(top_bar):
		top_bar.visible = not active


func _play_ending() -> void:
	if busy:
		return
	busy = true
	var ending: Dictionary = game.state.data.get("ending", {})
	var branch_lines: Array = ending.get(game.state.branch, ending.get("B", []))
	game.play_lines(branch_lines, func():
		game.play_lines(ending.get("common", []), func():
			busy = false
			game.state.ending_done = true
			game.state.save_game()
			_show_summary()
		)
	)


func _show_summary() -> void:
	var total_clues: int = game.state.data.get("clues", []).size()
	var total_deductions: int = game.state.data.get("deductions", []).size()
	var center := CenterContainer.new()
	BylineUI.set_full_rect(center)
	var panel := BylineUI.panel(Color("1d1813", 0.98), Color("806849"))
	panel.custom_minimum_size = Vector2(640, 520)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 11)
	panel.add_child(vbox)
	vbox.add_child(BylineUI.label("序章 完", 16, BylineUI.GOLD))
	vbox.add_child(BylineUI.title("豆腐块", 40))
	var branch_text := "A · 字是真的，摆在一起，假了。" if game.state.branch == "A" else "B · 没有冤枉谁，也没有人看见。"
	vbox.add_child(BylineUI.wrapped(branch_text, 20, BylineUI.PAPER))
	vbox.add_child(HSeparator.new())
	vbox.add_child(BylineUI.label("线索收集：%d / %d" % [game.state.clues.size(), total_clues], 16, BylineUI.PAPER_DIM))
	vbox.add_child(BylineUI.label("推论成立：%d / %d" % [game.state.deductions.size(), total_deductions], 16, BylineUI.PAPER_DIM))
	vbox.add_child(BylineUI.label(
		"对质评价：%s · 出示失误 %d 次 · 判断失误 %d 次 · 提示 %d 次" % [
			game.state.confrontation_grade(),
			game.state.present_mistakes,
			game.state.judge_mistakes,
			game.state.hints_used,
		],
		16,
		BylineUI.PAPER_DIM
	))
	vbox.add_child(BylineUI.label("署名：本报记者 %s" % game.state.reporter_name, 16, BylineUI.PAPER_DIM))
	vbox.add_child(BylineUI.wrapped("共同伏笔：旧厂徽背面刻着“某厂 · 1985”。赵志刚已离开本市；陈叔抽屉里那摞没发出的稿子仍在。", 14, BylineUI.GOLD))
	vbox.add_child(BylineUI.spacer())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	row.add_child(BylineUI.small_button("回到标题", func():
		game.state.save_game()
		game.show_title()
	, true))
	game.open_modal(center, false)
