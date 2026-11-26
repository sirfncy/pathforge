class_name SimTower
extends RefCounted
## Ett torn på en ruta. Skjuter projektiler mot monstret närmast utgången.
## Värdena är tillfälliga tills torntyper och ekonomi finns.

var id: int
var cell: Vector2i
var range_units: int = 3500   ## räckvidd i enheter (3,5 rutor)
var damage: int = 25
var cooldown_ticks: int = 20  ## 1,5 skott/s
var projectile_speed: int = 300  ## enheter/tick = 9 rutor/s
var cooldown: int = 0         ## ticks kvar tills nästa skott


func _init(p_id: int, p_cell: Vector2i) -> void:
	id = p_id
	cell = p_cell
