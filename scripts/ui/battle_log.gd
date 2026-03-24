class_name BattleLog
extends Node

var log_history: Array = []


func connect_to_damage_calculator(damage_calc: DamageCalculator) -> void:
	damage_calc.damage_calculated.connect(_on_damage_calculated)


func _on_damage_calculated(log_entry: Dictionary) -> void:
	log_history.append(log_entry)
	_print_log(log_entry)


func _print_log(entry: Dictionary) -> void:
	var log: Dictionary = entry.get("log", {})
	var zones: Dictionary = log.get("buff_zones", {})

	var output = "[DamageCalc] %s -> %s (%s):\n" % [
		entry.get("attacker", "?"),
		entry.get("target", "?"),
		entry.get("skill", "?")
	]
	output += "  base_damage = %.1f (power: %.2f)\n" % [log.get("base_damage", 0), log.get("skill_power", 0)]
	output += "  boost_multiplier = %.2f\n" % log.get("boost_multiplier", 1.0)
	output += "  buff_zones = { active: %.2f, passive: %.2f, ultimate: %.2f, beast: %.2f, divine: %.2f }\n" % [
		zones.get("active", 1.0), zones.get("passive", 1.0), zones.get("ultimate", 1.0),
		zones.get("beast", 1.0), zones.get("divine", 1.0)
	]
	output += "  buff_total = %.2f\n" % log.get("buff_total", 1.0)
	output += "  weakness_multiplier = %.2f\n" % log.get("weakness_multiplier", 1.0)
	output += "  grade_multiplier = %.2f\n" % log.get("grade_multiplier", 1.0)
	output += "  crit_multiplier = %.2f%s\n" % [log.get("crit_multiplier", 1.0), " (CRIT!)" if entry.get("is_critical", false) else ""]
	output += "  hit_count = %d\n" % log.get("hit_count", 1)
	output += "  hits = %s\n" % str(entry.get("hits", []))
	output += "  total_damage = %d" % entry.get("total_damage", 0)

	print(output)


func add_message(msg: String) -> void:
	print(msg)


func get_history() -> Array:
	return log_history.duplicate(true)
