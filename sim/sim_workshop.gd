class_name SimWorkshop
extends SimArmory
## The Item Factory (Town Hall tier 2): the Advanced Ammo Factory's two-tile body, with
## both intakes at the back. It slowly makes one tower item (SimItems) from a large pile of
## raw materials. The finished item never leaves on a belt: it waits in the factory (held)
## until the player takes it and puts it on a tower. Nothing new starts while one waits.

const INPUT_CAP := 200  ## raw materials stored per kind (a recipe needs up to ~120)

var held := ""  ## finished item waiting to be taken, "" = none


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


func recipe_ids() -> Array[String]:
	return SimRecipes.WORKSHOP_ORDER


func input_max() -> int:
	return INPUT_CAP


func tick(world: SimWorld) -> void:
	if recipe == "" or held != "":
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
