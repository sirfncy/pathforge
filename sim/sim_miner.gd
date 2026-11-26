class_name SimMiner
extends SimBuilding
## Gruva på en nod. Bryter nodens råvara (mineral eller metall) med jämna
## mellanrum och lämnar den till bandet (eller byggnaden) framför sig.

const INTERVAL := 45   ## ticks per mineral = 40 per minut
const BUFFER_MAX := 5

var buffer: int = 0
var item: int = Item.MINERAL  ## sätts från noden när gruvan byggs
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
