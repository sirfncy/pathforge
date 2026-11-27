class_name SimAcademy
extends SimBuilding
## War Academy: researches upgrades that apply to every tower (SimWorld.research).
## Each level costs more. Like the MAM in Satisfactory: the player picks a node to research
## (target); the academy then takes only what that node costs, through its two intakes at
## the back, and the research completes by itself once everything has been delivered.

const MAX_LEVEL := 5
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL]

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0}
var target := ""            ## stat being researched ("" = none chosen)
var target_cost := {}       ## what the target costs, {item: count}


## Two tiles side by side, like the Armory.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)


## The two intakes: the tile behind each of the academy's tiles.
func input_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f in footprint():
		out.append(f - DIRS[dir])
	return out


func stock(item: int) -> int:
	return stored.get(item, 0)


func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0 or not target_cost.has(item) or not from_cell in input_cells() or stock(item) >= target_cost[item]:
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
	return [id, cell, dir, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL), target]

const STATS := {
	"damage": {"name": "Sharper Steel", "desc": "+10 % damage for all towers", "pct": 10},
	"speed": {"name": "Drilled Crews", "desc": "All towers fire 8 % faster", "pct": 8},
	"range": {"name": "Watchtowers", "desc": "+0.3 tiles range for all towers", "add": 300},
}
const ORDER: Array[String] = ["damage", "speed", "range"]


## Cost of the next level of a stat (level = the level being bought, 1..MAX_LEVEL).
static func cost(level: int) -> Dictionary:
	return {Item.WOOD: 40 * level, Item.STONE: 40 * level, Item.MINERAL: 8 * level}
