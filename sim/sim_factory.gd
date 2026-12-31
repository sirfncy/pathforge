class_name SimFactory
extends SimBuilding
## Factory with a recipe (see SimRecipes). One input port at the back, one output port at
## the front (opposite sides). Stores raw materials, produces and passes the product on.

const INPUT_MAX := 20    ## raw materials stored per kind
const OUTPUT_MAX := 5   ## finished ammo waiting to leave

var recipe: String = ""  ## "" = none chosen yet: the factory takes nothing and does nothing
var inputs := {Item.WOOD: 0, Item.STONE: 0, Item.MINERAL: 0}  ## stock per raw material
var output: int = 0      ## finished products waiting to be handed out
var progress: int = 0


## Raw materials it stores, per kind.
func input_max() -> int:
	return INPUT_MAX


## Finished products it can hold before it stops.
func output_max() -> int:
	return OUTPUT_MAX


## Recipes this building can run.
func recipe_ids() -> Array[String]:
	return SimRecipes.ORDER


## The Ammo Factory is two tiles long: its cell and the tile in front (the output is in
## front of that). The bigger factories override this.
func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)


static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	return [c, c + DIRS[d]]


## The output port: in front of the front row.
func front() -> Vector2i:
	return cell + DIRS[dir] * 2


## Tiles items may come in from. The Ammo Factory has a single intake, straight behind its
## output (one line runs through it); the two-input buildings override this.
func input_cells() -> Array[Vector2i]:
	return [cell - DIRS[dir]]


func get_recipe() -> Dictionary:
	return SimRecipes.RECIPES.get(recipe, {})


## Switches recipe. Raw materials stay in storage; finished products of the old kind are discarded.
func set_recipe(name: String) -> void:
	if not name in recipe_ids() or name == recipe:
		return
	recipe = name
	output = 0
	progress = 0


## Batches it makes a minute when it lacks nothing.
func batches_per_minute() -> float:
	return 60.0 * SimWorld.TICK_RATE / get_recipe().ticks * (1.5 if watered else 1.0)


func stock(item: int) -> int:
	return inputs.get(item, 0)


func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if recipe == "" or not from_cell in input_cells() or not get_recipe().inputs.has(item):
		return false
	if stock(item) >= input_max():
		return false
	inputs[item] = stock(item) + 1
	return true


func _has_inputs(r: Dictionary) -> bool:
	for item in r.inputs:
		if stock(item) < r.inputs[item]:
			return false
	return true


func tick(world: SimWorld) -> void:
	if recipe == "":
		return
	var r := get_recipe()
	if _has_inputs(r) and output < output_max():
		# What a batch gives comes one by one, evenly over its time, and leaves at once.
		var made: int = mini(progress, r.ticks) * r.out_count / r.ticks
		progress += work(world)
		output += mini(progress, r.ticks) * r.out_count / r.ticks - made
		if progress >= r.ticks:
			progress = 0
			for item in r.inputs:
				inputs[item] -= r.inputs[item]
	if output > 0 and _push_out(world, r.out):
		output -= 1


## Products leave through the output port: the front. Inputs come in on the other sides.
func _push_out(world: SimWorld, item: int) -> bool:
	var target: SimBuilding = world.building_at(front())
	# Handed over from the footprint tile right behind the output (not the corner cell, which
	# is two or three tiles away on the big factories): a splitter checks where items come from.
	var src := front() - DIRS[dir]
	return target != null and leads_away(world, target, src) and target.accept(item, src)


func state() -> Array:
	return [id, cell, dir, recipe, stock(Item.WOOD), stock(Item.STONE), output, progress]
