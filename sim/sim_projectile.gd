class_name SimProjectile
extends RefCounted
## Ett skott som söker sitt mål. Försvinner om målet dör innan träff.

var id: int
var target_id: int
var damage: int
var speed: int          ## enheter per tick
var splash: int = 0     ## radie för områdesskada vid träff
var pos: Vector2i
var prev_pos: Vector2i


func _init(p_id: int, p_pos: Vector2i, p_target: int, p_damage: int, p_speed: int) -> void:
	id = p_id
	pos = p_pos
	prev_pos = p_pos
	target_id = p_target
	damage = p_damage
	speed = p_speed
