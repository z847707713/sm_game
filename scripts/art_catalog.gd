class_name BylineArt
extends RefCounted

static var catalog: Dictionary = {}
static var missing_reported: Dictionary = {}


static func load_catalog() -> void:
	if not catalog.is_empty():
		return
	var path := "res://assets/art/catalog.json"
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		catalog = parsed.get("assets", {})


static func path_for(category: String, asset_id: String) -> String:
	load_catalog()
	return str(catalog.get(category, {}).get(asset_id, ""))


static func texture(category: String, asset_id: String) -> Texture2D:
	var path := path_for(category, asset_id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func background(scene_id: String) -> Texture2D:
	return texture("backgrounds", scene_id)


static func portrait(character: Dictionary, expression: String = "neutral") -> Texture2D:
	if character.is_empty():
		return null
	var expressions: Dictionary = character.get("expressions", {})
	var asset_id := str(expressions.get(expression, ""))
	if not asset_id.is_empty():
		var result := texture("characters", asset_id)
		if result:
			return result
	asset_id = str(character.get("neutral", ""))
	return texture("characters", asset_id)


static func clue(clue_id: String, art_id: String = "") -> Texture2D:
	if not art_id.is_empty():
		var explicit := texture("clues", art_id)
		if explicit:
			return explicit
	return texture("clues", clue_id)


static func deduction(deduction_id: String, art_id: String = "") -> Texture2D:
	if not art_id.is_empty():
		var explicit := texture("deductions", art_id)
		if explicit:
			return explicit
	return texture("deductions", deduction_id)
