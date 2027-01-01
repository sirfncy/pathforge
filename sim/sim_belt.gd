class_name SimBelt
extends SimBuilding
## A belt that carries one item at a time from one edge to the other
## and hands it to the cell in the belt's direction.

## Units per tick: a cell in about a second. A full line loses a tick at every hand-over; with that it still
## carries the 60, 90 or 120 items a minute that it is said to.
const SPEED := 36

var walled := false  ## a Wall hole: the belt runs through a wall here, and monsters cannot pass
var item: int = Item.NONE
var progress: int = 0  ## 0 = just entered, UNIT = at the exit
var flow := SimFlow.new()  ## what it hands on
var tier := 1  ## 1 wood, 2 stone and wood, 3 iron: each tier runs faster
var paid := 1  ## the tier that was paid for: a Wall hole runs as fast as its line, for nothing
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
	return [SPEED, SPEED, 56, 72][tier]  # 60, 90 and 120 items a minute


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + speed(), SimWorld.UNIT)
	if progress >= SimWorld.UNIT and push_front(world, item):
		item = Item.NONE
		progress = 0
		flow.note(world.tick)


## To the belt, raised or not, or the building that it leads to (SimWorld.next_of).
func push_front(world: SimWorld, p_item: int) -> bool:
	var to := world.next_of(self)
	return to != null and world.may_join(self, to, p_item) and to.accept(p_item, cell)


func state() -> Array:
	return [id, cell, dir, item, progress, elevated]
