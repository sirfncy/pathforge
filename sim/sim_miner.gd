class_name SimMiner
extends SimBuilding
## Gruva på en mineralnod. Bryter ett mineral med jämna mellanrum och
## lämnar det till bandet (eller byggnaden) framför sig.

const INTERVAL := 45   ## ticks per mineral = 40 per minut
const BUFFER_MAX := 5

var buffer: int = 0
var timer: int = 0


func tick(world: SimWorld) -> void:
	if buffer < BUFFER_MAX:
		timer += 1
		if timer >= INTERVAL:
			timer = 0
			buffer += 1
	if buffer > 0 and push_front(world, Item.MINERAL):
		buffer -= 1


func state() -> Array:
	return [id, cell, dir, buffer, timer]
