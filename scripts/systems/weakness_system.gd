class_name WeaknessSystem
extends Node

signal weakness_hit(target, attribute: String, shield_remaining: int)
signal weakness_revealed(target, attribute: String)
signal shield_broken(target)
signal break_recovered(target, new_shield: int)


func check_weakness(target: Enemy, attribute: String) -> bool:
	return attribute in target.weaknesses


func apply_shield_damage(target: Enemy, attribute: String, hits: int) -> Dictionary:
	var result = {
		"is_weak": false,
		"shield_reduced": 0,
		"shield_remaining": target.current_shield,
		"broke": false
	}

	if not check_weakness(target, attribute):
		print("[WeaknessSystem] %s: attribute '%s' is not a weakness" % [target.actor_name, attribute])
		return result

	result["is_weak"] = true

	# Reveal weakness if not yet revealed
	if attribute not in target.revealed_weaknesses:
		target.revealed_weaknesses.append(attribute)
		weakness_revealed.emit(target, attribute)
		print("[WeaknessSystem] %s: weakness '%s' revealed!" % [target.actor_name, attribute])

	# Break state: no shield reduction
	if target.is_broken:
		print("[WeaknessSystem] %s: already broken, no shield reduction" % target.actor_name)
		result["shield_remaining"] = 0
		return result

	# Reduce shield by hit count
	var shield_before = target.current_shield
	var actual_reduction = mini(hits, target.current_shield)
	target.current_shield -= actual_reduction
	result["shield_reduced"] = actual_reduction
	result["shield_remaining"] = target.current_shield

	print("[WeaknessSystem] %s: shield %d -> %d (-%d hits)" % [target.actor_name, shield_before, target.current_shield, actual_reduction])
	weakness_hit.emit(target, attribute, target.current_shield)

	# Check for break
	if target.current_shield <= 0 and not target.is_broken:
		target.is_broken = true
		target.break_remaining_turns = target.break_duration
		result["broke"] = true
		shield_broken.emit(target)
		print("[WeaknessSystem] %s: BREAK! Duration: %d turns" % [target.actor_name, target.break_duration])

	return result


func process_break_recovery(enemies: Array) -> Array:
	var recovered: Array = []
	for enemy in enemies:
		if not enemy is Enemy:
			continue
		if not enemy.is_broken:
			continue
		if not enemy.is_alive():
			continue

		enemy.break_remaining_turns -= 1
		print("[WeaknessSystem] %s: break remaining turns: %d" % [enemy.actor_name, enemy.break_remaining_turns])

		if enemy.break_remaining_turns <= 0:
			enemy.is_broken = false
			enemy.current_shield = enemy.max_shield
			recovered.append(enemy)
			break_recovered.emit(enemy, enemy.current_shield)
			print("[WeaknessSystem] %s: Break recovered! Shield restored to %d" % [enemy.actor_name, enemy.max_shield])

	return recovered


func is_broken(target: Enemy) -> bool:
	return target.is_broken


func get_revealed_weaknesses(target: Enemy) -> Array:
	return target.revealed_weaknesses.duplicate()
