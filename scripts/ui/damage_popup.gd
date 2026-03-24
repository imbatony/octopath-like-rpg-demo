class_name DamagePopup
extends Node2D

var velocity: Vector2 = Vector2(0, -80)
var lifetime: float = 1.5
var elapsed: float = 0.0
var damage_label: Label
var tag_label: Label


static func create_damage(parent: Node, damage: int, pos: Vector2, is_weakness: bool, is_crit: bool, is_max_hit: bool) -> DamagePopup:
	var popup = DamagePopup.new()
	popup.position = pos
	popup.z_index = 100

	# Damage number label
	popup.damage_label = Label.new()
	popup.damage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.damage_label.text = str(damage)

	# Determine color and size
	var is_special = is_weakness or is_crit or is_max_hit
	var font_size = 36 if is_special else 26
	var font_color = Color.RED if is_special else Color.WHITE

	popup.damage_label.add_theme_font_size_override("font_size", font_size)
	popup.damage_label.add_theme_color_override("font_color", font_color)

	# Gold outline for max hit
	if is_max_hit:
		popup.damage_label.add_theme_constant_override("outline_size", 4)
		popup.damage_label.add_theme_color_override("font_outline_color", Color(1.0, 0.84, 0.0))  # Gold

	popup.add_child(popup.damage_label)

	# Tag label (弱点 / 暴击)
	if is_weakness or is_crit:
		popup.tag_label = Label.new()
		popup.tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		popup.tag_label.position = Vector2(60, -5)
		popup.tag_label.add_theme_font_size_override("font_size", 20)

		if is_weakness and is_crit:
			popup.tag_label.text = "弱点·暴击"
		elif is_weakness:
			popup.tag_label.text = "弱点"
		else:
			popup.tag_label.text = "暴击"

		popup.tag_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
		popup.tag_label.add_theme_constant_override("outline_size", 2)
		popup.tag_label.add_theme_color_override("font_outline_color", Color(0.2, 0.0, 0.0))
		popup.add_child(popup.tag_label)

	parent.add_child(popup)
	return popup


func _process(delta: float) -> void:
	elapsed += delta
	position += velocity * delta
	velocity.y += 50 * delta  # gravity

	# Scale pop effect at start
	var t = elapsed / lifetime
	if t < 0.1:
		var s = 1.0 + (1.0 - t / 0.1) * 0.3
		scale = Vector2(s, s)
	else:
		scale = Vector2(1.0, 1.0)

	# Fade out in last 30%
	if t > 0.7:
		modulate.a = clampf((1.0 - t) / 0.3, 0.0, 1.0)

	if elapsed >= lifetime:
		queue_free()
