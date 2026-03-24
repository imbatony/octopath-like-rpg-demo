class_name BuffDebuffSystem
extends Node

signal effect_applied(target, effect: Dictionary)
signal effect_refreshed(target, effect: Dictionary)
signal effect_expired(target, effect: Dictionary)
signal effect_stacked(target, effect: Dictionary, new_value: float)

var effect_definitions: Dictionary = {}


func setup(status_effects_data: Dictionary) -> void:
	effect_definitions = status_effects_data.get("effect_definitions", {})


func apply_effect(target: Actor, effect_data: Dictionary, source_actor_id: String, source_skill_id: String) -> void:
	var effect_type: String = effect_data.get("effect_type", "")
	var value: float = effect_data.get("value", 0.0)
	var duration: int = int(effect_data.get("duration", 1))
	var max_value: float = 0.50

	if effect_definitions.has(effect_type):
		max_value = effect_definitions[effect_type].get("max_value", 0.50)

	# Check for same source effect (refresh)
	for existing in target.status_effects:
		if existing["effect_type"] == effect_type and existing["source_actor_id"] == source_actor_id and existing["source_skill_id"] == source_skill_id:
			existing["remaining_turns"] = duration
			effect_refreshed.emit(target, existing)
			print("[BuffDebuff] %s: %s refreshed (duration -> %d)" % [target.actor_name, effect_type, duration])
			return

	# Different source: additive stacking
	var current_total = _get_total_value(target, effect_type)
	var clamped_value: float = minf(value, max_value - current_total)
	if clamped_value <= 0.0:
		print("[BuffDebuff] %s: %s at max cap (%.2f), cannot stack further" % [target.actor_name, effect_type, max_value])
		return

	var new_effect = {
		"effect_type": effect_type,
		"category": _get_category(effect_type),
		"value": clamped_value,
		"remaining_turns": duration,
		"source_actor_id": source_actor_id,
		"source_skill_id": source_skill_id,
		"max_value": max_value
	}

	target.status_effects.append(new_effect)
	var new_total = _get_total_value(target, effect_type)

	if current_total > 0.0:
		effect_stacked.emit(target, new_effect, new_total)
		print("[BuffDebuff] %s: %s stacked (value +%.2f, total %.2f)" % [target.actor_name, effect_type, clamped_value, new_total])
	else:
		effect_applied.emit(target, new_effect)
		print("[BuffDebuff] %s: %s applied (value %.2f, duration %d)" % [target.actor_name, effect_type, clamped_value, duration])


func process_turn_end(actors: Array) -> void:
	for actor in actors:
		if not actor is Actor:
			continue
		var i = actor.status_effects.size() - 1
		while i >= 0:
			var eff: Dictionary = actor.status_effects[i]
			eff["remaining_turns"] -= 1
			if eff["remaining_turns"] <= 0:
				actor.status_effects.remove_at(i)
				effect_expired.emit(actor, eff)
				print("[BuffDebuff] %s: %s expired and removed" % [actor.actor_name, eff["effect_type"]])
			i -= 1


func get_multiplier_for(actor: Actor, effect_type: String) -> float:
	var total = _get_total_value(actor, effect_type)
	return 1.0 + total


func get_zone_multipliers(actor: Actor, damage_type: String) -> Dictionary:
	# 5 zones: active, passive, ultimate, beast, divine
	# Each zone has sub-dimensions: base_stat, resistance, damage_bonus
	# For this demo, all effects go into the "active" zone
	# passive/ultimate/beast/divine default to 1.0

	var active_base_stat = 0.0
	var active_resistance = 0.0
	var active_damage_bonus = 0.0

	for eff in actor.status_effects:
		var et: String = eff["effect_type"]
		var val: float = eff["value"]

		# Map effect types to sub-dimensions
		if et in ["p_atk_up", "p_atk_down", "e_atk_up", "e_atk_down",
				   "p_def_up", "p_def_down", "e_def_up", "e_def_down"]:
			# These are base stat modifiers
			if _is_relevant_for_damage(et, damage_type, true):
				if et.ends_with("_down"):
					active_base_stat += val  # Debuffs on target add to multiplier
				else:
					active_base_stat += val  # Buffs on attacker add to multiplier
		elif et in ["speed_up", "speed_down"]:
			pass  # Speed doesn't affect damage zones

	var active_zone = (1.0 + active_base_stat) * (1.0 + active_resistance) * (1.0 + active_damage_bonus)

	return {
		"active": active_zone,
		"passive": 1.0,
		"ultimate": 1.0,
		"beast": 1.0,
		"divine": 1.0
	}


func get_active_effects(actor: Actor) -> Array:
	return actor.status_effects.duplicate(true)


func remove_all_effects(actor: Actor) -> void:
	actor.status_effects.clear()


func _get_total_value(target: Actor, effect_type: String) -> float:
	var total = 0.0
	for eff in target.status_effects:
		if eff["effect_type"] == effect_type:
			total += eff["value"]
	return total


func _get_category(effect_type: String) -> String:
	if effect_type.ends_with("_up"):
		return "active_buff"
	elif effect_type.ends_with("_down"):
		return "active_debuff"
	return "active_buff"


func _is_relevant_for_damage(effect_type: String, damage_type: String, _is_attacker: bool) -> bool:
	if damage_type == "physical":
		return effect_type.begins_with("p_atk") or effect_type.begins_with("p_def")
	elif damage_type == "elemental":
		return effect_type.begins_with("e_atk") or effect_type.begins_with("e_def")
	return false
