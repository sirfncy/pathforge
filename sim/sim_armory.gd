class_name SimArmory
extends SimFactory
## Armory: a wide factory (two tiles side by side) with two input ports and one output.
## Turns minerals plus wood or stone into special ammo: fire arrows and heavy boulders,
## which towers fire before their normal ammo and which hit much harder.
## Footprint: its cell and the tile to its right (seen along dir). Inputs at the back of
## both tiles, output at the front of its cell.


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


## Every factory covers 2×2 tiles: its cell, the tile to its right (seen along dir) and the
## two tiles in front of those.
static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	var f: Vector2i = DIRS[d]
	var r: Vector2i = DIRS[(d + 1) % 4]
	return [c, c + r, c + f, c + f + r]


## The two intakes behind the back row.
static func intakes_at(c: Vector2i, d: int) -> Array[Vector2i]:
	return [c - DIRS[d], c + DIRS[(d + 1) % 4] - DIRS[d]]


func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)  # 2×2 (also the Item Forger)


func recipe_ids() -> Array[String]:
	return SimRecipes.ARMORY_ORDER


func input_cells() -> Array[Vector2i]:
	return intakes_at(cell, dir)
