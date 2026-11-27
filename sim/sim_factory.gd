class_name SimFactory
extends SimBuilding
## Factory with a recipe (see SimRecipes). Accepts the items the recipe needs
## from every side except the front, stores them, produces and passes the product forward.

const INPUT_MAX := 100   ## per item type
const OUTPUT_MAX := 30

var recipe: String = "arrows"
var inputs := {Item.WOOD: 0, Item.STONE: 0}  ## stock per raw material
var output: int = 0      ## finished products waiting to be handed out
var progress: int = 0


func get_recipe() -> Dictionary:
	return SimRecipes.RECIPES[recipe]


## Switches recipe. Raw materials stay in storage; finished products of the old kind are discarded.
func set_recipe(name: String) -> void:
	if not SimRecipes.RECIPES.has(name) or name == recipe:
		return
	recipe = name
	output = 0
	progress = 0


func stock(item: int) -> int:
	return inputs.get(item, 0)


func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if from_cell == front() or not get_recipe().inputs.has(item):
		return false
	if stock(item) >= INPUT_MAX:
		return false
	inputs[item] = stock(item) + 1
	return true


func _has_inputs(r: Dictionary) -> bool:
	for item in r.inputs:
		if stock(item) < r.inputs[item]:
			return false
	return true


func tick(world: SimWorld) -> void:
	var r := get_recipe()
	if _has_inputs(r) and output + r.out_count <= OUTPUT_MAX:
		progress += 1
		if progress >= r.ticks:
			progress = 0
			for item in r.inputs:
				inputs[item] -= r.inputs[item]
			output += r.out_count
	if output > 0 and _push_out(world, r.out):
		output -= 1


## Products leave through the output port: the front. Inputs come in on the other sides.
func _push_out(world: SimWorld, item: int) -> bool:
	var target: SimBuilding = world.buildings.get(front())
	return target != null and target.accept(item, cell)


func state() -> Array:
	return [id, cell, dir, recipe, stock(Item.WOOD), stock(Item.STONE), output, progress]
