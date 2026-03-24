class_name DamageCalculator
extends Node

signal damage_calculated(log_entry: Dictionary)

var bp_system: BPSystem
var buff_debuff_system: BuffDebuffSystem
var config: Dictionary = {}


func setup(battle_config: Dictionary, bp_sys: BPSystem, buff_sys: BuffDebuffSystem) -> void:
	config = battle_config
	bp_system = bp_sys
	buff_debuff_system = buff_sys


func calculate_damage(attacker: Actor, target: Actor, skill: Dictionary, bp_amount: int, context: Dictionary) -> Dictionary:
	var is_broken: bool = context.get("is_broken", false)
	var is_weak: bool = context.get("is_weak", false)

	var damage_type: String = skill.get("damage_type", "physical")

	# (1) Base damage = (atk - def) × skill_power
	var atk: int = attacker.p_atk if damage_type == "physical" else attacker.e_atk
	var def: int = target.p_def if damage_type == "physical" else target.e_def
	var skill_power: float = skill.get("power", 1.0)
	var base_damage: float = calculate_base_damage(atk, def, skill_power)

	# (2) Boost multiplier = 1 + boost_modifier × bp_amount
	var boost_multiplier: float = bp_system.get_boost_multiplier(skill, bp_amount) if bp_system else 1.0

	# (3) BUFF total zone = product of 5 zones
	var attacker_zones = {"active": 1.0, "passive": 1.0, "ultimate": 1.0, "beast": 1.0, "divine": 1.0}
	var target_zones = {"active": 1.0, "passive": 1.0, "ultimate": 1.0, "beast": 1.0, "divine": 1.0}
	if buff_debuff_system:
		attacker_zones = buff_debuff_system.get_zone_multipliers(attacker, damage_type)
		target_zones = buff_debuff_system.get_zone_multipliers(target, damage_type)

	var buff_zone_details = {}
	var buff_total = 1.0
	for zone_name in ["active", "passive", "ultimate", "beast", "divine"]:
		var combined: float = attacker_zones.get(zone_name, 1.0) * target_zones.get(zone_name, 1.0)
		buff_zone_details[zone_name] = combined
		buff_total *= combined

	# (4) General correction: weakness ×2.5, Break ×2.0, take higher
	var weakness_mult: float = config.get("weakness_multiplier", 2.5)
	var break_mult: float = config.get("break_damage_multiplier", 2.0)
	var general_correction: float = 1.0
	if is_weak and is_broken:
		general_correction = maxf(weakness_mult, break_mult)
	elif is_weak:
		general_correction = weakness_mult
	elif is_broken:
		general_correction = break_mult

	# (5) Grade correction
	var grade_table: Dictionary = config.get("grade_base_table", {"1": 1.68, "2": 2.0, "3": 2.3})
	var attacker_grade_key = str(attacker.grade)
	var target_grade_key = str(target.grade)
	var attacker_grade_val: float = grade_table.get(attacker_grade_key, 1.0)
	var target_grade_val: float = grade_table.get(target_grade_key, 1.0)
	var grade_multiplier: float = attacker_grade_val / target_grade_val if target_grade_val > 0.0 else 1.0

	# (6) Critical hit
	var crit_rate: float = config.get("crit_rate_base", 0.05)
	var crit_damage_mult: float = config.get("crit_damage_multiplier", 1.25)
	var is_critical: bool = randf() < crit_rate
	var crit_multiplier: float = crit_damage_mult if is_critical else 1.0

	# (7) Hit count
	var hit_count: int = bp_system.get_boost_hit_count(skill, bp_amount) if bp_system else int(skill.get("hit_count", 1))
	if hit_count < 1:
		hit_count = 1

	# Calculate per-hit damage
	var min_threshold: int = int(config.get("min_damage_threshold", 10))
	var rand_min: float = config.get("random_variance_min", 0.98)
	var rand_max: float = config.get("random_variance_max", 1.02)

	var hits: Array = []
	var total_damage: int = 0

	for _i in range(hit_count):
		# (7) Random variance per hit
		var random_factor: float = randf_range(rand_min, rand_max)

		var per_hit: float = base_damage * boost_multiplier * buff_total * general_correction * grade_multiplier * crit_multiplier * random_factor

		# (8) Low damage override
		var per_hit_int: int
		if per_hit < min_threshold:
			per_hit_int = randi_range(1, 10)
		else:
			per_hit_int = int(per_hit)

		if per_hit_int < 0:
			per_hit_int = 0

		hits.append(per_hit_int)
		total_damage += per_hit_int

	# Build log
	var log_entry = {
		"attacker": attacker.actor_name,
		"target": target.actor_name,
		"skill": skill.get("name", ""),
		"total_damage": total_damage,
		"hits": hits,
		"is_critical": is_critical,
		"is_weakness": is_weak,
		"is_broken": is_broken,
		"log": {
			"base_damage": base_damage,
			"skill_power": skill_power,
			"boost_multiplier": boost_multiplier,
			"buff_zones": buff_zone_details,
			"buff_total": buff_total,
			"weakness_multiplier": general_correction,
			"grade_multiplier": grade_multiplier,
			"crit_multiplier": crit_multiplier,
			"random_factor": 0.0,  # Varies per hit
			"final_per_hit": hits[0] if hits.size() > 0 else 0,
			"hit_count": hit_count,
			"total": total_damage
		}
	}

	damage_calculated.emit(log_entry)

	print("[DamageCalc] %s -> %s (%s): base=%.1f, boost=%.2f, buff=%.2f, weakness=%.2f, grade=%.2f, crit=%.2f, hits=%s, total=%d" % [
		attacker.actor_name, target.actor_name, skill.get("name", ""),
		base_damage, boost_multiplier, buff_total, general_correction,
		grade_multiplier, crit_multiplier, str(hits), total_damage
	])

	return log_entry


func calculate_base_damage(atk: int, def: int, power: float) -> float:
	var raw: float = float(atk - def) * power
	return maxf(raw, 0.0)
