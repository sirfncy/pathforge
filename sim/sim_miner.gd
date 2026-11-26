class_name SimMiner
extends SimBuilding
## Miner on a node. Extracts the node's raw material (mineral or metal) at regular
## intervals and hands it to the belt (or building) in front of it.

const INTERVAL := 45   ## ticks per mineral = 40 per minute
const BUFFER_MAX := 5

var buffer: int = 0
var item: int = Item.MINERAL  ## set from the node when the miner is built
var timer: int = 0


func tick(world: SimWorld) -> void:
	if buffer < BUFFER_MAX:
		timer += 1
		if timer >= INTERVAL:
			timer = 0
			buffer += 1
	if buffer > 0 and push_front(world, item):
		buffer -= 1


func state() -> Array:
	return [id, cell, dir, item, buffer, timer]
