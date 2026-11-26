class_name SimTower
extends SimBuilding
## Ett torn av en viss typ (se SimTowerTypes). Tar emot sin egen sorts ammo från band
## på alla sidor och skjuter en projektil per ammo mot monstret närmast utgången.
## Utan ammo skjuter det inte.

const AMMO_MAX := 10  ## tornets eget magasin; resten köar på bandet

var type: String = "gun"
var ammo_item: int
var range_units: int
var damage: int
var cooldown_ticks: int
var projectile_speed: int
var splash: int          ## radie för områdesskada, 0 = bara målet
var cooldown: int = 0    ## ticks kvar tills nästa skott
var ammo: int = 0


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0, p_type: String = "gun") -> void:
	super(p_id, p_cell, p_dir)
	type = p_type if SimTowerTypes.TYPES.has(p_type) else "gun"
	var t: Dictionary = SimTowerTypes.TYPES[type]
	ammo_item = t.ammo_item
	range_units = t.range
	damage = t.damage
	cooldown_ticks = t.cooldown
	projectile_speed = t.projectile_speed
	splash = t.splash


func accept(item: int, _from_cell: Vector2i) -> bool:
	if item != ammo_item or ammo >= AMMO_MAX:
		return false
	ammo += 1
	return true


func state() -> Array:
	return [id, cell, type, cooldown, ammo]
