class_name CommandMenu
extends Control

signal command_submitted(actor, command: Dictionary)

var current_actor: PlayerCharacter = null
var available_skills: Array = []
var data_loader: DataLoader
var bp_system: BPSystem
var player_party: Array = []
var enemy_party: Array = []

var menu_container: VBoxContainer
var actor_label: Label


func _ready() -> void:
	# Build UI structure dynamically
	anchor_left = 0.0
	anchor_top = 0.5
	anchor_right = 0.3
	anchor_bottom = 1.0
	offset_left = 10
	offset_bottom = -10

	var panel = PanelContainer.new()
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	add_child(panel)

	var vbox = VBoxContainer.new()
	panel.add_child(vbox)

	actor_label = Label.new()
	actor_label.name = "ActorLabel"
	actor_label.text = "等待行动..."
	actor_label.add_theme_color_override("font_color", Color.YELLOW)
	vbox.add_child(actor_label)

	var separator = HSeparator.new()
	vbox.add_child(separator)

	menu_container = VBoxContainer.new()
	menu_container.name = "MenuContainer"
	vbox.add_child(menu_container)


func setup(loader: DataLoader, bp_sys: BPSystem) -> void:
	data_loader = loader
	bp_system = bp_sys


func show_for_actor(actor: PlayerCharacter, enemies: Array, party: Array) -> void:
	current_actor = actor
	enemy_party = enemies
	player_party = party
	available_skills = []

	if data_loader:
		for skill_id in actor.skill_ids:
			var skill = data_loader.get_skill_by_id(skill_id)
			if not skill.is_empty():
				available_skills.append(skill)

	if actor_label:
		actor_label.text = "%s (HP:%d/%d SP:%d/%d BP:%d)" % [
			actor.actor_name, actor.current_hp, actor.max_hp,
			actor.current_sp, actor.max_sp, actor.bp
		]

	visible = true
	_build_menu()


func _build_menu() -> void:
	if menu_container == null:
		return

	for child in menu_container.get_children():
		child.queue_free()

	# Attack button
	var attack_btn = Button.new()
	attack_btn.text = "攻击"
	attack_btn.pressed.connect(_on_attack_pressed)
	menu_container.add_child(attack_btn)

	# Skill buttons
	for skill in available_skills:
		var skill_btn = Button.new()
		skill_btn.text = "%s (SP:%d)" % [skill.get("name", "?"), int(skill.get("sp_cost", 0))]
		var skill_data = skill
		skill_btn.pressed.connect(func(): _on_skill_pressed(skill_data))
		menu_container.add_child(skill_btn)

	# BP Boost button
	if current_actor and current_actor.bp > 0:
		var boost_btn = Button.new()
		boost_btn.text = "BP 强化 (BP:%d)" % current_actor.bp
		boost_btn.pressed.connect(_on_boost_pressed)
		menu_container.add_child(boost_btn)

	# Swap button
	var back_row_available = false
	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "back" and actor.is_alive():
			back_row_available = true
			break
	if back_row_available:
		var swap_btn = Button.new()
		swap_btn.text = "交换"
		swap_btn.pressed.connect(_on_swap_pressed)
		menu_container.add_child(swap_btn)


func _on_attack_pressed() -> void:
	var target = _get_first_alive_enemy()
	if target and current_actor:
		_submit({"type": "attack", "target": target, "bp_amount": 0})


func _on_skill_pressed(skill: Dictionary) -> void:
	var target = _get_first_alive_enemy()
	if target and current_actor:
		_submit({
			"type": "skill",
			"target": target,
			"skill_id": skill.get("id", ""),
			"skill_data": skill,
			"bp_amount": 0
		})


func _on_boost_pressed() -> void:
	var target = _get_first_alive_enemy()
	if target and current_actor:
		var bp_amount = mini(current_actor.bp, int(bp_system.config.get("bp_boost_max", 3))) if bp_system else 1
		_submit({"type": "attack", "target": target, "bp_amount": bp_amount})


func _on_swap_pressed() -> void:
	if current_actor == null:
		return
	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "back" and actor.is_alive():
			_submit({"type": "swap", "swap_target": actor, "bp_amount": 0})
			return


func _submit(command: Dictionary) -> void:
	visible = false
	if current_actor:
		command_submitted.emit(current_actor, command)


func _get_first_alive_enemy() -> Actor:
	for enemy in enemy_party:
		if enemy.is_alive():
			return enemy
	return null
