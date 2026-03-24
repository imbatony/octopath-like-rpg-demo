class_name Actor
extends Node

signal hp_changed(actor, old_hp: int, new_hp: int)
signal sp_changed(actor, old_sp: int, new_sp: int)
signal actor_defeated(actor)
signal row_changed(actor, old_row: String, new_row: String)

var id: String = ""
var actor_name: String = ""
var max_hp: int = 0
var current_hp: int = 0
var max_sp: int = 0
var current_sp: int = 0
var p_atk: int = 0
var p_def: int = 0
var e_atk: int = 0
var e_def: int = 0
var speed: int = 0
var grade: int = 1
var status_effects: Array = []


func take_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	var old_hp = current_hp
	var actual = mini(amount, current_hp)
	current_hp -= actual
	hp_changed.emit(self, old_hp, current_hp)
	if current_hp <= 0:
		actor_defeated.emit(self)
	return actual


func heal_hp(amount: int) -> int:
	if amount <= 0:
		return 0
	var old_hp = current_hp
	var actual = mini(amount, max_hp - current_hp)
	current_hp += actual
	hp_changed.emit(self, old_hp, current_hp)
	return actual


func consume_sp(amount: int) -> bool:
	if amount > current_sp:
		return false
	var old_sp = current_sp
	current_sp -= amount
	sp_changed.emit(self, old_sp, current_sp)
	return true


func restore_sp(amount: int) -> int:
	if amount <= 0:
		return 0
	var old_sp = current_sp
	var actual = mini(amount, max_sp - current_sp)
	current_sp += actual
	sp_changed.emit(self, old_sp, current_sp)
	return actual


func is_alive() -> bool:
	return current_hp > 0


func swap_row(new_row: String) -> void:
	pass  # Overridden in PlayerCharacter
