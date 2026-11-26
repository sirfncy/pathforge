class_name SimFactory
extends SimBuilding
## Fabrik med ett recept (se SimRecipes). Tar emot de föremål receptet behöver
## från alla sidor utom framsidan, lagrar dem, tillverkar och lämnar produkten framåt.
## Råvarorna i fabrikernas lager är också spelarens kassa: torn betalas därifrån.

const INPUT_MAX := 100   ## per föremålstyp
const OUTPUT_MAX := 30

var recipe: String = "ammo"
var inputs := {Item.MINERAL: 0, Item.METAL: 0}  ## lager per råvara
var output: int = 0      ## färdiga produkter som väntar på att lämnas ut
var progress: int = 0


func get_recipe() -> Dictionary:
	return SimRecipes.RECIPES[recipe]


## Byter recept. Råvaror ligger kvar i lagret; färdiga produkter av den gamla sorten försvinner.
func set_recipe(name: String) -> void:
	if not SimRecipes.RECIPES.has(name) or name == recipe:
		return
	recipe = name
	output = 0
	progress = 0


func stock(item: int) -> int:
	return inputs.get(item, 0)


func accept(item: int, from_cell: Vector2i) -> bool:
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
	if output > 0 and push_front(world, r.out):
		output -= 1


func state() -> Array:
	return [id, cell, dir, recipe, stock(Item.MINERAL), stock(Item.METAL), output, progress]
