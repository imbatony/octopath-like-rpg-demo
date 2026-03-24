class_name BattleScene
extends Node2D

var data_loader: DataLoader
var battle_manager: BattleManager
var weakness_system: WeaknessSystem
var bp_system: BPSystem
var buff_debuff_system: BuffDebuffSystem
var damage_calculator: DamageCalculator
var action_queue: ActionQueue
var battle_ai: BattleAI
var battle_log: BattleLog
var command_menu: CommandMenu
var ui_layer: CanvasLayer

var player_party: Array = []
var enemy_party: Array = []


func _ready() -> void:
	_initialize_systems()
	_load_data()
	_create_actors()
	_setup_ui()
	_connect_signals()
	_start_battle()


func _initialize_systems() -> void:
	data_loader = DataLoader.new()
	data_loader.name = "DataLoader"
	add_child(data_loader)

	battle_manager = BattleManager.new()
	battle_manager.name = "BattleManager"
	add_child(battle_manager)

	weakness_system = WeaknessSystem.new()
	weakness_system.name = "WeaknessSystem"
	add_child(weakness_system)

	bp_system = BPSystem.new()
	bp_system.name = "BPSystem"
	add_child(bp_system)

	buff_debuff_system = BuffDebuffSystem.new()
	buff_debuff_system.name = "BuffDebuffSystem"
	add_child(buff_debuff_system)

	damage_calculator = DamageCalculator.new()
	damage_calculator.name = "DamageCalculator"
	add_child(damage_calculator)

	action_queue = ActionQueue.new()
	action_queue.name = "ActionQueue"
	add_child(action_queue)

	battle_ai = BattleAI.new()
	battle_ai.name = "BattleAI"
	add_child(battle_ai)


func _load_data() -> void:
	data_loader.load_characters()
	data_loader.load_enemies()
	data_loader.load_skills()
	data_loader.load_status_effects()
	data_loader.load_battle_config()

	var battle_config = data_loader._battle_config_cache
	var status_data = data_loader._status_effects_cache

	bp_system.setup(battle_config)
	buff_debuff_system.setup(status_data)
	damage_calculator.setup(battle_config, bp_system, buff_debuff_system)
	battle_ai.setup(data_loader)
	battle_manager.setup(battle_config, weakness_system, bp_system, buff_debuff_system, damage_calculator, action_queue, battle_ai)


func _create_actors() -> void:
	var char_ids = ["warrior_01", "hunter_01", "scholar_01"]
	for i in range(char_ids.size()):
		var char_data = data_loader.get_character_by_id(char_ids[i])
		if char_data.is_empty():
			continue
		var pc = PlayerCharacter.new()
		pc.init_from_data(char_data)
		pc.row = "front"
		pc.name = char_data.get("id", "player_%d" % i)
		add_child(pc)
		player_party.append(pc)

	var enemy_data = data_loader.get_enemy_by_id("slime_01")
	if not enemy_data.is_empty():
		var enemy = Enemy.new()
		enemy.init_from_data(enemy_data)
		enemy.name = enemy_data.get("id", "enemy_0")
		add_child(enemy)
		enemy_party.append(enemy)

	print("[BattleScene] Created %d players and %d enemies" % [player_party.size(), enemy_party.size()])


func _setup_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	add_child(ui_layer)

	var bg = ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.15, 1.0)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	ui_layer.add_child(bg)

	battle_log = BattleLog.new()
	battle_log.name = "BattleLog"
	add_child(battle_log)

	command_menu = CommandMenu.new()
	command_menu.name = "CommandMenu"
	command_menu.visible = false
	ui_layer.add_child(command_menu)
	command_menu.setup(data_loader, bp_system)


func _connect_signals() -> void:
	battle_log.connect_to_damage_calculator(damage_calculator)
	damage_calculator.damage_calculated.connect(_on_damage_for_popup)
	command_menu.all_commands_ready.connect(_on_all_commands_ready)
	battle_manager.battle_ended.connect(_on_battle_ended)
	battle_manager.turn_started.connect(_on_turn_started)
	battle_manager.awaiting_player_command.connect(_on_awaiting_commands)


func _start_battle() -> void:
	battle_manager.start_battle(player_party, enemy_party)


func _on_awaiting_commands(_actor) -> void:
	command_menu.begin_command_phase(player_party, enemy_party, battle_manager.turn_number)


func _on_all_commands_ready(cmds: Dictionary) -> void:
	for actor_id in cmds:
		var cmd = cmds[actor_id]
		for actor in player_party:
			if actor is PlayerCharacter and actor.id == actor_id:
				battle_manager.submit_player_command(actor, cmd)
				break


func _on_battle_ended(result: String) -> void:
	print("\n[BattleScene] ========= BATTLE RESULT: %s =========" % result.to_upper())
	var result_label = Label.new()
	result_label.text = "战斗结果: %s" % ("胜利!" if result == "victory" else "失败...")
	result_label.anchor_left = 0.3
	result_label.anchor_top = 0.4
	result_label.anchor_right = 0.7
	result_label.anchor_bottom = 0.6
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.add_theme_font_size_override("font_size", 40)
	result_label.add_theme_color_override("font_color", Color.GOLD if result == "victory" else Color.RED)
	ui_layer.add_child(result_label)


func _on_turn_started(_turn_number: int) -> void:
	pass


func _on_damage_for_popup(log_entry: Dictionary) -> void:
	var total = log_entry.get("total_damage", 0)
	var target_name = log_entry.get("target", "")
	var is_crit = log_entry.get("is_critical", false)
	var is_weakness = log_entry.get("is_weakness", false)
	var log_data = log_entry.get("log", {})
	var buff_total = log_data.get("buff_total", 1.0)
	var is_max_hit = buff_total >= 3.0

	var popup_x = 640.0
	var popup_y = 300.0
	for i in range(enemy_party.size()):
		if enemy_party[i].actor_name == target_name:
			popup_x = 150.0 + i * 100.0
			popup_y = 250.0 + i * 50.0
			break
	for i in range(player_party.size()):
		if player_party[i].actor_name == target_name:
			popup_x = 600.0 + (i % 4) * 160.0
			popup_y = 200.0 + (i / 4) * 200.0
			break

	DamagePopup.create_damage(ui_layer, total, Vector2(popup_x, popup_y), is_weakness, is_crit, is_max_hit)
