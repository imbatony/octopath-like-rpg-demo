class_name CharacterCard
extends PanelContainer

signal card_clicked(actor: PlayerCharacter)

var actor: PlayerCharacter
var hp_bar: ProgressBar
var hp_label: Label
var sp_label: Label
var bp_container: HBoxContainer
var skill_label: Label
var name_label: Label
var job_label: Label
var ult_bar: ProgressBar
var selected_skill_name: String = "普通攻击"
var selected_bp: int = 0


func setup(p_actor: PlayerCharacter) -> void:
	actor = p_actor
	custom_minimum_size = Vector2(180, 220)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	add_child(vbox)

	# Row 1: Job/Class name + level
	var header = HBoxContainer.new()
	vbox.add_child(header)

	var job_icon = ColorRect.new()
	job_icon.custom_minimum_size = Vector2(24, 24)
	job_icon.color = _get_element_color(actor.element)
	header.add_child(job_icon)

	name_label = Label.new()
	name_label.text = actor.actor_name
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)

	job_label = Label.new()
	job_label.text = _get_weapon_label(actor.weapon_type)
	job_label.add_theme_font_size_override("font_size", 11)
	job_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	header.add_child(job_label)

	# Row 2: Ultimate gauge (placeholder)
	ult_bar = ProgressBar.new()
	ult_bar.max_value = 100
	ult_bar.value = 0
	ult_bar.custom_minimum_size = Vector2(0, 8)
	ult_bar.show_percentage = false
	var ult_style = StyleBoxFlat.new()
	ult_style.bg_color = Color(0.15, 0.3, 0.5)
	ult_bar.add_theme_stylebox_override("fill", ult_style)
	vbox.add_child(ult_bar)

	# Row 3: BP dots
	bp_container = HBoxContainer.new()
	bp_container.add_theme_constant_override("separation", 3)
	bp_container.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(bp_container)
	_update_bp_display()

	# Row 4: HP bar
	hp_bar = ProgressBar.new()
	hp_bar.max_value = actor.max_hp
	hp_bar.value = actor.current_hp
	hp_bar.custom_minimum_size = Vector2(0, 14)
	hp_bar.show_percentage = false
	vbox.add_child(hp_bar)
	_update_hp_bar_color()

	# Row 5: HP / SP labels
	var stats_row = HBoxContainer.new()
	vbox.add_child(stats_row)

	var hp_icon = Label.new()
	hp_icon.text = "♥"
	hp_icon.add_theme_font_size_override("font_size", 11)
	hp_icon.add_theme_color_override("font_color", Color.GREEN)
	stats_row.add_child(hp_icon)

	hp_label = Label.new()
	hp_label.text = "%d" % actor.current_hp
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_row.add_child(hp_label)

	var sp_icon = Label.new()
	sp_icon.text = "♦"
	sp_icon.add_theme_font_size_override("font_size", 11)
	sp_icon.add_theme_color_override("font_color", Color.CORNFLOWER_BLUE)
	stats_row.add_child(sp_icon)

	sp_label = Label.new()
	sp_label.text = "%d" % actor.current_sp
	sp_label.add_theme_font_size_override("font_size", 12)
	stats_row.add_child(sp_label)

	# Row 6: Selected skill
	var skill_separator = HSeparator.new()
	vbox.add_child(skill_separator)

	skill_label = Label.new()
	skill_label.text = "普通攻击"
	skill_label.add_theme_font_size_override("font_size", 12)
	skill_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.5))
	skill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(skill_label)

	# Make clickable
	gui_input.connect(_on_gui_input)


func update_display() -> void:
	if actor == null:
		return
	hp_bar.value = actor.current_hp
	hp_label.text = "%d" % actor.current_hp
	sp_label.text = "%d" % actor.current_sp
	_update_hp_bar_color()
	_update_bp_display()

	var lv_str = ""
	if selected_bp > 0:
		lv_str = " Lv.%d" % (selected_bp + 1)
	skill_label.text = selected_skill_name + lv_str

	if not actor.is_alive():
		modulate = Color(0.4, 0.4, 0.4)


func set_selected_skill(skill_name: String, bp_amount: int) -> void:
	selected_skill_name = skill_name
	selected_bp = bp_amount
	update_display()


func _update_hp_bar_color() -> void:
	if actor == null:
		return
	var ratio = float(actor.current_hp) / float(actor.max_hp) if actor.max_hp > 0 else 0.0
	var bar_color: Color
	if ratio > 0.6:
		bar_color = Color(0.2, 0.8, 0.2)  # Green
	elif ratio > 0.3:
		bar_color = Color(0.9, 0.7, 0.1)  # Yellow
	else:
		bar_color = Color(0.9, 0.2, 0.1)  # Red

	var fill_style = StyleBoxFlat.new()
	fill_style.bg_color = bar_color
	hp_bar.add_theme_stylebox_override("fill", fill_style)


func _update_bp_display() -> void:
	if actor == null:
		return
	for child in bp_container.get_children():
		child.queue_free()

	for i in range(5):
		var dot = Label.new()
		if i < actor.bp:
			dot.text = "◆"
			dot.add_theme_color_override("font_color", Color(1.0, 0.85, 0.0))
		else:
			dot.text = "◇"
			dot.add_theme_color_override("font_color", Color(0.4, 0.4, 0.4))
		dot.add_theme_font_size_override("font_size", 14)
		bp_container.add_child(dot)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if actor and actor.is_alive() and actor.row == "front":
			card_clicked.emit(actor)


func _get_element_color(element: String) -> Color:
	match element:
		"fire": return Color(0.9, 0.3, 0.1)
		"ice": return Color(0.3, 0.7, 1.0)
		"lightning": return Color(1.0, 1.0, 0.3)
		"wind": return Color(0.3, 0.9, 0.5)
		"light": return Color(1.0, 1.0, 0.8)
		"dark": return Color(0.5, 0.2, 0.7)
		_: return Color(0.5, 0.5, 0.5)


func _get_weapon_label(weapon: String) -> String:
	match weapon:
		"sword": return "剑"
		"spear": return "枪"
		"dagger": return "短剑"
		"axe": return "斧"
		"bow": return "弓"
		"staff": return "杖"
		_: return weapon
