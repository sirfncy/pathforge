class_name SimArmory
extends SimFactory
## Armory: a wide factory (two tiles side by side) with two input ports and one output.
## Turns minerals plus wood or stone into special ammo: fire arrows and heavy boulders,
## which towers fire before their normal ammo and which hit much harder.
## Footprint: its cell and the tile to its right (seen along dir). Inputs at the back of
## both tiles, output at the front of its cell.


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	return [c, c + DIRS[(d + 1) % 4]]


func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)


func recipe_ids() -> Array[String]:
	return SimRecipes.ARMORY_ORDER


func input_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f in footprint():
		out.append(f - DIRS[dir])
	return out
