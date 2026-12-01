class_name SimTownHall
extends SimBuilding
## The Town Hall: free, but only one per game. Upgrading it raises the world's tier, which
## unlocks new things. The tier belongs to the world (SimWorld.tier), so it is not lost if
## the hall is torn down and rebuilt.
##
## Tier 2 unlocks mines on the mineral node, tower upgrades and new buildings; each tier
## after that unlocks more, up to tier 5. In a quest game a tier also needs a cleared wave.

const MAX_TIER := 5
const SIZE := 2  ## the hall covers SIZE × SIZE tiles; its cell is the top-left one
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL, Item.AETHER, Item.IRON_BAR, Item.STEEL]

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0, Item.AETHER: 0, Item.IRON_BAR: 0, Item.STEEL: 0}
## What the next tier still needs, {item: total}: the hall only takes these, up to the amount.
## Empty at the highest tier – then it takes nothing. Set by the world (SimWorld.next_tier_cost).
var wants := {}

## Cost to reach a tier, delivered to the hall by belts.
const TIER_COSTS := {
	2: {SimBuilding.Item.WOOD: 150, SimBuilding.Item.STONE: 150},
	3: {SimBuilding.Item.MINERAL: 200},
	4: {SimBuilding.Item.MINERAL: 300, SimBuilding.Item.IRON_BAR: 40},
	5: {SimBuilding.Item.AETHER: 150, SimBuilding.Item.STEEL: 40},
}
## Quest games: the wave that must be beaten before the hall can reach a tier.
const TIER_WAVES := {2: 3, 3: 7, 4: 11, 5: 15}

## What each tier unlocks (shown in the UI).
const TIER_UNLOCKS := {
	2: ["Mines on the mineral node", "Tower upgrades", "The Slow Tower", "The Ammo Factory Plus", "The Item Forger", "Belt bridges"],
	3: ["The Sniper Tower", "The War Academy", "Iron mines", "The Smelter"],
	4: ["Mines on the aether node", "Aether ammo", "Aether items", "Water pumps and pipes"],
	5: ["The Storm Tower", "The Storm Shiv"],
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
	return [id, cell, dir, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL), stock(Item.AETHER)]
