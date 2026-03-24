class_name DataLoader
extends Node

var _characters_cache: Array = []
var _enemies_cache: Array = []
var _skills_cache: Array = []
var _status_effects_cache: Dictionary = {}
var _battle_config_cache: Dictionary = {}

var _skills_by_id: Dictionary = {}
var _characters_by_id: Dictionary = {}
var _enemies_by_id: Dictionary = {}


static func load_json(path: String) -> Variant:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("[DataLoader] Cannot open file: %s (error: %s)" % [path, FileAccess.get_open_error()])
		return null
	var text = file.get_as_text()
	file.close()

	var json = JSON.new()
	var error = json.parse(text)
	if error != OK:
		push_error("[DataLoader] JSON parse error at line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func load_characters() -> Array:
	var data = load_json("res://data/characters.json")
	if data == null or not data is Array:
		push_error("[DataLoader] Failed to load characters.json")
		return []
	_characters_cache = data
	_characters_by_id.clear()
	for c in data:
		if _validate_required_keys(c, ["id", "name", "max_hp", "max_sp", "p_atk", "p_def", "e_atk", "e_def", "speed"], "Character"):
			_characters_by_id[c["id"]] = c
	return _characters_cache


func load_enemies() -> Array:
	var data = load_json("res://data/enemies.json")
	if data == null or not data is Array:
		push_error("[DataLoader] Failed to load enemies.json")
		return []
	_enemies_cache = data
	_enemies_by_id.clear()
	for e in data:
		if _validate_required_keys(e, ["id", "name", "max_hp", "max_sp", "p_atk", "p_def", "e_atk", "e_def", "speed", "weaknesses", "max_shield"], "Enemy"):
			_enemies_by_id[e["id"]] = e
	return _enemies_cache


func load_skills() -> Array:
	var data = load_json("res://data/skills.json")
	if data == null or not data is Array:
		push_error("[DataLoader] Failed to load skills.json")
		return []
	_skills_cache = data
	_skills_by_id.clear()
	for s in data:
		if _validate_required_keys(s, ["id", "name", "damage_type", "attribute", "power", "sp_cost", "hit_count", "target_type", "boost_type", "boost_modifier"], "Skill"):
			_skills_by_id[s["id"]] = s
	return _skills_cache


func load_status_effects() -> Dictionary:
	var data = load_json("res://data/status_effects.json")
	if data == null or not data is Dictionary:
		push_error("[DataLoader] Failed to load status_effects.json")
		return {}
	_status_effects_cache = data
	return _status_effects_cache


func load_battle_config() -> Dictionary:
	var data = load_json("res://data/battle_config.json")
	if data == null or not data is Dictionary:
		push_error("[DataLoader] Failed to load battle_config.json")
		return {}
	_battle_config_cache = data
	return _battle_config_cache


func get_skill_by_id(id: String) -> Dictionary:
	if _skills_by_id.has(id):
		return _skills_by_id[id]
	push_warning("[DataLoader] Skill not found: %s" % id)
	return {}


func get_character_by_id(id: String) -> Dictionary:
	if _characters_by_id.has(id):
		return _characters_by_id[id]
	push_warning("[DataLoader] Character not found: %s" % id)
	return {}


func get_enemy_by_id(id: String) -> Dictionary:
	if _enemies_by_id.has(id):
		return _enemies_by_id[id]
	push_warning("[DataLoader] Enemy not found: %s" % id)
	return {}


func _validate_required_keys(data: Dictionary, keys: Array, label: String) -> bool:
	for key in keys:
		if not data.has(key):
			push_error("[DataLoader] %s missing required key: %s" % [label, key])
			return false
	return true
