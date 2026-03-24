class_name BPSystem
extends Node

signal bp_changed(actor, old_bp: int, new_bp: int)
signal bp_consumed(actor, amount: int)
signal bp_regenerated(actor, amount: int)

var config: Dictionary = {}


func setup(battle_config: Dictionary) -> void:
	config = battle_config


func consume_bp(actor: PlayerCharacter, amount: int) -> bool:
	var bp_boost_max = int(config.get("bp_boost_max", 3))
	if amount < 1 or amount > bp_boost_max:
		push_warning("[BPSystem] Invalid BP amount: %d (must be 1~%d)" % [amount, bp_boost_max])
		return false
	if not can_consume(actor, amount):
		print("[BPSystem] %s: not enough BP (%d < %d)" % [actor.actor_name, actor.bp, amount])
		return false

	var old_bp = actor.bp
	actor.bp -= amount
	actor.bp_consumed_this_turn = true
	bp_changed.emit(actor, old_bp, actor.bp)
	bp_consumed.emit(actor, amount)
	print("[BPSystem] %s: BP %d -> %d (consumed %d)" % [actor.actor_name, old_bp, actor.bp, amount])
	return true


func process_bp_regen(party: Array) -> void:
	var bp_regen = int(config.get("bp_regen", 1))
	var bp_max = int(config.get("bp_max", 5))

	for actor in party:
		if not actor is PlayerCharacter:
			continue
		if not actor.is_alive():
			continue
		if actor.bp_consumed_this_turn:
			print("[BPSystem] %s: skipped BP regen (consumed this turn)" % actor.actor_name)
			continue

		var old_bp = actor.bp
		actor.bp = mini(actor.bp + bp_regen, bp_max)
		if actor.bp != old_bp:
			bp_changed.emit(actor, old_bp, actor.bp)
			bp_regenerated.emit(actor, actor.bp - old_bp)
			print("[BPSystem] %s: BP %d -> %d (+%d regen)" % [actor.actor_name, old_bp, actor.bp, actor.bp - old_bp])


func get_boost_multiplier(skill: Dictionary, bp_amount: int) -> float:
	if bp_amount <= 0:
		return 1.0
	var boost_modifier: float = skill.get("boost_modifier", 0.0)
	return 1.0 + boost_modifier * bp_amount


func get_boost_hit_count(skill: Dictionary, bp_amount: int) -> int:
	var base_hits: int = int(skill.get("hit_count", 1))
	if bp_amount <= 0:
		return base_hits
	var boost_type: String = skill.get("boost_type", "power")
	if boost_type == "hit_count":
		return base_hits + bp_amount
	return base_hits


func can_consume(actor: PlayerCharacter, amount: int) -> bool:
	return actor.bp >= amount


func reset_turn_flags(party: Array) -> void:
	for actor in party:
		if actor is PlayerCharacter:
			actor.bp_consumed_this_turn = false
