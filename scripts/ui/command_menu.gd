class_name CommandMenu
extends Control

signal all_commands_ready(commands: Dictionary)

var data_loader: DataLoader
var bp_system: BPSystem
var player_party: Array = []
var enemy_party: Array = []

var commands: Dictionary = {}
var character_cards: Dictionary = {}  # actor.id -> CharacterCard

var enemy_panel: VBoxContainer
var char_columns: HBoxContainer
var front_column: VBoxContainer
var back_column: VBoxContainer
var attack_button: Button
var turn_label: Label
var skill_popup: SkillSelectPopup


func _ready() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0

	# --- Left: Boss panel (28%) ---
	var enemy_area = PanelContainer.new()
	enemy_area.anchor_left = 0.02
	enemy_area.anchor_top = 0.05
	enemy_area.anchor_right = 0.28
	enemy_area.anchor_bottom = 0.90
	add_child(enemy_area)

	var enemy_vbox = VBoxContainer.new()
	enemy_area.add_child(enemy_vbox)

	var enemy_title = Label.new()
	enemy_title.text = "--- BOSS ---"
	enemy_title.add_theme_font_size_override("font_size", 22)
	enemy_title.add_theme_color_override("font_color", Color.RED)
	enemy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_vbox.add_child(enemy_title)

	enemy_panel = VBoxContainer.new()
	enemy_panel.add_theme_constant_override("separation", 8)
	enemy_vbox.add_child(enemy_panel)

	# --- Right: Character columns (vertical 2 columns) ---
	var char_area = Control.new()
	char_area.anchor_left = 0.32
	char_area.anchor_top = 0.02
	char_area.anchor_right = 0.98
	char_area.anchor_bottom = 0.82
	add_child(char_area)

	char_columns = HBoxContainer.new()
	char_columns.anchor_right = 1.0
	char_columns.anchor_bottom = 1.0
	char_columns.add_theme_constant_override("separation", 12)
	char_area.add_child(char_columns)

	# Front row column (left)
	var front_panel = VBoxContainer.new()
	front_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_columns.add_child(front_panel)

	var front_title = Label.new()
	front_title.text = "前排"
	front_title.add_theme_font_size_override("font_size", 14)
	front_title.add_theme_color_override("font_color", Color.CYAN)
	front_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	front_panel.add_child(front_title)

	front_column = VBoxContainer.new()
	front_column.add_theme_constant_override("separation", 6)
	front_panel.add_child(front_column)

	# Back row column (right)
	var back_panel = VBoxContainer.new()
	back_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_columns.add_child(back_panel)

	var back_title = Label.new()
	back_title.text = "后排"
	back_title.add_theme_font_size_override("font_size", 14)
	back_title.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	back_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_panel.add_child(back_title)

	back_column = VBoxContainer.new()
	back_column.add_theme_constant_override("separation", 6)
	back_panel.add_child(back_column)

	# --- Bottom: Turn info + Attack button ---
	turn_label = Label.new()
	turn_label.anchor_left = 0.32
	turn_label.anchor_top = 0.84
	turn_label.anchor_right = 0.72
	turn_label.anchor_bottom = 0.90
	turn_label.text = "选择技能后点击「开始回合」"
	turn_label.add_theme_font_size_override("font_size", 15)
	turn_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(turn_label)

	attack_button = Button.new()
	attack_button.anchor_left = 0.75
	attack_button.anchor_top = 0.85
	attack_button.anchor_right = 0.98
	attack_button.anchor_bottom = 0.96
	attack_button.text = "⚔ 开始回合"
	attack_button.add_theme_font_size_override("font_size", 22)
	attack_button.pressed.connect(_on_attack_pressed)
	add_child(attack_button)

	# --- Skill popup ---
	skill_popup = SkillSelectPopup.new()
	skill_popup.anchor_left = 0.35
	skill_popup.anchor_top = 0.15
	skill_popup.anchor_right = 0.65
	skill_popup.anchor_bottom = 0.80
	skill_popup.visible = false
	skill_popup.skill_selected.connect(_on_skill_selected)
	add_child(skill_popup)


func setup(loader: DataLoader, bp_sys: BPSystem) -> void:
	data_loader = loader
	bp_system = bp_sys
	if skill_popup:
		skill_popup.setup(loader, bp_sys)


func begin_command_phase(p_party: Array, e_party: Array, turn_num: int) -> void:
	player_party = p_party
	enemy_party = e_party
	commands.clear()
	character_cards.clear()
	visible = true

	# Default commands for front row
	for actor in player_party:
		if actor is PlayerCharacter and actor.row == "front" and actor.is_alive():
			commands[actor.id] = {
				"type": "attack",
				"target": _get_first_alive_enemy(),
				"bp_amount": 0,
				"skill_data": null,
				"skill_name": "攻击"
			}

	turn_label.text = "第 %d 回合 — 点击角色选择技能，按住右拖增加BP" % turn_num
	_update_enemy_display()
	_build_character_columns()


func _update_enemy_display() -> void:
	for child in enemy_panel.get_children():
		child.queue_free()

	for enemy in enemy_party:
		if enemy is Enemy:
			var vbox = VBoxContainer.new()
			vbox.add_theme_constant_override("separation", 4)

			var name_lbl = Label.new()
			name_lbl.text = enemy.actor_name
			name_lbl.add_theme_font_size_override("font_size", 20)
			name_lbl.add_theme_color_override("font_color", Color.ORANGE_RED)
			vbox.add_child(name_lbl)

			# HP bar
			var hp_bar = ProgressBar.new()
			hp_bar.max_value = enemy.max_hp
			hp_bar.value = enemy.current_hp
			hp_bar.custom_minimum_size = Vector2(200, 18)
			hp_bar.show_percentage = false
			var hp_ratio = float(enemy.current_hp) / float(enemy.max_hp) if enemy.max_hp > 0 else 0.0
			var hp_color = Color(0.2, 0.8, 0.2) if hp_ratio > 0.6 else (Color(0.9, 0.7, 0.1) if hp_ratio > 0.3 else Color(0.9, 0.2, 0.1))
			var fill_style = StyleBoxFlat.new()
			fill_style.bg_color = hp_color
			hp_bar.add_theme_stylebox_override("fill", fill_style)
			vbox.add_child(hp_bar)

			var hp_lbl = Label.new()
			hp_lbl.text = "HP: %d / %d" % [enemy.current_hp, enemy.max_hp]
			hp_lbl.add_theme_font_size_override("font_size", 13)
			vbox.add_child(hp_lbl)

			# Shield + Break
			var shield_lbl = Label.new()
			var break_text = " [BREAK!]" if enemy.is_broken else ""
			shield_lbl.text = "🛡 %d / %d%s" % [enemy.current_shield, enemy.max_shield, break_text]
			shield_lbl.add_theme_font_size_override("font_size", 14)
			if enemy.is_broken:
				shield_lbl.add_theme_color_override("font_color", Color.YELLOW)
			vbox.add_child(shield_lbl)

			# Weaknesses
			var weak_str = ""
			for w in enemy.revealed_weaknesses:
				weak_str += w + " "
			var hidden = enemy.weaknesses.size() - enemy.revealed_weaknesses.size()
			for _i in range(hidden):
				weak_str += "? "
			var weak_lbl = Label.new()
			weak_lbl.text = "弱点: %s" % weak_str.strip_edges()
			weak_lbl.add_theme_font_size_override("font_size", 12)
			weak_lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.4))
			vbox.add_child(weak_lbl)

			enemy_panel.add_child(vbox)


func _build_character_columns() -> void:
	for child in front_column.get_children():
		child.queue_free()
	for child in back_column.get_children():
		child.queue_free()
	character_cards.clear()

	for actor in player_party:
		if actor is PlayerCharacter:
			var card = CharacterCard.new()
			card.setup(actor)
			card.card_clicked.connect(_on_card_clicked)
			character_cards[actor.id] = card

			# Set skill display from commands
			var cmd = commands.get(actor.id, {})
			if not cmd.is_empty():
				card.set_selected_skill(cmd.get("skill_name", "攻击"), cmd.get("bp_amount", 0))

			if actor.row == "front":
				front_column.add_child(card)
			else:
				back_column.add_child(card)


func _on_card_clicked(actor: PlayerCharacter) -> void:
	if skill_popup:
		skill_popup.show_for_actor(actor, player_party)


func _on_skill_selected(actor: PlayerCharacter, cmd: Dictionary) -> void:
	# Set target
	if cmd.get("type") != "swap":
		cmd["target"] = _get_first_alive_enemy()

	commands[actor.id] = cmd

	# Update card display
	var card = character_cards.get(actor.id)
	if card:
		card.set_selected_skill(cmd.get("skill_name", "攻击"), cmd.get("bp_amount", 0))


func _on_attack_pressed() -> void:
	if skill_popup:
		skill_popup.visible = false
	visible = false
	all_commands_ready.emit(commands)


func _get_first_alive_enemy() -> Actor:
	for enemy in enemy_party:
		if enemy.is_alive():
			return enemy
	return null
