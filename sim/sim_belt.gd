class_name SimBelt
extends SimBuilding
## A belt that carries one item at a time from one edge to the other
## and hands it to the cell in the belt's direction.

const SPEED := 67  ## units per tick, about 2 cells/s

var item: int = Item.NONE
var progress: int = 0  ## 0 = just entered, UNIT = at the exit
var passed: int = 0    ## items handed on so far (for throughput stats; not part of the game state)


func accept(p_item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if item != Item.NONE or from_cell == front():
		return false  # occupied, or an attempt to feed in from the back
	item = p_item
	progress = 0
	return true


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + SPEED, SimWorld.UNIT)
	if progress >= SimWorld.UNIT and push_front(world, item):
		item = Item.NONE
		progress = 0
		passed += 1


func state() -> Array:
	return [id, cell, dir, item, progress]
