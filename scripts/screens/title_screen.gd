extends Control

var game: BylineMain


func _ready() -> void:
	BylineUI.set_full_rect(self)
	var bg := TextureRect.new()
	bg.texture = BylineArt.background("S01_newsroom")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.52, 0.48, 0.42, 1)
	BylineUI.set_full_rect(bg)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.055, 0.043, 0.032, 0.62)
	BylineUI.set_full_rect(shade)
	add_child(shade)

	var margin := MarginContainer.new()
	BylineUI.set_full_rect(margin)
	margin.add_theme_constant_override("margin_left", 90)
	margin.add_theme_constant_override("margin_right", 90)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)
	vbox.add_child(BylineUI.spacer(true))
	var kicker := BylineUI.label("BYLINE  /  序章", 16, BylineUI.GOLD)
	vbox.add_child(kicker)
	var title := BylineUI.title("署  名", 76)
	vbox.add_child(title)
	vbox.add_child(BylineUI.label("豆腐块", 30, BylineUI.PAPER_DIM))
	var rule := HSeparator.new()
	rule.custom_minimum_size.y = 24
	vbox.add_child(rule)
	var description := BylineUI.wrapped(
		"2003 年，晚报实习记者沈砚的第一篇报道。\n结论是别人下的，现场要自己看。",
		19,
		BylineUI.PAPER_DIM
	)
	description.custom_minimum_size.x = 560
	vbox.add_child(description)
	vbox.add_child(BylineUI.spacer(true))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(buttons)
	var new_button := BylineUI.button("新的报道", _on_new_game, true)
	new_button.custom_minimum_size = Vector2(190, 50)
	buttons.add_child(new_button)
	var continue_button := BylineUI.button("继续采访", game.continue_game)
	continue_button.custom_minimum_size = Vector2(190, 50)
	continue_button.disabled = not game.state.has_save()
	buttons.add_child(continue_button)
	var quit_button := BylineUI.button("退出", func(): get_tree().quit())
	quit_button.custom_minimum_size = Vector2(110, 50)
	buttons.add_child(quit_button)
	vbox.add_child(BylineUI.label("鼠标点击 / Enter 推进对话 · N 采访本 · R 推理板 · M 地图", 13, Color("8f8373")))


func _on_new_game() -> void:
	if game.state.has_save():
		var center := CenterContainer.new()
		BylineUI.set_full_rect(center)
		var panel := BylineUI.panel()
		panel.custom_minimum_size = Vector2(470, 210)
		center.add_child(panel)
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 16)
		panel.add_child(vbox)
		vbox.add_child(BylineUI.title("重新开始？", 26))
		vbox.add_child(BylineUI.wrapped("现有自动存档会在新流程中被覆盖。建议先继续采访确认进度。", 17))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 10)
		vbox.add_child(row)
		row.add_child(BylineUI.small_button("取消", game.close_modal))
		row.add_child(BylineUI.small_button("重新开始", func(): game.close_modal(); game.new_game(), true))
		game.open_modal(center)
	else:
		game.new_game()
