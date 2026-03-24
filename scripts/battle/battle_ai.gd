class_name BattleAI
extends Node

var data_loader: DataLoader


func setup(loader: DataLoader) -> void:
	data_loader = loader


func choose_action(enemy: Enemy, player_front_row: Array) -> Dictionary:
	# Pick a random available skill
	var skill_data: Dictionary = {}
	if data_loader and enemy.skill_ids.size() > 0:
		var skill_id: String = enemy.skill_ids[randi() % enemy.skill_ids.size()]
		skill_data = data_loader.get_skill_by_id(skill_id)

	# If no skill found, use basic attack
	if skill_data.is_empty():
		skill_data = {
			"id": "basic_attack",
			"name": "攻击",
			"damage_type": "physical",
			"attribute": "sword",
			"power": 1.0,
			"sp_cost": 0,
			"hit_count": 1,
			"target_type": "single",
			"boost_type": "power",
			"boost_modifier": 0.0,
			"status_effects": []
		}

	# Pick random alive front row target
	var alive_targets: Array = []
	for actor in player_front_row:
		if actor is PlayerCharacter and actor.is_alive():
			alive_targets.append(actor)

	var target: Actor = null
	if alive_targets.size() > 0:
		target = alive_targets[randi() % alive_targets.size()]

	var action = {
		"type": "skill",
		"target": target,
		"skill_id": skill_data.get("id", ""),
		"skill_data": skill_data,
		"bp_amount": 0
	}

	print("[BattleAI] %s chooses '%s' targeting %s" % [enemy.actor_name, skill_data.get("name", "?"), target.actor_name if target else "none"])
	return action
