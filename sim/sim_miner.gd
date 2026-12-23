class_name SimMiner
extends SimBuilding
## Miner on a node. Extracts the node's raw material (mineral or metal) at regular
## intervals and hands it to any neighbour that takes it – a belt or factory on any side.
## Its rotation does not matter. Outputs take turns (round robin) so several belts share
## the output fairly, and the order is deterministic.

const INTERVAL := 15   ## ticks per item at level 1 = 120 per minute (more than a Mk1 belt carries)
const INTERVAL_L2 := 10  ## level 2 = 180 per minute
const TIERS := {Item.MINERAL: 2, Item.IRON: 3, Item.AETHER: 4}  ## the Town Hall tier that these need
const BUFFER_MAX := 1  ## holds only the piece just mined: a mine stores nothing
## Cost of upgrading to level 2: harvesters pay wood, mines pay stone.
const UPGRADE_COST := 40

var buffer: int = 0
var item: int = Item.MINERAL  ## set from the node when the miner is built
var timer: int = 0
var level: int = 1
var next_side: int = 0         ## which side gets the next item first (0..3, index in DIRS)


func interval() -> int:
	return INTERVAL_L2 if level >= 2 else INTERVAL


func upgrade_cost() -> Dictionary:
	return {Item.WOOD if self is SimHarvester else Item.STONE: UPGRADE_COST}


func tick(world: SimWorld) -> void:
	if buffer < BUFFER_MAX:
		timer += work(world)
		if timer >= interval():
			timer = 0
			buffer += 1
	if buffer <= 0:
		return
	for i in 4:
		var side := (next_side + i) % 4
		var target: SimBuilding = world.building_at(cell + DIRS[side])
		if target is SimBelt and not world.belt_starts_at(target, cell):
			continue  # a belt that only runs past
		if target != null and not (target is SimTower) and target.accept(item, cell):
			buffer -= 1
			next_side = (side + 1) % 4
			return


func state() -> Array:
	return [id, cell, dir, item, buffer, timer, next_side, level]
