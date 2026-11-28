class_name SimWorkshop
extends SimArmory
## The Factory (Town Hall tier 2): the Advanced Ammo Factory's two-tile body, but it makes
## building goods instead of ammo. Its only recipe so far joins wood and stone into timber
## frames, which pay for Town Hall tier 3. Wood at the back of one tile, stone at the other
## (either input takes both).


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	super(p_id, p_cell, p_dir)
	recipe = "timber_frames"  # the only recipe: it works from the start


func recipe_ids() -> Array[String]:
	return SimRecipes.WORKSHOP_ORDER
