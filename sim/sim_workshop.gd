class_name SimWorkshop
extends SimArmory
## The Item Forger (Town Hall tier 2): a big 2×2 building (its cell, the tile to its right,
## and the two tiles in front of those), with both intakes at the back. It slowly makes one tower item (SimItems) from a large pile of
## raw materials. The finished item never leaves on a belt: it goes to the player's
## inventory, or waits in the forger (held) while the inventory is full. Nothing new starts
## while one waits, and no raw materials come in while an item is being forged.

const INPUT_CAP := 200  ## raw materials stored per kind (a recipe needs up to ~120)

var held := ""  ## finished item waiting to be taken, "" = none


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	var f: Vector2i = DIRS[d]
	var r: Vector2i = DIRS[(d + 1) % 4]
	return [c, c + r, c + f, c + f + r]


func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)


## The two tiles behind the back row (the base footprint's back).
func input_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f in SimArmory.footprint_at(cell, dir):
		out.append(f - DIRS[dir])
	return out


func recipe_ids() -> Array[String]:
	return SimRecipes.WORKSHOP_ORDER


func input_max() -> int:
	return INPUT_CAP


## True while an item is being forged or waits to be taken: no deliveries then.
func forging() -> bool:
	return progress > 0 or held != ""


func accept(item: int, from_cell: Vector2i) -> bool:
	if forging():
		return false
	var r := get_recipe()
	if r.has("inputs") and stock(item) >= r.inputs.get(item, 0):
		return false  # takes just what the recipe needs
	return super(item, from_cell)


func tick(world: SimWorld) -> void:
	if held != "":
		# A finished item goes straight to the player's inventory once there is room.
		if world.inventory.size() < SimWorld.INVENTORY_SIZE:
			world.inventory.append(held)
			world.events.append({"type": "forged", "item": held, "cell": cell})
			held = ""
		return
	if recipe == "":
		return
	var r := get_recipe()
	if not _has_inputs(r):
		return
	progress += work(world)
	if progress >= r.ticks:
		progress = 0
		for item in r.inputs:
			inputs[item] -= r.inputs[item]
		held = r.item


func state() -> Array:
	return [id, cell, dir, recipe, inputs.duplicate(), progress, held]
