class_name SimPortal
extends SimBuilding
## The Portal: a ring of stones in the monsters' road, which they walk over as they do over belts.
## The first that steps into it while it is open stands at the start of the road again, and the
## Portal closes. It opens by itself for the next wave, when belts have filled it with aether energy
## again. There is one in every game, and it goes to each monster only once.

const ENERGY_MAX := 100  ## what it takes to open; a belt waits while it is full

var energy := 0
var open := false
var used_in := 0  ## how many waves had come when it last took a monster


## It has no outlet: a splitter on any side feeds it.
func front() -> Vector2i:
	return cell


func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0 or item != Item.AETHER_ENERGY or energy >= ENERGY_MAX:
		return false
	energy += 1
	return true


func tick(world: SimWorld) -> void:
	if open or (energy < ENERGY_MAX and not world.infinite_ammo):
		return
	if used_in < world.wave_starts.size() or used_in <= world.waves_cleared:  # a new wave has come, or that one is over
		open = true
		world.events.append({"type": "portal_open", "pos": SimWorld.cell_center(cell)})


## A monster has gone through it: that takes all it holds.
func close(waves: int) -> void:
	open = false
	energy = 0
	used_in = waves


func state() -> Array:
	return [id, cell, energy, open, used_in]
