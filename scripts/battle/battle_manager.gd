class_name BattleManager
extends Node

signal battle_started()
signal battle_ended(result: String)
signal turn_started(turn_number: int)
signal turn_ended(turn_number: int)
signal phase_changed(old_phase: int, new_phase: int)
signal action_executed(actor, action: Dictionary)
signal awaiting_player_command(actor)

enum BattleState {
	INACTIVE,
	BATTLE_START,
	TURN_START,
	PLAYER_COMMAND,
	EXECUTE_ACTIONS,
	TURN_END,
	CHECK_RESULT,
	BATTLE_END
}

var current_state: int = BattleState.INACTIVE
var turn_number: int = 0
var player_party: Array = []
var enemy_party: Array = []
var config: Dictionary = {}

# Sub-systems (injected)
var weakness_system: WeaknessSystem
var bp_system: BPSystem
var buff_debuff_system: BuffDebuffSystem
var damage_calculator: DamageCalculator
var action_queue: ActionQueue
var battle_ai: BattleAI

# Turn state
var current_queue: Array = []
var pending_commands: Dictionary = {}  # actor_id -> command
var current_command_index: int = 0
var front_row_actors_needing_commands: Array = []
var recovered_enemies_this_turn: Array = []


func setup(battle_config: Dictionary, ws: WeaknessSystem, bps: BPSystem, bds: BuffDebuffSystem, dc: DamageCalculator, aq: ActionQueue, ai: BattleAI) -> void:
	config = battle_config
	weakness_system = ws
	bp_system = bps
	buff_debuff_system = bds
	damage_calculator = dc
	action_queue = aq
	battle_ai = ai


func transition_to(new_state: int) -> void:
	var old_state = current_state
	current_state = new_state
	phase_changed.emit(old_state, new_state)
	_enter_state(new_state)


func _enter_state(state: int) -> void:
	match state:
		BattleState.BATTLE_START:
			_initialize_battle()
		BattleState.TURN_START:
			_begin_turn()
		BattleState.PLAYER_COMMAND:
			_await_player_input()
		BattleState.EXECUTE_ACTIONS:
			_execute_all_actions_async()
		BattleState.TURN_END:
			_process_turn_end()
		BattleState.CHECK_RESULT:
			_check_battle_result()
		BattleState.BATTLE_END:
			_finalize_battle()


func start_battle(p_party: Array, e_party: Array) -> void:
	player_party = p_party
	enemy_party = e_party

	var bp_initial = int(config.get("bp_initial", 1))
	for actor in player_party:
		if actor is PlayerCharacter:
			actor.bp = bp_initial

	turn_number = 0
	print("[BattleManager] Battle starting! Players: %d, Enemies: %d" % [player_party.size(), enemy_party.size()])
	transition_to(BattleState.BATTLE_START)


func submit_player_command(actor: PlayerCharacter, command: Dictionary) -> void:
	if current_state != BattleState.PLAYER_COMMAND:
		push_warning("[BattleManager] Cannot submit command outside PLAYER_COMMAND phase")
		return
	pending_commands[actor.id] = command
	print("[BattleManager] Command received for %s: %s" % [actor.actor_name, command.get("type", "?")])

	# Check if all front row actors have commands
	var all_commands = true
	for fr_actor in front_row_actors_needing_commands:
		if not pending_commands.has(fr_actor.id):
			all_commands = false
			break

	if all_commands:
		transition_to(BattleState.EXECUTE_ACTIONS)
	else:
		_request_next_command()


func get_action_queue() -> Array:
	return current_queue.duplicate()


func get_current_phase() -> int:
	return current_state


func get_turn_number() -> int:
	return turn_number


# --- Private state handlers ---

func _initialize_battle() -> void:
	battle_started.emit()
	transition_to(BattleState.TURN_START)


func _begin_turn() -> void:
	turn_number += 1
	print("\n[BattleManager] === TURN %d ===" % turn_number)

	# Reset BP flags
	if bp_system:
		bp_system.reset_turn_flags(player_party)

	# Build action queue
	var front_row = _get_front_row()
	current_queue = action_queue.build_queue(front_row, enemy_party, recovered_enemies_this_turn)
	recovered_enemies_this_turn.clear()

	pending_commands.clear()
	current_command_index = 0

	turn_started.emit(turn_number)
	transition_to(BattleState.PLAYER_COMMAND)


func _await_player_input() -> void:
	front_row_actors_needing_commands.clear()
	for actor in current_queue:
		if actor is PlayerCharacter:
			front_row_actors_needing_commands.append(actor)

	if front_row_actors_needing_commands.is_empty():
		transition_to(BattleState.EXECUTE_ACTIONS)
		return

	# Emit once — UI will show the full command panel for all characters
	awaiting_player_command.emit(null)


func _request_next_command() -> void:
	# No longer used — commands come in batch via submit_player_command
	pass


func _execute_all_actions_async() -> void:
	print("[BattleManager] Executing actions...")

	for actor in current_queue:
		if not actor.is_alive():
			continue

		var action: Dictionary
		if actor is PlayerCharacter:
			action = pending_commands.get(actor.id, {"type": "attack", "target": null})
		elif actor is Enemy:
			if battle_ai:
				action = battle_ai.choose_action(actor, _get_front_row())
			else:
				continue
		else:
			continue

		print("[BattleManager] %s uses %s" % [actor.actor_name, action.get("type", "?")])
		_execute_single_action(actor, action)
		action_executed.emit(actor, action)

		# Wait so player can see the result
		await get_tree().create_timer(1.2).timeout

		# Check for defeated actors and auto-substitute
		_check_auto_substitute()

		# Early termination check
		if _all_enemies_dead() or _all_players_dead():
			break

	transition_to(BattleState.TURN_END)


func _execute_single_action(actor: Actor, action: Dictionary) -> void:
	var action_type: String = action.get("type", "attack")

	match action_type:
		"attack":
			_execute_attack(actor, action)
		"skill":
			_execute_skill(actor, action)
		"swap":
			_execute_swap(actor, action)


func _execute_attack(actor: Actor, action: Dictionary) -> void:
	var target: Actor = action.get("target")
	if target == null or not target.is_alive():
		target = _get_first_alive_target(actor)
	if target == null:
		return

	var bp_amount: int = int(action.get("bp_amount", 0))

	# Consume BP
	if bp_amount > 0 and actor is PlayerCharacter and bp_system:
		if not bp_system.consume_bp(actor, bp_amount):
			bp_amount = 0

	# Build basic attack skill data
	var attack_skill: Dictionary
	if actor is PlayerCharacter:
		attack_skill = {
			"name": "普通攻击",
			"damage_type": "physical",
			"attribute": actor.weapon_type,
			"power": 1.0,
			"sp_cost": 0,
			"hit_count": 1,
			"boost_type": "hit_count",
			"boost_modifier": 1.0
		}
	elif actor is Enemy:
		# Enemy uses first skill
		attack_skill = {
			"name": "攻击",
			"damage_type": "physical",
			"attribute": "sword",
			"power": 1.0,
			"sp_cost": 0,
			"hit_count": 1,
			"boost_type": "power",
			"boost_modifier": 0.0
		}

	_apply_damage(actor, target, attack_skill, bp_amount)


func _execute_skill(actor: Actor, action: Dictionary) -> void:
	var target: Actor = action.get("target")
	var skill_id: String = action.get("skill_id", "")
	var bp_amount: int = int(action.get("bp_amount", 0))
	var skill: Dictionary = action.get("skill_data", {})

	if skill.is_empty():
		return

	# Consume SP
	var sp_cost: int = int(skill.get("sp_cost", 0))
	if sp_cost > 0 and not actor.consume_sp(sp_cost):
		print("[BattleManager] %s: not enough SP for %s" % [actor.actor_name, skill.get("name", "")])
		return

	# Consume BP
	if bp_amount > 0 and actor is PlayerCharacter and bp_system:
		if not bp_system.consume_bp(actor, bp_amount):
			bp_amount = 0

	# Handle target selection
	var target_type: String = skill.get("target_type", "single")

	if target_type == "single_ally" or target_type == "all_allies":
		# Buff skill - apply status effects only
		_apply_skill_effects(actor, actor if target == null else target, skill)
		return

	if target_type == "all_enemies":
		for enemy in enemy_party:
			if enemy.is_alive():
				_apply_damage(actor, enemy, skill, bp_amount)
				_apply_skill_effects(actor, enemy, skill)
		return

	# Single target damage
	if target == null or not target.is_alive():
		target = _get_first_alive_target(actor)
	if target == null:
		return

	_apply_damage(actor, target, skill, bp_amount)
	_apply_skill_effects(actor, target, skill)


func _apply_damage(attacker: Actor, target: Actor, skill: Dictionary, bp_amount: int) -> void:
	if not damage_calculator:
		return

	var is_weak = false
	var is_broken = false

	if target is Enemy and weakness_system:
		var attribute: String = skill.get("attribute", "")
		is_weak = weakness_system.check_weakness(target, attribute)
		is_broken = target.is_broken

		# Apply shield damage
		var hit_count: int = bp_system.get_boost_hit_count(skill, bp_amount) if bp_system else int(skill.get("hit_count", 1))
		weakness_system.apply_shield_damage(target, attribute, hit_count)

		# Update broken status after shield damage
		is_broken = target.is_broken

	var context = {"is_broken": is_broken, "is_weak": is_weak}
	var result: Dictionary = damage_calculator.calculate_damage(attacker, target, skill, bp_amount, context)

	var total_damage: int = result.get("total_damage", 0)
	if total_damage > 0:
		target.take_damage(total_damage)
		print("[BattleManager] %s takes %d damage from %s" % [target.actor_name, total_damage, attacker.actor_name])


func _apply_skill_effects(source: Actor, target: Actor, skill: Dictionary) -> void:
	if not buff_debuff_system:
		return
	var effects: Array = skill.get("status_effects", [])
	for eff_data in effects:
		var eff_target_type: String = eff_data.get("target", "target")
		var actual_target: Actor = target
		if eff_target_type == "self":
			actual_target = source
		buff_debuff_system.apply_effect(actual_target, eff_data, source.id, skill.get("id", ""))


func _execute_swap(actor: Actor, action: Dictionary) -> void:
	if not actor is PlayerCharacter:
		return
	var swap_target = action.get("swap_target")
	if swap_target == null or not swap_target is PlayerCharacter:
		return
	actor.swap_with(swap_target)
	print("[BattleManager] %s swapped with %s" % [actor.actor_name, swap_target.actor_name])


func _process_turn_end() -> void:
	print("[BattleManager] --- Turn End Processing ---")

	# ① Buff/Debuff countdown and expiry
	if buff_debuff_system:
		var all_actors: Array = []
		all_actors.append_array(player_party)
		all_actors.append_array(enemy_party)
		buff_debuff_system.process_turn_end(all_actors)

	# ② Break recovery
	if weakness_system:
		recovered_enemies_this_turn = weakness_system.process_break_recovery(enemy_party)

	# ③ BP regeneration
	if bp_system:
		bp_system.process_bp_regen(player_party)

	# ④ Back row HP/SP regen
	_process_back_row_regen()

	turn_ended.emit(turn_number)
	transition_to(BattleState.CHECK_RESULT)


func _process_back_row_regen() -> void:
	var hp_rate: float = config.get("back_row_hp_regen_rate", 0.10)
	var sp_rate: float = config.get("back_row_sp_regen_rate", 0.10)

	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "back" and actor.is_alive():
			var hp_regen = int(actor.max_hp * hp_rate)
			var sp_regen = int(actor.max_sp * sp_rate)
			if hp_regen > 0:
				var actual_hp = actor.heal_hp(hp_regen)
				if actual_hp > 0:
					print("[BattleManager] %s (back row): HP +%d" % [actor.actor_name, actual_hp])
			if sp_regen > 0:
				var actual_sp = actor.restore_sp(sp_regen)
				if actual_sp > 0:
					print("[BattleManager] %s (back row): SP +%d" % [actor.actor_name, actual_sp])


func _check_battle_result() -> void:
	if _all_enemies_dead():
		print("[BattleManager] All enemies defeated!")
		transition_to(BattleState.BATTLE_END)
		return

	if _all_players_dead():
		print("[BattleManager] All players defeated!")
		transition_to(BattleState.BATTLE_END)
		return

	transition_to(BattleState.TURN_START)


func _finalize_battle() -> void:
	var result: String
	if _all_enemies_dead():
		result = "victory"
	elif _all_players_dead():
		result = "defeat"
	else:
		result = "ongoing"

	print("[BattleManager] Battle ended: %s" % result)
	battle_ended.emit(result)


func _check_auto_substitute() -> void:
	var front_alive = _get_front_row()
	var need_fill = 4 - front_alive.size()
	if need_fill <= 0:
		return

	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "back" and actor.is_alive():
			if need_fill <= 0:
				break
			actor.swap_row("front")
			need_fill -= 1
			print("[BattleManager] %s auto-substituted to front row" % actor.actor_name)


func _get_front_row() -> Array:
	var front: Array = []
	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "front" and actor.is_alive():
			front.append(actor)
	return front


func _get_first_alive_target(actor: Actor) -> Actor:
	if actor is PlayerCharacter:
		for enemy in enemy_party:
			if enemy.is_alive():
				return enemy
	elif actor is Enemy:
		var front = _get_front_row()
		if front.size() > 0:
			return front[0]
	return null


func _all_enemies_dead() -> bool:
	for enemy in enemy_party:
		if enemy.is_alive():
			return false
	return true


func _all_players_dead() -> bool:
	for actor in player_party:
		if actor.is_alive():
			return false
	return true
