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
var status_panel: StatusPanel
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

	# BattleLog will be added to UI layer later in _setup_ui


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
	# Create player characters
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

	# Create enemies
	var enemy_data = data_loader.get_enemy_by_id("slime_01")
	if not enemy_data.is_empty():
		var enemy = Enemy.new()
		enemy.init_from_data(enemy_data)
		enemy.name = enemy_data.get("id", "enemy_0")
		add_child(enemy)
		enemy_party.append(enemy)

	print("[BattleScene] Created %d players and %d enemies" % [player_party.size(), enemy_party.size()])


func _setup_ui() -> void:
	# Create UI container
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	add_child(ui_layer)

	# Background
	var bg = ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.15, 1.0)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	ui_layer.add_child(bg)

	# Status panel (top area)
	status_panel = StatusPanel.new()
	status_panel.name = "StatusPanel"
	status_panel.setup(player_party, enemy_party)
	ui_layer.add_child(status_panel)

	# Battle log (stdout only, not a UI element)
	battle_log = BattleLog.new()
	battle_log.name = "BattleLog"
	add_child(battle_log)

	# Command menu (left bottom, starts hidden)
	command_menu = CommandMenu.new()
	command_menu.name = "CommandMenu"
	command_menu.setup(data_loader, bp_system)
	command_menu.player_party = player_party
	command_menu.enemy_party = enemy_party
	command_menu.visible = false
	ui_layer.add_child(command_menu)


func _connect_signals() -> void:
	battle_log.connect_to_damage_calculator(damage_calculator)

	# Damage popup: listen to damage_calculated signal
	damage_calculator.damage_calculated.connect(_on_damage_for_popup)

	battle_manager.awaiting_player_command.connect(_on_awaiting_command)
	command_menu.command_submitted.connect(_on_command_submitted)

	battle_manager.battle_ended.connect(_on_battle_ended)
	battle_manager.turn_started.connect(_on_turn_started)


func _start_battle() -> void:
	battle_manager.start_battle(player_party, enemy_party)


func _on_awaiting_command(actor) -> void:
	command_menu.show_for_actor(actor, enemy_party, player_party)


func _on_command_submitted(actor, command: Dictionary) -> void:
	battle_manager.submit_player_command(actor, command)


func _on_battle_ended(result: String) -> void:
	print("\n[BattleScene] ========= BATTLE RESULT: %s =========" % result.to_upper())
	if status_panel:
		status_panel.update_display()


func _on_turn_started(_turn_number: int) -> void:
	if status_panel:
		status_panel.update_display()


func _on_damage_for_popup(log_entry: Dictionary) -> void:
	var total = log_entry.get("total_damage", 0)
	var target_name = log_entry.get("target", "")
	var is_crit = log_entry.get("is_critical", false)
	var is_weakness = log_entry.get("is_weakness", false)

	# Check if this is a max hit (very high buff stacking)
	var log_data = log_entry.get("log", {})
	var buff_total = log_data.get("buff_total", 1.0)
	var is_max_hit = buff_total >= 3.0

	# Find screen position based on target index
	var popup_x = 800.0
	var popup_y = 200.0
	for i in range(enemy_party.size()):
		if enemy_party[i].actor_name == target_name:
			popup_x = 700.0 + i * 200.0
			break
	for i in range(player_party.size()):
		if player_party[i].actor_name == target_name:
			popup_x = 100.0 + i * 200.0
			popup_y = 400.0
			break

	DamagePopup.create_damage(ui_layer, total, Vector2(popup_x, popup_y), is_weakness, is_crit, is_max_hit)
