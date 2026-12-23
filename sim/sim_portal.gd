class_name SimPortal
extends SimBuilding
## The Portal: a ring of stones in the monsters' road, which they walk over as they do over belts.
## While it is charged, those that step into it stand at the start of the road again; each of them
## goes back only once. It runs on aether energy from belts, and there is one in every game.

const ENERGY_MAX := 100  ## what it holds; a belt waits while it is full
const COST := 10         ## energy to send one monster back …
const COST_BOSS := 50    ## … and a boss

var energy := 0


func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0 or item != Item.AETHER_ENERGY or energy >= ENERGY_MAX:
		return false
	energy += 1
	return true


static func cost(boss: bool) -> int:
	return COST_BOSS if boss else COST


func state() -> Array:
	return [id, cell, energy]
