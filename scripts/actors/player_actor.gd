class_name PlayerCharacter
extends Actor

var bp: int = 1
var bp_consumed_this_turn: bool = false
var row: String = "front"
var weapon_type: String = ""
var element: String = ""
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
	weapon_type = data.get("weapon_type", "")
	element = data.get("element", "")
	skill_ids = data.get("skill_ids", [])
	bp = 1
	bp_consumed_this_turn = false


func swap_row(new_row: String) -> void:
	var old_row = row
	if old_row == new_row:
		return
	row = new_row
	row_changed.emit(self, old_row, new_row)


func swap_with(other: PlayerCharacter) -> void:
	var my_row = row
	var other_row = other.row
	swap_row(other_row)
	other.swap_row(my_row)
