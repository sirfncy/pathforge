class_name SimStorehouse
extends SimBuilding
## Storehouse: belts deliver wood, stone and minerals here from any side.
## Everything stored in storehouses is the player's funds (e.g. minerals for upgrades).

const CAPACITY := 500  ## per item type
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL]

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0}


func stock(item: int) -> int:
	return stored.get(item, 0)


func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if not item in ACCEPTS or stock(item) >= CAPACITY:
		return false
	stored[item] = stock(item) + 1
	return true


func state() -> Array:
	return [id, cell, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL)]
