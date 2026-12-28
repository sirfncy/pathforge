class_name SimWorkshop
extends SimArmory
## The Item Forger (Town Hall tier 2): a big 2×2 building (its cell, the tile to its right,
## and the two tiles in front of those), with both intakes at the back. It slowly makes one tower item (SimItems) from a large pile of
## raw materials. The finished item never leaves on a belt: it goes to the player's
## inventory, or waits in the forger (held) while the inventory is full. Nothing new starts
## while one waits. What comes in and is not needed is used up, so the belts never stop.

var held := ""  ## finished item waiting to be taken, "" = none


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	return SimArmory.footprint_at(c, d)


func recipe_ids() -> Array[String]:
	return SimRecipes.WORKSHOP_ORDER


## True while an item is being forged or waits to be taken: nothing is stored then.
func forging() -> bool:
	return progress > 0 or held != ""


func accept(item: int, from_cell: Vector2i) -> bool:
	var need: int = get_recipe().get("inputs", {}).get(item, 0)
	if construction > 0 or need == 0 or not from_cell in input_cells():
		return false
	if not forging() and stock(item) < need:
		inputs[item] = stock(item) + 1
	return true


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
	if r.get("water", false) and not watered:
		return  # the finest items are quenched: the forger must stand next to water
	progress += work(world)
	if progress >= r.ticks:
		progress = 0
		for item in r.inputs:
			inputs[item] -= r.inputs[item]
		held = r.item


func state() -> Array:
	return [id, cell, dir, recipe, inputs.duplicate(), progress, held]
