class_name SimAcademy
extends SimBuilding
## War Academy: researches upgrades that apply to every tower (SimWorld.research).
## Each level costs more; paid from the storehouses.

const MAX_LEVEL := 5


## Two tiles side by side, like the Armory.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)

const STATS := {
	"damage": {"name": "Sharper Steel", "desc": "+10 % damage for all towers", "pct": 10},
	"speed": {"name": "Drilled Crews", "desc": "All towers fire 8 % faster", "pct": 8},
	"range": {"name": "Watchtowers", "desc": "+0.3 tiles range for all towers", "add": 300},
}
const ORDER: Array[String] = ["damage", "speed", "range"]


## Cost of the next level of a stat (level = the level being bought, 1..MAX_LEVEL).
static func cost(level: int) -> Dictionary:
	return {Item.WOOD: 40 * level, Item.STONE: 40 * level, Item.MINERAL: 8 * level}
