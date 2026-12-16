extends Control

var game: BylineMain
var grid: GridContainer


func _ready() -> void:
	BylineUI.set_full_rect(self)
	var bg := TextureRect.new()
	bg.texture = BylineArt.background("S02_gate")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.34, 0.32, 0.29, 1)
	BylineUI.set_full_rect(bg)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.055, 0.045, 0.035, 0.55)
	BylineUI.set_full_rect(shade)
	add_child(shade)
	add_child(game.make_top_bar("采访地图", "建设路小区 · 夜间调查", false))

	var objective := BylineUI.panel(Color("211b15", 0.95), Color("6b573e"))
	objective.anchor_left = 0.025
	objective.anchor_right = 0.975
	objective.offset_top = 88
	objective.offset_bottom = 146
	add_child(objective)
	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override("separation", 18)
	objective.add_child(objective_row)
	objective_row.add_child(BylineUI.label("当前方向", 15, BylineUI.GOLD))
	var goal := BylineUI.wrapped(_goal_text(), 17)
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	objective_row.add_child(goal)
	if not game.state.gate_ready():
		var missing_count := game.state.missing_gate().size()
		objective_row.add_child(BylineUI.small_button("推理板 · 缺 %d" % missing_count, func(): game.open_notebook("deductions")))
	else:
		objective_row.add_child(BylineUI.label("证据链已齐", 15, BylineUI.GREEN))

	var scroll := ScrollContainer.new()
	scroll.anchor_left = 0.025
	scroll.anchor_right = 0.975
	scroll.anchor_top = 0.0
	scroll.anchor_bottom = 1.0
	scroll.offset_top = 158
	scroll.offset_bottom = -20
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	_build_cards()


func _goal_text() -> String:
	var state: BylineState = game.state
	if not state.second_visit_unlocked():
		return "先走访门卫、居民与修车摊；五楼窗台和死者照片的异常还没有解释。"
	if not state.gate_ready():
		return "把采访本里的线索放上推理板。关键推论还差 %d 条；卡住时可让陈叔提示。" % state.missing_gate().size()
	if not state.confrontation_done:
		return "四条关键推论已经成立。去街角小饭馆见钱进，别急着把所有牌一次打完。"
	if not state.signed:
		return "回到报社拼版面。卡片摆放和标题选择，会决定读者如何理解这起案子。"
	return "去报社后巷，看看那篇报道留下了什么。"


func _build_cards() -> void:
	for scene in game.state.available_map_scenes():
		grid.add_child(_scene_card(scene))


func _scene_card(scene: Dictionary) -> Control:
	var scene_id := str(scene["id"])
	var unlocked := game.state.scene_unlocked(scene_id)
	var is_confrontation := scene_id == "S11"
	if is_confrontation:
		unlocked = true
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 218)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", BylineUI.style_box(Color("251f19", 0.97), Color("574836")))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	card.add_child(vbox)

	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(0, 108)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture = BylineArt.background(str(scene.get("background", "")))
	image.modulate = Color(0.72, 0.69, 0.62, 1) if unlocked else Color(0.28, 0.27, 0.25, 1)
	image.clip_contents = true
	vbox.add_child(image)
	var title := BylineUI.label(str(scene.get("title", scene_id)), 17, BylineUI.PAPER if unlocked else Color("807568"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)
	var status := _scene_status(scene, unlocked)
	var status_label := BylineUI.label(status, 12, BylineUI.PAPER_DIM if unlocked else Color("8d6c58"))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.y = 30
	vbox.add_child(status_label)
	var button_text := "前往" if unlocked else "未解锁"
	if scene_id == "S11" and not game.state.gate_ready():
		button_text = "陈叔：链子还断着"
	elif scene_id == "S12":
		button_text = "回报社拼版"
	elif scene_id == "S13":
		button_text = "前往巷口"
	var confrontation_closed := scene_id == "S11" and game.state.confrontation_done
	var button := BylineUI.small_button(button_text, func(): game.show_scene(scene_id), scene_id in ["S11", "S12"] and unlocked and not confrontation_closed)
	button.disabled = (not unlocked and scene_id != "S11") or confrontation_closed
	vbox.add_child(button)
	return card


func _scene_status(scene: Dictionary, unlocked: bool) -> String:
	var scene_id := str(scene["id"])
	if not unlocked:
		return game.state.scene_lock_hint(scene_id)
	if scene_id == "S11":
		if game.state.confrontation_done:
			return "对质已经结束。"
		return "关键推论 %d / 4；借条要在追问中获得。" % (4 - game.state.missing_gate().size())
	if scene_id == "S12":
		return "版面即因果；署名之前再想一想。"
	if scene_id == "S13":
		return "三周后的巷口。"
	var total := 0
	var done := 0
	for action in scene.get("interactions", []):
		total += 1
		if game.state.action_is_done(action):
			done += 1
	for topic in scene.get("topics", []):
		total += 1
		if game.state.action_is_done(topic):
			done += 1
	if total == 0:
		return "可复查现场。"
	if done == total:
		return "话题与调查已完成；仍可复查。"
	return "已完成 %d / %d 项调查与话题。" % [done, total]
