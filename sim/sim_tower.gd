class_name SimTower
extends SimBuilding
## Ett torn. Tar emot ammo från band på alla sidor och skjuter en projektil
## per ammo mot monstret närmast utgången. Utan ammo skjuter det inte.
## Värdena är tillfälliga tills torntyper finns.

const AMMO_MAX := 20

var range_units: int = 3500   ## räckvidd i enheter (3,5 rutor)
var damage: int = 25
var cooldown_ticks: int = 20  ## 1,5 skott/s
var projectile_speed: int = 300  ## enheter/tick = 9 rutor/s
var cooldown: int = 0         ## ticks kvar tills nästa skott
var ammo: int = 0


func accept(item: int, _from_cell: Vector2i) -> bool:
	if item != Item.AMMO or ammo >= AMMO_MAX:
		return false
	ammo += 1
	return true


func state() -> Array:
	return [id, cell, cooldown, ammo]
