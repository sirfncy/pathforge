class_name SimStorehouse
extends SimBuilding
## Storehouse: belts deliver wood, stone and minerals here from the back and the sides; the
## front is its output, which hands stored items to whatever stands there (one kind after
## the other). Everything stored in storehouses is the player's funds.

const CAPACITY := 100  ## per item type
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL, Item.IRON, Item.AETHER, Item.AETHER_GLASS, Item.IRON_BAR, Item.STEEL]  ## raw materials and aether powder (it pays for the Laser); bars and steel are for the Item Forger and the War Academy

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0, Item.IRON: 0, Item.AETHER: 0, Item.AETHER_GLASS: 0}
var next_item: int = 0  ## index in ACCEPTS of the kind the output tries first


func stock(item: int) -> int:
	return stored.get(item, 0)


func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0 or from_cell == front():
		return false  # still being built, or offered through the output
	if not item in ACCEPTS or stock(item) >= CAPACITY:
		return false
	stored[item] = stock(item) + 1
	return true


func tick(world: SimWorld) -> void:
	var target: SimBuilding = world.building_at(front())
	if target == null or not leads_away(world, target, cell):
		return  # nothing at the output, or a belt only running past it
	for i in ACCEPTS.size():
		var k := (next_item + i) % ACCEPTS.size()
		var item: int = ACCEPTS[k]
		if stock(item) > 0 and target.accept(item, cell):
			stored[item] -= 1
			next_item = (k + 1) % ACCEPTS.size()
			return


func state() -> Array:
	return [id, cell, dir, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL), next_item]
