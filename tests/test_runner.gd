extends SceneTree

const UIAudit = preload("res://tests/ui_audit.gd")

## Headless integration test. It drives the real dialogue and screen scripts,
## not just the pure state helpers. Uses a dedicated user:// save file.

var game: BylineMain
var failures: Array[String] = []
var checks := 0
var checked_deferred_flag := false


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("TEST FAILED: " + message)


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	game = scene
	game.state.save_path = ProjectSettings.globalize_path("res://builds/test-saves/chapter01.json")
	DirAccess.make_dir_recursive_absolute(game.state.save_path.get_base_dir())
	if FileAccess.file_exists(game.state.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.state.save_path))
	game.new_game()
	await process_frame
	await exhaust_dialogue()
	check(game.state.has_clue("D01"), "S01 intro should grant D01")
	check(game.current_screen.name != "", "S01 should transition to a screen")
	check(game.state.current_scene == "map", "S01 intro should return to the world map, got %s" % game.state.current_scene)
	check(game.current_screen.has_method("_build_cards"), "S01 intro should instantiate the map screen")
	audit_ui("map after prologue")

	await survey_all_scenes()
	check(game.state.clues.size() == 24, "Before confrontation there should be 24 clues, got %d" % game.state.clues.size())
	check(not game.state.has_clue("E08"), "E08 must not be available before confrontation")

	check(game.state.deductions.size() == 8,
		"All eight deductions should auto-combine during investigation, got %d" % game.state.deductions.size())
	for index in range(1, 9):
		check(game.state.has_deduction("DED%02d" % index),
			"Deduction DED%02d should auto-combine without manual pairing" % index)
	check(game.state.combine_clues("E01", "E02").is_empty(), "Unrelated clues must not combine")
	check(game.state.gate_ready(), "All four gate deductions should be ready")

	game.open_notebook("clues")
	await wait_rebuild()
	check(game.active_modal != null, "Clue notebook should open")
	audit_ui("clue notebook")
	game.close_modal()
	await process_frame
	game.open_notebook("deductions")
	await wait_rebuild()
	check(game.active_modal != null, "Deduction board should open")
	audit_ui("deduction notebook")
	game.close_modal()
	await process_frame

	await test_confrontation()
	check(game.state.confrontation_done, "Confrontation should finish")
	check(game.state.rescued, "Third mistake should trigger Chen rescue")
	check(game.state.mistakes == 3, "Test should record exactly three mistakes")

	var saved_clues := game.state.clues.size()
	game.state.save_game()
	var loaded := BylineState.new()
	loaded.save_path = game.state.save_path
	check(loaded.load_game(), "Save should load")
	check(loaded.clues.size() == saved_clues, "Loaded clue count should match")
	check(loaded.confrontation_done, "Loaded confrontation state should match")
	check(loaded.deductions.size() == 8, "Loaded deductions should match")

	# 旧版手动组合存档：线索齐、推论为空，读档时应自动补齐，避免卡死。
	var legacy_path := ProjectSettings.globalize_path("res://builds/test-saves/legacy.json")
	var legacy := BylineState.new()
	legacy.save_path = legacy_path
	for clue_id in game.state.clues.keys():
		legacy.clues[str(clue_id)] = true
	legacy.save_game()
	var legacy_loaded := BylineState.new()
	legacy_loaded.save_path = legacy_path
	check(legacy_loaded.load_game(), "Legacy save should load")
	check(legacy_loaded.deductions.size() == 8,
		"Legacy save without deductions should auto-combine on load, got %d" % legacy_loaded.deductions.size())

	await test_layout_and_ending()

	print("TEST CHECKS: %d; FAILURES: %d" % [checks, failures.size()])
	if failures.is_empty():
		print("ALL CHAPTER01 INTEGRATION TESTS PASSED")
		quit(0)
	else:
		for failure in failures:
			print(" - " + failure)
		quit(1)


func survey_all_scenes() -> void:
	for pass_index in range(2):
		for scene_number in range(2, 11):
			var scene_id := "S%02d" % scene_number
			if scene_id == "S10" and not game.state.second_visit_unlocked():
				continue
			if pass_index == 0 and scene_id == "S10":
				continue
			game.show_scene(scene_id)
			await process_frame
			await exhaust_dialogue()
			var scene_data := game.state.scene_def(scene_id)
			for action in scene_data.get("interactions", []) + scene_data.get("topics", []):
				if game.state.action_is_done(action):
					continue
				var requirements: Dictionary = action.get("requires", {})
				if not game.state.requirements_met(requirements):
					continue
				var screen = game.current_screen
				if screen == null or not screen.has_method("_start_action"):
					check(false, "Investigation screen missing for " + scene_id)
					continue
				if not checked_deferred_flag:
					checked_deferred_flag = true
					var before_clues := game.state.clues.size()
					screen._start_action(action)
					check(not bool(game.state.flags.get(str(action.get("flag", "")), false)),
						"Action completion flag must wait until dialogue finishes: %s" % action.get("id", ""))
					await exhaust_dialogue()
					check(game.state.action_is_done(action), "Finished action should be marked done: " + str(action.get("id", "")))
					if not action.get("grants", []).is_empty():
						check(game.state.clues.size() >= before_clues, "Action rewards should be preserved")
				else:
					screen._start_action(action)
					await process_frame
					await exhaust_dialogue()
				await wait_rebuild()
			audit_ui("%s after actions" % scene_id)
			var remaining: Array = []
			for action in scene_data.get("interactions", []) + scene_data.get("topics", []):
				if bool(action.get("once", true)) and not game.state.action_is_done(action):
					remaining.append(str(action.get("id", "")))
			check(remaining.is_empty(), "%s has unfinished one-time actions: %s" % [scene_id, ", ".join(remaining)])
	game.show_map()
	await process_frame
	audit_ui("map after survey")


func exhaust_dialogue() -> void:
	for i in range(300):
		if not game.dialogue.visible and not game.dialogue.active:
			await process_frame
			return
		game.dialogue.advance()
		await process_frame
	check(false, "Dialogue did not finish within 300 advances")


func wait_rebuild() -> void:
	await process_frame
	await process_frame
	await process_frame


func find_button(root: Node, button_text: String) -> Button:
	for raw_node in root.find_children("*", "Button", true, false):
		var button: Button = raw_node
		if button.text == button_text:
			return button
	return null


func _escape_key() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


func audit_ui(context: String) -> void:
	var roots: Array[Control] = []
	if game.current_screen != null:
		roots.append(game.current_screen)
	if game.active_modal != null:
		roots.append(game.active_modal)
	for root in roots:
		var issues: Array = UIAudit.violations(root)
		for issue in issues:
			check(false, "UI [%s] %s" % [context, issue])


func select_evidence(entry_id: String) -> void:
	var screen = game.current_screen
	screen._open_picker()
	await process_frame
	var modal = game.active_modal
	var picker = null
	for child in modal.get_children():
		if child.has_method("_select"):
			picker = child
			break
	check(picker != null, "Evidence picker should open")
	if picker == null:
		return
	picker._select(entry_id)
	await process_frame
	await exhaust_dialogue()
	await wait_rebuild()


func test_confrontation() -> void:
	game.show_confrontation()
	await process_frame
	await exhaust_dialogue()
	await wait_rebuild()
	audit_ui("confrontation round 1")

	# CN01: two wrong answers exercise confidence loss without game over.
	await select_evidence("T01")
	check(game.state.confrontation_round == 0, "Wrong CN01 evidence must keep round open")
	await select_evidence("T01")
	check(game.state.confidence == 1, "Two mistakes should leave one confidence pip")
	await select_evidence("E02")
	check(game.state.confrontation_round == 1, "Correct E02 should advance to CN02")

	# CN02: premature evidence does not cost confidence; both asks grant E08.
	await select_evidence("T10")
	check(game.state.mistakes == 2, "Premature CN02 selection must not cost confidence")
	var asks: Array = game.current_screen.rounds[1].get("asks", [])
	for ask in asks:
		var ask_id := str(ask["id"])
		if ask_id == "ask_eight_visits":
			game.state.save_game()
		game.current_screen._ask(ask)
		await process_frame
		if ask_id == "ask_eight_visits":
			var interrupted := BylineState.new()
			interrupted.save_path = game.state.save_path
			check(interrupted.load_game(), "Pre-ask save should be readable")
			check(not interrupted.asked.has(ask_id), "Ask completion must not be persisted before its dialogue finishes")
			check(not interrupted.has_clue("E08"), "E08 must not be persisted before its dialogue line is shown")
		await exhaust_dialogue()
		await wait_rebuild()
		check(game.state.asked.has(ask["id"]), "Ask should be recorded: " + ask["id"])
	check(game.state.has_clue("E08"), "Second CN02 ask should grant E08")
	await select_evidence("T10")
	check(game.state.rescued and game.state.confidence == 1, "Zero confidence should be rescued to one")
	check(game.state.confrontation_round == 1, "Wrong CN02 evidence must not advance")
	await select_evidence("E08")
	check(game.state.confrontation_round == 2, "Correct E08 should advance to CN03")

	var cinematic_screen = game.current_screen
	cinematic_screen._play_cinematic(cinematic_screen.rounds[2])
	await process_frame
	await exhaust_dialogue()
	await wait_rebuild()
	check(game.state.confrontation_round == 3, "CN03 cinematic should advance automatically")
	audit_ui("confrontation cinematic")
	await select_evidence("DED02")
	await exhaust_dialogue()
	await wait_rebuild()
	check(game.state.confrontation_done, "CN04 DED02 should finish confrontation")
	check(not game.modal_dismissable, "Confrontation result must use its explicit continue button")
	game._unhandled_key_input(_escape_key())
	check(game.active_modal != null, "Esc must not dismiss the confrontation result")
	audit_ui("confrontation result")
	var layout_button := find_button(game.active_modal, "回报社拼版面")
	check(layout_button != null, "Confrontation result should have a continue button")
	if layout_button:
		layout_button.pressed.emit()
	await wait_rebuild()
	check(game.state.current_scene == "S12", "Result continue button should route to layout")


func test_layout_and_ending() -> void:
	if game.state.current_scene != "S12" or game.current_screen == null \
			or not game.current_screen.has_method("_confirm_signature"):
		game.show_layout()
	await process_frame
	await exhaust_dialogue()
	await wait_rebuild()
	var screen = game.current_screen
	screen.place_card("headline", "window")
	screen.place_card("quote_left", "alcohol")
	screen.place_card("quote_right", "register")
	screen.place_card("corner", "zhao_taken")
	screen.place_card("timeline", "blackout")
	check(str(game.state.layout_slots.get("headline", "")) == "window", "Window should be accepted in headline")
	check(str(game.state.layout_slots.get("quote_right", "")) == "", "Register should be rejected by quote slot")
	check(not game.state.layout_slots.has("quote_right"), "Invalid slot must not silently accept a card")
	check(str(game.state.layout_slots.get("timeline", "")) == "blackout", "Blackout should be accepted in timeline")
	check(game.state.layout_slots.size() == 4, "Four valid placements should remain")
	check(game.state.evaluate_layout() == "B", "Restrained separated layout should be branch B")
	screen.selected_slot = "corner"
	screen._remove_selected_slot()
	check(not game.state.layout_slots.has("corner"), "Remove should clear the selected corner slot")
	check(str(game.state.layout_slots.get("headline", "")) == "window", "Removing corner must not clear headline")
	screen.place_card("corner", "zhao_taken")
	var suggestive_index := -1
	for index in screen.subtitle_option.item_count:
		if str(screen.subtitle_option.get_item_metadata(index)) == "subtitle_neighbor":
			suggestive_index = index
	check(suggestive_index >= 0, "Data-driven suggestive subtitle should appear in the dropdown")
	if suggestive_index >= 0:
		screen.subtitle_option.select(suggestive_index)
		screen.subtitle_option.item_selected.emit(suggestive_index)
		check(game.state.evaluate_layout() == "A", "Selected suggestive subtitle should trigger branch A")
		var neutral_index := 0
		for index in screen.subtitle_option.item_count:
			if str(screen.subtitle_option.get_item_metadata(index)) == "subtitle_doubts":
				neutral_index = index
		screen.subtitle_option.select(neutral_index)
		screen.subtitle_option.item_selected.emit(neutral_index)
		check(game.state.evaluate_layout() == "B", "Neutral subtitle should return to branch B")
	audit_ui("layout")

	# Continue must recreate the S12 screen and preserve every placed card.
	game.state.save_game()
	game.continue_game()
	await wait_rebuild()
	check(game.state.current_scene == "S12", "Continue after confrontation should recreate layout")
	check(game.current_screen.has_method("_confirm_signature"), "Continue should show the layout screen")
	screen = game.current_screen
	check(game.state.layout_slots.size() == 4, "Layout slots should survive save/load")
	screen._open_signing()
	await wait_rebuild()
	audit_ui("signing modal")
	var signature_error := BylineUI.label("")
	screen._confirm_signature("陈叔", signature_error)
	check(not game.state.signed, "Wrong protagonist name must not sign the article")
	screen._confirm_signature("沈砚", signature_error)
	await process_frame
	check(game.state.signed and game.state.branch == "B", "Signing should lock branch B")
	await exhaust_dialogue()
	await exhaust_dialogue()
	await wait_rebuild()
	check(game.state.ending_done, "Branch B ending and common coda should complete")
	audit_ui("ending B summary")
	game._unhandled_key_input(_escape_key())
	check(game.active_modal != null, "Esc must not dismiss the ending summary")
	var title_button := find_button(game.active_modal, "回到标题")
	check(title_button != null, "Ending summary should have a return-to-title button")
	if title_button:
		title_button.pressed.emit()
	await wait_rebuild()
	check(game.state.current_scene == "title", "Ending button should return to title")
	check(game.current_screen.has_method("_on_new_game"), "Title screen should be recreated")

	# Exercise the A rule independently and replay the A ending screen.
	game.state.layout_slots.clear()
	game.state.branch = ""
	game.state.layout_slots["headline"] = "zhao_taken"
	check(game.state.evaluate_layout() == "A", "Zhao in headline should trigger branch A")
	game.state.branch = "A"
	game.state.ending_done = false
	game.show_ending()
	await process_frame
	await exhaust_dialogue()
	await exhaust_dialogue()
	await wait_rebuild()
	check(game.state.ending_done, "Branch A ending and common coda should complete")
	audit_ui("ending A summary")
	game.close_modal()
