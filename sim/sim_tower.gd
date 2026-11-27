class_name SimTower
extends SimBuilding
## A tower of a given type (see SimTowerTypes). Accepts its own kind of ammo from belts
## on all sides and fires one projectile per ammo at the monster closest to the exit.
## Without ammo it does not fire. It can be upgraded (keeping its ammo, kills and relics)
## and carries up to SimRelics.SLOTS relics that boost its stats.

const AMMO_MAX := 10  ## the tower's own magazine; the rest queues on the belt

var type: String = "arrow"
var ammo_item: int
var range_units: int
var damage: int
var cooldown_ticks: int
var projectile_speed: int
var splash: int          ## radius of area damage, 0 = target only
var cooldown: int = 0    ## ticks left until the next shot
var ammo: int = 0
var kills: int = 0
var relics: Array[String] = []


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0, p_type: String = "arrow") -> void:
	super(p_id, p_cell, p_dir)
	set_type(p_type)


## Switch to another tower type (used for upgrades). Ammo, kills and relics are kept.
func set_type(p_type: String) -> void:
	type = p_type if SimTowerTypes.TYPES.has(p_type) else "arrow"
	recompute()


## Effective stats: the type's base values with the relics applied.
func recompute() -> void:
	var t: Dictionary = SimTowerTypes.TYPES[type]
	ammo_item = t.ammo_item
	range_units = t.range
	damage = t.damage
	cooldown_ticks = t.cooldown
	projectile_speed = t.projectile_speed
	splash = t.splash
	for r in relics:
		var e: Dictionary = SimRelics.TYPES.get(r, {})
		damage = damage * e.get("damage_pct", 100) / 100
		cooldown_ticks = maxi(2, cooldown_ticks * e.get("cooldown_pct", 100) / 100)
		range_units += e.get("range_add", 0)
		if e.has("splash_pct"):
			splash = maxi(splash * e.splash_pct / 100, e.get("splash_min", 0))


func accept(item: int, _from_cell: Vector2i) -> bool:
	if item != ammo_item or ammo >= AMMO_MAX:
		return false
	ammo += 1
	return true


func state() -> Array:
	return [id, cell, type, cooldown, ammo, kills, relics]
