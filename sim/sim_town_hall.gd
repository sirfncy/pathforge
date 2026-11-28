class_name SimTownHall
extends SimBuilding
## The Town Hall: free, but only one per game. Upgrading it raises the world's tier, which
## unlocks new things. The tier belongs to the world (SimWorld.tier), so it is not lost if
## the hall is torn down and rebuilt.
##
## Tier 2 unlocks mines on the mineral node, tower upgrades and new buildings;
## tier 3 (minerals and timber frames) unlocks the Sniper Tower.

const MAX_TIER := 3
const SIZE := 2  ## the hall covers SIZE × SIZE tiles; its cell is the top-left one
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL, Item.TIMBER_FRAME]

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0, Item.TIMBER_FRAME: 0}
## What the next tier still needs, {item: total}: the hall only takes these, up to the amount.
## Empty at the highest tier – then it takes nothing. Set by the world (SimWorld.next_tier_cost).
var wants := {}

## Cost to reach a tier, paid from the storehouses.
const TIER_COSTS := {
	2: {SimBuilding.Item.WOOD: 150, SimBuilding.Item.STONE: 150},
	3: {SimBuilding.Item.MINERAL: 200, SimBuilding.Item.TIMBER_FRAME: 200},
}

## What each tier unlocks (shown in the UI).
const TIER_UNLOCKS := {
	2: ["Mines on the mineral node", "Tower upgrades", "The Advanced Ammo Factory", "The Factory", "The War Academy", "Belt bridges"],
	3: ["The Sniper Tower"],
}


static func footprint_at(c: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in SIZE:
		for x in SIZE:
			cells.append(c + Vector2i(x, y))
	return cells


func footprint() -> Array[Vector2i]:
	return footprint_at(cell)


func stock(item: int) -> int:
	return stored.get(item, 0)


## Belts deliver from every side.
func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0 or not wants.has(item) or from_cell in footprint() or stock(item) >= wants[item]:
		return false
	stored[item] = stock(item) + 1
	return true


func can_pay(cost: Dictionary) -> bool:
	for item in cost:
		if stock(item) < cost[item]:
			return false
	return true


func pay(cost: Dictionary) -> void:
	for item in cost:
		stored[item] = stock(item) - cost[item]


func state() -> Array:
	return [id, cell, dir, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL), stock(Item.TIMBER_FRAME)]
