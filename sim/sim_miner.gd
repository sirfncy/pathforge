class_name SimMiner
extends SimBuilding
## Miner on a node. Extracts the node's raw material (mineral or metal) at regular
## intervals and hands it to any neighbour that takes it – a belt or factory on any side.
## Its rotation does not matter. Outputs take turns (round robin) so several belts share
## the output fairly, and the order is deterministic.

const INTERVAL := 45   ## ticks per mineral = 40 per minute
const BUFFER_MAX := 5

var buffer: int = 0
var item: int = Item.MINERAL  ## set from the node when the miner is built
var timer: int = 0
var next_side: int = 0         ## which side gets the next item first (0..3, index in DIRS)


func tick(world: SimWorld) -> void:
	if buffer < BUFFER_MAX:
		timer += 1
		if timer >= INTERVAL:
			timer = 0
			buffer += 1
	if buffer <= 0:
		return
	for i in 4:
		var side := (next_side + i) % 4
		var target: SimBuilding = world.buildings.get(cell + DIRS[side])
		if target != null and not (target is SimTower) and target.accept(item, cell):
			buffer -= 1
			next_side = (side + 1) % 4
			return


func state() -> Array:
	return [id, cell, dir, item, buffer, timer, next_side]
