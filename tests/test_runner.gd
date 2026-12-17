extends SceneTree

const UIAudit = preload("res://tests/ui_audit.gd")

## Headless integration test for the v2.0 prologue flow:
## S01 dialogue -> map -> exits/travel -> S03 unlock -> investigation with
## hotspot/fog rules -> deduction judgment/cross-out -> gate -> sentence-based
## confrontation -> layout -> A/B endings.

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
	await settle()
	check(game.state.has_clue("D01"), "S01 intro should grant D01")
	check(game.state.current_scene == "map", "S01 intro should return to the map, got %s" % game.state.current_scene)
	check(game.state.scene_unlocked("S03"), "S01 last line should unlock S03")
	check(game.state.scene_unlocked("S03"), "S03 must be reachable after prologue")
	check(not game.state.scene_unlocked("S05"), "S05 must still be locked before asking Liu")
	check(game.current_screen != null and game.current_screen.has_method("_travel_to"),
		"S01 intro should instantiate the map screen")
	audit_ui("map after prologue")

	# Travel via the map from S01 to S03: transition narration then entry dialogue.
	game.travel_to("S03")
	await settle()
	await wait_rebuild()
	check(game.state.current_scene == "S03", "Map travel should reach S03, got %s" % game.state.current_scene)
	check(game.state.location == "S03", "Location should follow travel")
	check(game.state.scene_unlocked("S05") and game.state.scene_unlocked("S07") and game.state.scene_unlocked("S08"),
		"S03 entry should unlock S05/S07/S08")
	check(game.state.scene_unlocked("S04"), "S03 entry should unlock S04")
	check(not game.state.scene_unlocked("S09"), "S09 should wait for the window-safety topic")
	var s03_screen = game.current_screen
	check(s03_screen.has_method("_start_action"), "S03 should use the investigation screen")
	if s03_screen.has_method("_rebuild_exits"):
		check(s03_screen.exit_buttons.has("S05") and s03_screen.exit_buttons.has("S04"),
			"S03 exit bar should list unlocked exits")
		check(not s03_screen.exit_buttons.has("S09"), "Locked S09 must not appear in the exit bar")
	if s03_screen.has_method("_on_move_pressed"):
		check(s03_screen.action_cards.has("talk") and s03_screen.action_cards.has("lens") and s03_screen.action_cards.has("move"),
			"S03 should show the three bottom action cards (对话 / 调查 / 移动)")
		check(s03_screen.action_dock != null and is_instance_valid(s03_screen.action_dock),
			"S03 should draw the ink command dock behind the action tabs")
		check(not s03_screen.exit_bar.visible, "Exit bar should stay collapsed before the player presses 移动")
		s03_screen._on_move_pressed()
		check(s03_screen.exit_bar.visible, "Pressing 移动 should reveal the exit bar")
		s03_screen._on_move_pressed()
		check(not s03_screen.exit_bar.visible, "Pressing 移动 again should collapse the exit bar")
		s03_screen._show_topics()
		var expected_topics: int = mini(3, s03_screen._available_topics(s03_screen.npc).size())
		check(expected_topics > 0 and s03_screen.topic_layer.visible
				and s03_screen.topic_layer.get_child_count() == expected_topics,
			"S03 dialogue topics should render as stacked option bars")
		var topics_rect: Rect2 = s03_screen.topic_layer.get_global_rect()
		var dock_rect: Rect2 = s03_screen.action_dock.get_global_rect()
		check(topics_rect.end.y <= dock_rect.position.y + 1.0,
			"Topic options should sit above the command dock (%.1f <= %.1f)" % [topics_rect.end.y, dock_rect.position.y])
		s03_screen._clear_topics()
		s03_screen.topic_open = false
		s03_screen._apply_mode_visibility(false)
		var pr: Rect2 = s03_screen.portrait_rect.get_global_rect()
		check(pr.size.y >= 900.0, "S03 portrait should be an enlarged upper-body crop, got %.1f" % pr.size.y)
		check(pr.position.y <= 1.0 and is_equal_approx(s03_screen.portrait_frame.anchor_bottom, 1.0),
			"S03 portrait should start at the top and run to the bottom edge, pos=%.1f" % pr.position.y)
		check(s03_screen.portrait_frame.clip_contents, "S03 portrait should only clip at the screen edge")
	audit_ui("S03 after entry")

	# S10a before E03: a deliberate empty run.
	game.travel_to("S10a")
	await settle()
	await wait_rebuild()
	check(game.state.current_scene == "S10a", "S03 exit should reach S10a")
	var s10a_screen = game.current_screen
	check(s10a_screen.has_method("_remaining_interactions"), "S10a should use investigation screen")
	if s10a_screen.has_method("_remaining_interactions"):
		check(s10a_screen._remaining_interactions().is_empty(),
			"S10a should be a white run before E03: power_record must stay hidden")
	check(not game.state.has_clue("E10"), "E10 cannot be obtained before E03")
	audit_ui("S10a white run")
	game.travel_to("S03")
	await settle()
	await wait_rebuild()
	check(game.state.current_scene == "S03", "S10a exit should return to S03")

	# S03 interactions and topics.
	await solve_scene("S03")
	check(game.state.has_clue("E01") and game.state.has_clue("E02") and game.state.has_clue("E04"),
		"S03 hotspots should grant E01/E02/E04")
	check(game.state.has_clue("T04") and game.state.has_clue("T05") and game.state.has_clue("E07"),
		"S03 topics should grant T04/T05/E07")
	check(game.state.scene_unlocked("S09"), "liu_window_safety should unlock S09")
	check(game.current_screen.exit_buttons.has("S09"), "Exit bar should refresh with S09 after the unlock")

	# S04 grants E03 and unlocks S06/S10b.
	await solve_scene("S04")
	check(game.state.has_clue("E03") and game.state.has_clue("E05") and game.state.has_clue("E06"),
		"S04 hotspots should grant E03/E05/E06")
	check(game.state.scene_unlocked("S06") and game.state.scene_unlocked("S10b"),
		"S04 entry should unlock S06/S10b")

	# S05: all four topics and both hotspots.
	await solve_scene("S05")
	for clue_id in ["T01", "T02", "T03", "T11"]:
		check(game.state.has_clue(clue_id), "S05 should grant " + clue_id)

	# S06: T06, T07; DED07 becomes a doubt red herring, but cannot be crossed out
	# until T12 exists.
	await solve_scene("S06")
	check(game.state.has_clue("T06") and game.state.has_clue("T07"), "S06 topics should grant T06/T07")
	check(game.state.deduction_state("DED07") == "doubt", "DED07 should be a red-herring doubt")
	check(not game.state.can_cross_out("DED07"), "DED07 cannot be crossed out before T12")
	check(not game.state.has_deduction("DED07"), "Red herrings never auto-establish")

	# S07: T12 requires T06 (already owned), then DED07 becomes crossable.
	await solve_scene("S07")
	for clue_id in ["T08", "T09", "T12"]:
		check(game.state.has_clue(clue_id), "S07 should grant " + clue_id)
	check(game.state.can_cross_out("DED07"), "DED07 should be crossable once T12 is owned")

	await solve_scene("S08")
	for clue_id in ["T10", "E11", "E09"]:
		check(game.state.has_clue(clue_id), "S08 should grant " + clue_id)
	await solve_scene("S09")
	for clue_id in ["D02", "D03", "T11"]:
		check(game.state.has_clue(clue_id), "S09 should grant " + clue_id)

	await solve_scene("S10a")
	check(game.state.has_clue("E10"), "S10a should grant E10 now that E03 exists")
	await solve_scene("S10b")

	check(game.state.clues.size() == 25, "Before confrontation there should be 25 clues, got %d" % game.state.clues.size())
	check(not game.state.has_clue("E08"), "E08 must not be available before confrontation")
	check(game.state.pending_deductions().size() == 7,
		"Seven judgeable deductions should be pending, got %d" % game.state.pending_deductions().size())
	check(game.state.deduction_state("DED07") == "doubt" and game.state.deduction_state("DED08") == "doubt",
		"Both red herrings should be in doubt state")
	check(game.state.deduction_state("DED09") == "pending", "DED09 should be pending once E07 and T12 are owned")
	check(not game.state.can_cross_out("DED08"), "DED08 cannot be crossed out before DED02 is established")
	check(game.state.deductions.is_empty(), "Deductions must not auto-establish")

	# Gate blocks before judgment.
	game.show_scene("S11")
	await settle()
	await wait_rebuild()
	check(game.state.current_scene == "map", "Unready gate should bounce S11 back to the map, got %s" % game.state.current_scene)
	check(not game.state.confrontation_done, "Gate check must not start the confrontation")
	check(game.state.missing_gate().size() == 4, "All four gate deductions should still be missing")

	# Notebook: judge wrong (DED01), then correct; cross out DED07.
	game.open_notebook("deductions")
	await wait_rebuild()
	check(game.active_modal != null, "Deduction board should open")
	var notebook = _find_child_with(game.active_modal, "_judge")
	check(notebook != null, "Notebook modal should expose judge controls")
	if notebook != null:
		notebook._judge("DED01", 1)
		await wait_rebuild()
		check(game.state.deduction_state("DED01") == "pending", "Wrong judgment must keep the deduction pending")
		check(game.state.judge_mistakes == 1, "Wrong judgment should record one judge mistake")
		check(game.state.wrong_notes.has("我一开始以为老韩昨晚破戒喝了酒。"), "Wrong option should write the margin note")
		notebook._judge("DED01", 0)
		await wait_rebuild()
		check(game.state.deduction_state("DED01") == "established", "Correct option should establish DED01")
		check(game.state.judge_mistakes == 1, "Correct judgment must not add a mistake")
		notebook._select_deduction("DED07")
		await wait_rebuild()
		notebook._cross_out("DED07")
		await wait_rebuild()
		check(game.state.deduction_state("DED07") == "crossed", "DED07 should be crossed out after T12")
		check(game.state.crossed_out.has("DED07"), "Crossed-out DED07 should persist in state")
		audit_ui("deduction notebook after judgment")
	game.close_modal()
	await wait_rebuild()

	# Judge the remaining deductions directly through state helpers.
	for deduction_id in ["DED02", "DED03", "DED04", "DED05", "DED06", "DED09"]:
		var answer := int(game.state.deduction_def(deduction_id).get("answer_index", 0))
		var outcome := game.state.judge_deduction(deduction_id, answer)
		check(bool(outcome.get("ok", false)), "Deduction should establish: " + deduction_id)
	check(game.state.deduction_state("DED02") == "established", "DED02 should be established")
	check(game.state.can_cross_out("DED08"), "DED08 should be crossable once DED02 is established")
	check(game.state.cross_out_deduction("DED08"), "DED08 should cross out")
	check(game.state.deduction_state("DED08") == "crossed", "DED08 should be crossed")
	check(game.state.deductions.size() == 7, "Seven deductions should be established, got %d" % game.state.deductions.size())
	check(game.state.crossed_out.size() == 2, "Two red herrings should be crossed out")
	check(game.state.wrong_notes.size() == 3, "Three margin notes should exist, got %d" % game.state.wrong_notes.size())
	check(game.state.gate_ready(), "All four gate deductions should now be ready")
	check(game.state.layout_ready(), "DED09 should also satisfy the pre-layout check")

	# Clue notebook still opens and audits.
	game.open_notebook("clues")
	await wait_rebuild()
	check(game.active_modal != null, "Clue notebook should open")
	audit_ui("clue notebook")
	game.close_modal()
	await wait_rebuild()

	await test_confrontation()
	check(game.state.confrontation_done, "Confrontation should finish")
	check(game.state.rescued, "Zero confidence should trigger Chen rescue")
	check(game.state.confidence == 1, "Rescue should restore one confidence pip")
	check(game.state.present_mistakes == 3, "Three present mistakes should be recorded, got %d" % game.state.present_mistakes)
	check(game.state.confrontation_grade() == "C", "Rescued confrontation should be graded C")
	check(game.state.has_clue("E08"), "CN02 s2 press should grant E08")

	var saved_clues := game.state.clues.size()
	game.state.save_game()
	var loaded := BylineState.new()
	loaded.save_path = game.state.save_path
	check(loaded.load_game(), "Save should load")
	check(loaded.clues.size() == saved_clues, "Loaded clue count should match")
	check(loaded.confrontation_done, "Loaded confrontation state should match")
	check(loaded.deductions.size() == 7, "Loaded deductions should match")
	check(loaded.crossed_out.size() == 2, "Loaded crossed-out state should match")
	check(loaded.wrong_notes.size() == 3, "Loaded margin notes should match")
	check(loaded.present_mistakes == 3 and loaded.judge_mistakes == 1,
		"Loaded mistake counters should match")

	# v2 legacy save: clues kept, deductions cleared for re-judgment, old map names remapped.
	var legacy_path := ProjectSettings.globalize_path("res://builds/test-saves/legacy.json")
	var legacy_payload := {
		"version": 2,
		"clues": game.state.clues.keys(),
		"flags": {},
		"current_scene": "map",
		"location": "S02",
		"present_mistakes": 1,
	}
	DirAccess.make_dir_recursive_absolute(legacy_path.get_base_dir())
	var legacy_file := FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy_payload, "  "))
	legacy_file.close()
	var legacy_loaded := BylineState.new()
	legacy_loaded.save_path = legacy_path
	check(legacy_loaded.load_game(), "Legacy save should load")
	check(legacy_loaded.deductions.is_empty(), "Legacy save should not keep auto-combined deductions")
	check(legacy_loaded.location == "S03", "Legacy S02 location should remap to S03, got %s" % legacy_loaded.location)
	check(legacy_loaded.scene_unlocked("S08") and legacy_loaded.scene_unlocked("S10b"),
		"Legacy save should unlock spatial scenes")
	check(legacy_loaded.deduction_state("DED01") == "pending", "Legacy clues should leave deductions pending")

	await test_layout_and_ending()

	print("TEST CHECKS: %d; FAILURES: %d" % [checks, failures.size()])
	if failures.is_empty():
		print("ALL CHAPTER01 INTEGRATION TESTS PASSED")
		quit(0)
	else:
		for failure in failures:
			print(" - " + failure)
		quit(1)


func settle(max_frames: int = 300) -> void:
	for i in range(max_frames):
		if game.dialogue.visible or game.dialogue.active:
			game.dialogue.advance()
		await process_frame
		if not (game.dialogue.visible or game.dialogue.active):
			for j in range(4):
				await process_frame
				if game.dialogue.visible or game.dialogue.active:
					break
			if not (game.dialogue.visible or game.dialogue.active):
				return
	check(false, "Dialogue did not finish within %d frames" % max_frames)


func wait_rebuild() -> void:
	await process_frame
	await process_frame
	await process_frame


func close_any_modal() -> void:
	if game.active_modal != null:
		game.close_modal()
		await process_frame


func solve_scene(scene_id: String) -> void:
	if game.state.current_scene != scene_id:
		game.show_scene(scene_id)
		await settle()
	await wait_rebuild()
	await settle()
	await close_any_modal()
	var scene_data: Dictionary = game.state.scene_def(scene_id)
	for pass_index in range(5):
		var progressed := false
		for raw_action in scene_data.get("interactions", []):
			var action: Dictionary = raw_action
			if game.state.action_is_done(action) or not game.state.requirements_met(action.get("requires", {})):
				continue
			var screen = game.current_screen
			if screen == null or not screen.has_method("_start_action"):
				check(false, "Investigation screen missing for " + scene_id)
				return
			screen._start_action(action)
			if not checked_deferred_flag:
				checked_deferred_flag = true
				check(not game.state.action_is_done(action),
					"Action completion flag must wait until dialogue finishes: %s" % action.get("id", ""))
			await settle()
			await wait_rebuild()
			check(game.state.action_is_done(action), "Finished action should be marked done: " + str(action.get("id", "")))
			await close_any_modal()
			progressed = true
		for raw_topic in scene_data.get("topics", []):
			var topic: Dictionary = raw_topic
			if game.state.action_is_done(topic) or not game.state.requirements_met(topic.get("requires", {})):
				continue
			# Interactions can unlock requirements for topics (and vice versa).
			var screen = game.current_screen
			if screen == null or not screen.has_method("_start_topic"):
				check(false, "Investigation screen missing for " + scene_id)
				return
			screen._start_topic(topic)
			await settle()
			await wait_rebuild()
			await settle()
			check(game.state.action_is_done(topic), "Finished topic should be marked done: " + str(topic.get("id", "")))
			await close_any_modal()
			progressed = true
		if not progressed:
			break
	await wait_rebuild()
	await close_any_modal()
	if game.state.current_scene == scene_id:
		var remaining: Array = []
		for action in scene_data.get("interactions", []) + scene_data.get("topics", []):
			if bool(action.get("once", true)) and not game.state.action_is_done(action):
				remaining.append(str(action.get("id", "")))
		check(remaining.is_empty(), "%s has unfinished one-time actions: %s" % [scene_id, ", ".join(remaining)])
		audit_ui("%s after actions" % scene_id)


func find_button(root: Node, button_text: String) -> Button:
	for raw_node in root.find_children("*", "Button", true, false):
		var button: Button = raw_node
		if button.text == button_text:
			return button
	return null


func _find_child_with(root: Node, method_name: String) -> Node:
	if root == null:
		return null
	for child in root.get_children():
		if child.has_method(method_name):
			return child
		var nested := _find_child_with(child, method_name)
		if nested != null:
			return nested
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
	if modal != null:
		for child in modal.get_children():
			if child.has_method("_select"):
				picker = child
				break
	check(picker != null, "Evidence picker should open")
	if picker == null:
		return
	picker._select(entry_id)
	await process_frame
	await settle()
	await wait_rebuild()


func press_sentence(sentence_id: String) -> void:
	var screen = game.current_screen
	screen._press(sentence_id)
	await process_frame
	await settle()
	await wait_rebuild()


func test_confrontation() -> void:
	game.show_confrontation()
	await settle()
	await wait_rebuild()
	check(game.state.current_scene == "S11", "Confrontation should start at S11")
	var cs = game.current_screen
	check(cs.rounds.size() == 4, "Confrontation should have four rounds")
	check(cs.selected_sentence == "s1", "First testimony sentence should be selected by default")
	audit_ui("confrontation CN01")

	# Pressing a sentence gives information without costing confidence.
	await press_sentence("s1")
	check(game.state.asked.has("press_CN01_s1"), "CN01 press s1 should be recorded")
	check(game.state.present_mistakes == 0, "Press must not cost confidence")

	# Three wrong presentations: two cost confidence, the third triggers Chen's rescue.
	cs._select_sentence("s1")
	await select_evidence("T01")
	check(game.state.confrontation_round == 0, "CN01 s1 x T01 is a round result, not a break")
	check(game.state.present_mistakes == 1, "Round mistake should be counted once")
	check(game.state.confidence == 2, "First mistake should leave two confidence pips")
	cs._select_sentence("s4")
	await select_evidence("E10")
	check(game.state.confidence == 1, "Second mistake should leave one confidence pip")
	cs._select_sentence("s3")
	await select_evidence("E10")
	check(game.state.rescued, "Zero confidence should trigger rescue")
	check(game.state.confidence == 1, "Rescue should restore one confidence pip")
	check(game.state.hints_used >= 1, "Rescue should record a hint")
	check(game.state.confrontation_round == 0, "Wrong CN01 evidence must keep the round open")

	# Correct CN01 break: sentence s2 x T08.
	cs._select_sentence("s2")
	await select_evidence("T08")
	check(game.state.confrontation_round == 1, "CN01 s2 x T08 should advance to CN02")

	# CN02: press s2 to dig out E08, then present it against s4.
	var cs2 = game.current_screen
	check(not game.state.has_clue("E08"), "E08 should not exist before pressing CN02 s2")
	await press_sentence("s2")
	check(game.state.has_clue("E08"), "CN02 press s2 should grant E08")
	check(game.state.asked.has("press_CN02_s2"), "CN02 press s2 should be recorded")
	cs2._select_sentence("s4")
	await select_evidence("E08")
	check(game.state.confrontation_round == 2, "CN02 s4 x E08 should advance to CN03")

	# CN03: choose the right stance, then Chen drops the fifth-floor line.
	var cs3 = game.current_screen
	var ok_option: Dictionary = {}
	for raw_option in cs3.rounds[2].get("options", []):
		if str(raw_option.get("result", "")) == "ok":
			ok_option = raw_option
	check(not ok_option.is_empty(), "CN03 should have an ok option")
	var mistakes_before_round3 := game.state.present_mistakes
	cs3._choose_option(ok_option)
	await settle()
	await wait_rebuild()
	check(game.state.confrontation_round == 3, "CN03 option should advance to CN04")
	check(game.state.present_mistakes == mistakes_before_round3, "The ok option must not count as a mistake")

	# CN04: present DED02 against s3 to break the last round.
	var cs4 = game.current_screen
	audit_ui("confrontation CN04")
	cs4._select_sentence("s3")
	await select_evidence("DED02")
	check(game.state.confrontation_done, "CN04 s3 x DED02 should finish the confrontation")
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
	await settle()
	await wait_rebuild()
	check(game.current_screen.has_method("_confirm_signature"), "Layout screen should be shown after confrontation")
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
	await settle()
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
	await settle()
	await settle()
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
	await settle()
	await settle()
	await wait_rebuild()
	check(game.state.ending_done, "Branch A ending and common coda should complete")
	audit_ui("ending A summary")
	game.close_modal()
