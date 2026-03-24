class_name Enemy
extends Actor

var weaknesses: Array = []
var max_shield: int = 0
var current_shield: int = 0
var is_broken: bool = false
var break_duration: int = 1
var break_remaining_turns: int = 0
var revealed_weaknesses: Array = []
var skill_ids: Array = []


func init_from_data(data: Dictionary) -> void:
	id = data.get("id", "")
	actor_name = data.get("name", "")
	max_hp = int(data.get("max_hp", 0))
	current_hp = max_hp
	max_sp = int(data.get("max_sp", 0))
	current_sp = max_sp
	p_atk = int(data.get("p_atk", 0))
	p_def = int(data.get("p_def", 0))
	e_atk = int(data.get("e_atk", 0))
	e_def = int(data.get("e_def", 0))
	speed = int(data.get("speed", 0))
	grade = int(data.get("grade", 1))
	weaknesses = data.get("weaknesses", [])
	max_shield = int(data.get("max_shield", 0))
	current_shield = max_shield
	break_duration = int(data.get("break_duration", 1))
	skill_ids = data.get("skill_ids", [])
	is_broken = false
	break_remaining_turns = 0
	revealed_weaknesses = []
