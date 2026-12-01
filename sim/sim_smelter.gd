class_name SimSmelter
extends SimFactory
## Smelter (Town Hall tier 3): a 3×2 furnace that slowly turns iron ore into iron bars, or
## iron and stone into steel. Bars and steel feed the Item Forger, tier-3 belts and the
## Town Hall's later tiers.

func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


## Big batches: room for two loads of raw material and two batches of bars.
func input_max() -> int:
	return 180


func output_max() -> int:
	return 90


func recipe_ids() -> Array[String]:
	return SimRecipes.SMELTER_ORDER


## Two intakes on the long side (local +Z, the second row), one at each end, so they are never side by side.
func input_cells() -> Array[Vector2i]:
	return intakes_at(cell, dir)


static func intakes_at(c: Vector2i, d: int) -> Array[Vector2i]:
	var side := DIRS[(d + 1) % 4] * 2
	return [c + side, c + DIRS[d] * 2 + side]


## 3×2 tiles: three deep (along dir) and two wide.
static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in 3:
		for j in 2:
			out.append(c + DIRS[d] * i + DIRS[(d + 1) % 4] * j)
	return out


func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)


## The output: in front of the front row.
func front() -> Vector2i:
	return cell + DIRS[dir] * 3
