class_name StatusPanel
extends Control

var player_party: Array = []
var enemy_party: Array = []

var player_container: VBoxContainer
var enemy_container: VBoxContainer
var title_label: Label


func _ready() -> void:
	# Build UI structure dynamically
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 0.45
	offset_left = 10
	offset_top = 10
	offset_right = -10

	var main_box = HBoxContainer.new()
	main_box.anchor_right = 1.0
	main_box.anchor_bottom = 1.0
	add_child(main_box)

	# Player side
	var player_panel = PanelContainer.new()
	player_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.add_child(player_panel)
	var player_vbox = VBoxContainer.new()
	player_panel.add_child(player_vbox)
	var player_title = Label.new()
	player_title.text = "=== 我方队伍 ==="
	player_title.add_theme_color_override("font_color", Color.CYAN)
	player_vbox.add_child(player_title)
	player_container = VBoxContainer.new()
	player_container.name = "PlayerContainer"
	player_vbox.add_child(player_container)

	# Enemy side
	var enemy_panel = PanelContainer.new()
	enemy_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.add_child(enemy_panel)
	var enemy_vbox = VBoxContainer.new()
	enemy_panel.add_child(enemy_vbox)
	var enemy_title = Label.new()
	enemy_title.text = "=== 敌方 ==="
	enemy_title.add_theme_color_override("font_color", Color.RED)
	enemy_vbox.add_child(enemy_title)
	enemy_container = VBoxContainer.new()
	enemy_container.name = "EnemyContainer"
	enemy_vbox.add_child(enemy_container)


func setup(p_party: Array, e_party: Array) -> void:
	player_party = p_party
	enemy_party = e_party

	# Connect signals
	for actor in player_party:
		if actor is Actor:
			actor.hp_changed.connect(_on_actor_hp_changed)
			actor.sp_changed.connect(_on_actor_sp_changed)
	for enemy in enemy_party:
		if enemy is Actor:
			enemy.hp_changed.connect(_on_actor_hp_changed)

	update_display()


func update_display() -> void:
	_update_player_display()
	_update_enemy_display()


func _update_player_display() -> void:
	if player_container == null:
		return

	for child in player_container.get_children():
		child.queue_free()

	for actor in player_party:
		if actor is PlayerCharacter:
			var label = Label.new()
			var row_tag = "[F]" if actor.row == "front" else "[B]"
			label.text = "%s %s HP:%d/%d SP:%d/%d BP:%d" % [
				row_tag, actor.actor_name,
				actor.current_hp, actor.max_hp,
				actor.current_sp, actor.max_sp,
				actor.bp
			]
			if not actor.is_alive():
				label.modulate = Color(0.5, 0.5, 0.5)
			player_container.add_child(label)


func _update_enemy_display() -> void:
	if enemy_container == null:
		return

	for child in enemy_container.get_children():
		child.queue_free()

	for enemy in enemy_party:
		if enemy is Enemy:
			var label = Label.new()
			var break_tag = " [BREAK]" if enemy.is_broken else ""
			var weakness_str = ", ".join(enemy.revealed_weaknesses) if enemy.revealed_weaknesses.size() > 0 else "???"
			label.text = "%s HP:%d/%d Shield:%d/%d%s Weak:[%s]" % [
				enemy.actor_name,
				enemy.current_hp, enemy.max_hp,
				enemy.current_shield, enemy.max_shield,
				break_tag, weakness_str
			]
			if not enemy.is_alive():
				label.modulate = Color(0.5, 0.5, 0.5)
			enemy_container.add_child(label)


func _on_actor_hp_changed(_actor: Actor, _old_hp: int, _new_hp: int) -> void:
	update_display()


func _on_actor_sp_changed(_actor: Actor, _old_sp: int, _new_sp: int) -> void:
	update_display()
