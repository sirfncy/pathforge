class_name SimBelt
extends SimBuilding
## A belt that carries one item at a time from one edge to the other
## and hands it to the cell in the belt's direction.

const SPEED := 34  ## units per tick: a cell in ~1 s, about 60 items a minute (Mk1)

var walled := false  ## a Wall hole: the belt runs through a wall here, and monsters cannot pass
var item: int = Item.NONE
var progress: int = 0  ## 0 = just entered, UNIT = at the exit
var passed: int = 0    ## items handed on so far (for throughput stats; not part of the game state)
var tier := 1  ## 1 wood, 2 stone and wood, 3 iron: each tier runs faster
var elevated := false  ## a raised belt (bridge) standing over a ground belt; see SimWorld.bridges


func accept(p_item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if item != Item.NONE or from_cell == front():
		return false  # occupied, or an attempt to feed in from the back
	item = p_item
	progress = 0
	return true


## Units per tick for this belt's tier.
func speed() -> int:
	return [SPEED, SPEED, 50, 67][tier]  # 60, 90 and 120 items a minute


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + speed(), SimWorld.UNIT)
	if progress >= SimWorld.UNIT and push_front(world, item):
		item = Item.NONE
		progress = 0
		passed += 1


## Raised belts pass to the raised belt in front, else down onto whatever is there (a ramp
## down). A ground belt whose front has a raised belt pointing the same way feeds up onto it
## (a ramp up) – unless this belt itself lies under a bridge.
func push_front(world: SimWorld, p_item: int) -> bool:
	var f := front()
	var up: SimBelt = world.bridges.get(f)
	if up != null and (elevated or (up.dir == dir and not world.bridges.has(cell))):
		return up.accept(p_item, cell)
	if elevated:
		var below: SimBuilding = world.building_at(f)
		return below != null and below.accept(p_item, cell)
	return super(world, p_item)


func state() -> Array:
	return [id, cell, dir, item, progress, elevated]
