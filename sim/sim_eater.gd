class_name SimEater
extends SimBuilding
## Resource Eater: a hungry pit that swallows anything delivered to it, on every side. Each
## item is worth points – the rarer it is (the later in the game), the more – and every
## LIFE_POINTS points buy the player one life.

const LIFE_POINTS := 300  ## points per life: about 300 wood, or far fewer of the rarer things
const VALUES := {
	Item.WOOD: 1, Item.STONE: 1, Item.ARROW: 1, Item.BOULDER: 1,
	Item.MINERAL: 3, Item.FIRE_ARROW: 3, Item.HEAVY_BOULDER: 3,
	Item.IRON: 4, Item.AETHER: 6, Item.AETHER_ARROW: 6, Item.AETHER_BOULDER: 6, Item.AETHER_BOLT: 5,
	Item.IRON_BAR: 6, Item.STEEL: 8, Item.AETHER_GLASS: 8, Item.AETHER_ENERGY: 9,
}

var points: int = 0


## 2×2 tiles (like the Item Forger); it eats from every side.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)
var chew: int = 0  ## ticks left of chewing (display only)


func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0 or item == Item.NONE:
		return false
	points += VALUES.get(item, 1)
	chew = 20
	return true


func tick(world: SimWorld) -> void:
	if chew > 0:
		chew -= 1
	while points >= LIFE_POINTS:
		points -= LIFE_POINTS
		world.lives += 1
		world.events.append({"type": "life_gained", "pos": SimWorld.cell_center(cell)})
