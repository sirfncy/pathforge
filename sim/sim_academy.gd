class_name SimAcademy
extends SimBuilding
## War Academy: researches upgrades that apply to every tower (SimWorld.research).
## Each level costs more. Like the MAM in Satisfactory: the player picks a node to research
## (target); the academy then takes only what that node costs, through its two intakes at
## the back, and the research completes by itself once everything has been delivered.
##
## The first MAX_LEVEL levels of a branch are paid with what the mines bring. After that some
## branches never end (ENDLESS): they are paid with what the Smelter makes, and each level costs a
## third more than the one before. So the better factory gets further, and nobody all the way.

const MAX_LEVEL := 5
const ACCEPTS := [Item.WOOD, Item.STONE, Item.MINERAL, Item.IRON_BAR, Item.STEEL]
## Branch -> what its levels after MAX_LEVEL cost, to begin with: three melts. Range is not one of them: in the
## end every tower would reach the whole map.
const ENDLESS := {
	"damage": {Item.STEEL: 180, Item.MINERAL: 80},
	"speed": {Item.IRON_BAR: 135, Item.MINERAL: 80},
}
const DEARER := [27, 20]  ## each costs so much more than the last: 27/20 = 1.35 times

var stored := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0, Item.IRON_BAR: 0, Item.STEEL: 0}
var target := ""            ## stat being researched ("" = none chosen)
var target_cost := {}       ## what the target costs, {item: count}


## 2×2 tiles, like the factories.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)


## The two intakes behind the back row.
func input_cells() -> Array[Vector2i]:
	return SimArmory.intakes_at(cell, dir)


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
	return [id, cell, dir, stock(Item.WOOD), stock(Item.STONE), stock(Item.MINERAL), stock(Item.IRON_BAR), stock(Item.STEEL), target]

const STATS := {
	"damage": {"name": "Sharper Steel", "desc": "+10 % damage for all towers", "pct": 10},
	"speed": {"name": "Drilled Crews", "desc": "All towers fire 8 % faster", "pct": 8},
	"range": {"name": "Watchtowers", "desc": "+0.3 tiles range for all towers", "add": 300},
}
const ORDER: Array[String] = ["damage", "speed", "range"]


## Is there a level after this one?
static func goes_on(stat: String, level: int) -> bool:
	return level < MAX_LEVEL or ENDLESS.has(stat)


## Cost of a level of a branch (level = the one being bought, from 1).
static func cost(stat: String, level: int) -> Dictionary:
	if level <= MAX_LEVEL:
		return {Item.WOOD: 40 * level, Item.STONE: 40 * level, Item.MINERAL: 8 * level}
	var out: Dictionary = ENDLESS[stat].duplicate()
	for item: int in out:
		var much: int = out[item] * 100
		for i in level - MAX_LEVEL - 1:
			much = much * DEARER[0] / DEARER[1]
		out[item] = (much + 500) / 1000 * 10  # in tens
	return out
