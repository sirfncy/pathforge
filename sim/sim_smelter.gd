class_name SimSmelter
extends SimFactory
## Smelter (Town Hall tier 3): a 2×2 furnace that slowly turns iron ore into iron bars, or
## iron and stone into steel. Bars and steel feed the Item Forger, tier-3 belts and the
## Town Hall's later tiers.

func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)  # no recipe until the player picks one


func recipe_ids() -> Array[String]:
	return SimRecipes.SMELTER_ORDER


func input_cells() -> Array[Vector2i]:
	return SimArmory.intakes_at(cell, dir)
