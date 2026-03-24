class_name SkillSelectPopup
extends PanelContainer

signal skill_selected(actor: PlayerCharacter, command: Dictionary)

var actor: PlayerCharacter
var data_loader: DataLoader
var bp_system: BPSystem
var player_party: Array = []

var skill_buttons: Array = []
var drag_start_x: float = 0.0
var dragging_button: Control = null
var dragging_skill: Dictionary = {}
var dragging_bp: int = 0
var bp_per_pixel: float = 0.005  # BP per pixel dragged


func _ready() -> void:
	visible = false
	z_index = 10


func setup(loader: DataLoader, bp_sys: BPSystem) -> void:
	data_loader = loader
	bp_system = bp_sys


func show_for_actor(p_actor: PlayerCharacter, p_party: Array) -> void:
	actor = p_actor
	player_party = p_party
	_build_popup()
	visible = true


func _build_popup() -> void:
	for child in get_children():
		child.queue_free()
	skill_buttons.clear()

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	# Title
	var title = Label.new()
	title.text = "%s - 选择技能" % actor.actor_name
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sep = HSeparator.new()
	vbox.add_child(sep)

	var hint = Label.new()
	hint.text = "← 点击选择 | 按住右拖增加BP →"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

	# Normal attack
	_add_skill_row(vbox, {"id": "_normal_attack", "name": "攻击", "sp_cost": 0, "boost_modifier": 1.0, "boost_type": "hit_count"}, true)

	# Skills from data
	if data_loader:
		for skill_id in actor.skill_ids:
			var skill = data_loader.get_skill_by_id(skill_id)
			if not skill.is_empty():
				var can_use = actor.current_sp >= int(skill.get("sp_cost", 0))
				_add_skill_row(vbox, skill, can_use)

	# Swap option
	for other in player_party:
		if other is PlayerCharacter and other.row == "back" and other.is_alive():
			var swap_row = HBoxContainer.new()
			var swap_btn = Button.new()
			swap_btn.text = "↔ 交换 (%s)" % other.actor_name
			swap_btn.custom_minimum_size = Vector2(250, 32)
			var other_ref = other
			swap_btn.pressed.connect(func(): _on_swap_selected(other_ref))
			swap_row.add_child(swap_btn)
			vbox.add_child(swap_row)
			break

	# Cancel
	var cancel = Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(250, 28)
	cancel.pressed.connect(func(): visible = false)
	vbox.add_child(cancel)


func _add_skill_row(parent: VBoxContainer, skill: Dictionary, can_use: bool) -> void:
	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(260, 36)

	var btn = Button.new()
	var sp_cost = int(skill.get("sp_cost", 0))
	var skill_name = skill.get("name", "?")
	if sp_cost > 0:
		btn.text = "%s (SP:%d)" % [skill_name, sp_cost]
	else:
		btn.text = skill_name
	btn.custom_minimum_size = Vector2(200, 34)
	btn.disabled = not can_use
	btn.focus_mode = Control.FOCUS_NONE

	# BP level label (shown during drag)
	var lv_label = Label.new()
	lv_label.text = ""
	lv_label.add_theme_font_size_override("font_size", 14)
	lv_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.0))
	lv_label.custom_minimum_size = Vector2(50, 0)

	if can_use:
		var skill_ref = skill
		var lv_ref = lv_label
		btn.gui_input.connect(func(event: InputEvent): _on_skill_input(event, btn, skill_ref, lv_ref))

	row.add_child(btn)
	row.add_child(lv_label)
	parent.add_child(row)


func _on_skill_input(event: InputEvent, btn: Button, skill: Dictionary, lv_label: Label) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# Start potential drag
				drag_start_x = event.global_position.x
				dragging_button = btn
				dragging_skill = skill
				dragging_bp = 0
				lv_label.text = ""
			else:
				# Released
				if dragging_button == btn:
					if dragging_bp == 0:
						# Simple click — select with 0 BP
						_emit_skill(skill, 0)
					else:
						# Drag release — select with accumulated BP
						_emit_skill(skill, dragging_bp)
					dragging_button = null
					lv_label.text = ""

	elif event is InputEventMouseMotion and dragging_button == btn:
		var drag_distance = event.global_position.x - drag_start_x
		if drag_distance > 20:
			var max_bp = mini(actor.bp, 3)
			if bp_system and bp_system.config:
				max_bp = mini(actor.bp, int(bp_system.config.get("bp_boost_max", 3)))
			dragging_bp = clampi(int((drag_distance - 20) * bp_per_pixel * 3), 0, max_bp)

			if dragging_bp > 0:
				lv_label.text = "Lv.%d" % (dragging_bp + 1)
			else:
				lv_label.text = ""
		else:
			dragging_bp = 0
			lv_label.text = ""


func _emit_skill(skill: Dictionary, bp_amount: int) -> void:
	var cmd: Dictionary
	if skill.get("id", "") == "_normal_attack":
		cmd = {
			"type": "attack",
			"target": null,
			"bp_amount": bp_amount,
			"skill_name": "攻击"
		}
	else:
		cmd = {
			"type": "skill",
			"target": null,
			"skill_id": skill.get("id", ""),
			"skill_data": skill,
			"bp_amount": bp_amount,
			"skill_name": skill.get("name", "?")
		}
	visible = false
	skill_selected.emit(actor, cmd)


func _on_swap_selected(swap_target: PlayerCharacter) -> void:
	var cmd = {
		"type": "swap",
		"swap_target": swap_target,
		"bp_amount": 0,
		"skill_name": "↔ " + swap_target.actor_name
	}
	visible = false
	skill_selected.emit(actor, cmd)
