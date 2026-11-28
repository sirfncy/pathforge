class_name SimProjectile
extends RefCounted
## A homing shot. Disappears if the target dies before impact.

var id: int
var target_id: int
var damage: int
var speed: int          ## units per tick
var splash: int = 0     ## radius of area damage on impact
var magic := false  ## fired with magic ammo (display only)
var source_id: int = 0  ## the tower that fired it (credited with kills)
var spread: int = 0     ## index in a volley: the shot lands this far from the target (SPREAD)

## Where the shots of a volley land, relative to the target (units).
const SPREAD: Array[Vector2i] = [Vector2i(0, 0), Vector2i(550, -320), Vector2i(-480, 420)]


func aim(target_pos: Vector2i) -> Vector2i:
	return target_pos + SPREAD[spread % SPREAD.size()]
var pos: Vector2i
var prev_pos: Vector2i


func _init(p_id: int, p_pos: Vector2i, p_target: int, p_damage: int, p_speed: int) -> void:
	id = p_id
	pos = p_pos
	prev_pos = p_pos
	target_id = p_target
	damage = p_damage
	speed = p_speed
