extends SceneTree

## Capture representative screens for manual layout review. Not part of gameplay.

var game: BylineMain
var output_dir := "D:/workspace/game/art/screenshots"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output_dir)
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	game = scene
	game.state.save_path = ProjectSettings.globalize_path("res://builds/test-saves/capture.json")
	DirAccess.make_dir_recursive_absolute(game.state.save_path.get_base_dir())
	await capture("01-title")

	game.state.reset_progress()
	for scene_def in game.state.data.get("scenes", []):
		var unlock_flag := str(scene_def.get("unlock", ""))
		if not unlock_flag.is_empty():
			game.state.flags[unlock_flag] = true
	game.state.flags["visited_S03"] = true
	game.state.location = "S03"
	for clue in game.state.data.get("clues", []):
		game.state.clues[clue["id"]] = true
	for deduction in game.state.data.get("deductions", []):
		if bool(deduction.get("judgeable", true)):
			game.state.deductions[deduction["id"]] = true
	game.show_map()
	await settle()
	await capture("02-map")

	game.show_scene("S03")
	await skip_dialogue()
	await settle()
	await capture("03-investigation")
	if game.current_screen.has_method("_on_move_pressed"):
		game.current_screen._on_move_pressed()
		await settle()
		await capture("03b-investigation-move")
		game.current_screen._on_move_pressed()
		await settle()
	if game.current_screen.has_method("_show_topics"):
		game.current_screen._show_topics()
		await settle()
		for i in range(12):
			await process_frame
		await capture("03c-investigation-topics")
		game.current_screen._clear_topics()
		game.current_screen.topic_open = false
		game.current_screen._apply_mode_visibility(false)
		await settle()

	game.open_notebook("clues")
	await settle()
	await capture("04-clue-notebook")
	game.close_modal()
	await settle()
	game.open_notebook("deductions")
	await settle()
	await capture("05-deduction-board")
	game.close_modal()
	await settle()

	game.state.confrontation_round = 0
	game.state.set_flag("confrontation_intro_done")
	game.show_confrontation()
	await skip_dialogue()
	await settle()
	await capture("06-confrontation")

	game.state.confrontation_done = true
	game.show_layout()
	await skip_dialogue()
	await settle()
	var layout = game.current_screen
	layout.place_card("headline", "window")
	layout.place_card("quote_left", "argument")
	layout.place_card("quote_right", "debt")
	layout.place_card("corner", "zhao_taken")
	layout.place_card("timeline", "blackout")
	await settle()
	await capture("07-layout")

	game.state.signed = true
	game.state.branch = "A"
	game.state.ending_done = true
	game.show_ending()
	await settle()
	await capture("08-ending")
	print("Screenshots saved to ", output_dir)
	quit(0)


func settle() -> void:
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw


func skip_dialogue() -> void:
	for i in range(200):
		if not game.dialogue.visible and not game.dialogue.active:
			await settle()
			return
		game.dialogue.advance()
		await process_frame


func capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := output_dir + "/" + file_name + ".png"
	var error := image.save_png(path)
	if error != OK:
		push_error("Unable to save screenshot %s: %d" % [path, error])
	else:
		print("captured ", path, " ", image.get_size())
