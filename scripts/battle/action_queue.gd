class_name ActionQueue
extends Node

var queue: Array = []


func build_queue(front_row: Array, enemies: Array, recovered_enemies: Array = []) -> Array:
	queue.clear()
	var actors: Array = []

	# Add alive front row player characters
	for actor in front_row:
		if actor is PlayerCharacter and actor.is_alive() and actor.row == "front":
			actors.append(actor)

	# Add alive, non-broken enemies
	for enemy in enemies:
		if enemy is Enemy and enemy.is_alive() and not enemy.is_broken:
			actors.append(enemy)

	# Sort by speed descending; recovered enemies get priority
	actors.sort_custom(func(a, b):
		var a_recovered = a in recovered_enemies
		var b_recovered = b in recovered_enemies
		if a_recovered and not b_recovered:
			return true
		if b_recovered and not a_recovered:
			return false
		return a.speed > b.speed
	)

	queue = actors.duplicate()
	print("[ActionQueue] Built queue: %s" % _queue_to_string())
	return queue


func _queue_to_string() -> String:
	var names: Array = []
	for actor in queue:
		names.append(actor.actor_name)
	return ", ".join(names)
