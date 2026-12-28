class_name SimLifeTree
extends SimBuilding
## The Tree of Life: an old tree that lives on whatever belts bring to it, on every side. What is rarer
## feeds it better. Once it has had enough it stands in bloom, and when the wave is beaten it bears a
## fruit: one life. So it never gives more than one a wave, and each fruit takes more than the last.
## There is only one of it.

const FIRST := 240  ## what the first fruit takes: about as many wood, or far fewer of the rarer things
const MORE := 60    ## ... and each one after it so much more
const VALUES := {
	Item.WOOD: 1, Item.STONE: 1, Item.ARROW: 1, Item.BOULDER: 1,
	Item.MINERAL: 3, Item.FIRE_ARROW: 3, Item.HEAVY_BOULDER: 3,
	Item.IRON: 4, Item.AETHER: 6, Item.AETHER_ARROW: 6, Item.AETHER_BOULDER: 6, Item.AETHER_BOLT: 5,
	Item.IRON_BAR: 6, Item.STEEL: 8, Item.AETHER_GLASS: 8, Item.AETHER_ENERGY: 9,
}

var points: int = 0
var fruits: int = 0  ## lives it has given
var drinks: int = 0  ## ticks left in which it can be seen to feed (display only)


## 2×2 tiles (like the Item Forger); it feeds from every side.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)


func need() -> int:
	return FIRST + MORE * fruits


func in_bloom() -> bool:
	return points >= need()


## It never says no, so the belts to it never stand still: in bloom it just has no more use for it.
func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0 or item == Item.NONE:
		return false
	points = mini(points + VALUES.get(item, 1), need())
	drinks = 20
	return true


func tick(_world: SimWorld) -> void:
	if drinks > 0:
		drinks -= 1


## A wave is beaten. Does it give a life?
func bear() -> bool:
	if construction > 0 or not in_bloom():
		return false
	points = 0
	fruits += 1
	return true


func state() -> Array:
	return [id, cell, points, fruits]
