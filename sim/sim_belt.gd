class_name SimBelt
extends SimBuilding
## Ett band som bär ett föremål i taget från ena kanten till den andra
## och lämnar det till rutan i bandets riktning.

const SPEED := 67  ## enheter per tick, ca 2 rutor/s

var item: int = Item.NONE
var progress: int = 0  ## 0 = precis inkommet, UNIT = vid utgången


func accept(p_item: int, from_cell: Vector2i) -> bool:
	if item != Item.NONE or from_cell == front():
		return false  # upptaget, eller försök att mata in bakvägen
	item = p_item
	progress = 0
	return true


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + SPEED, SimWorld.UNIT)
	if progress >= SimWorld.UNIT and push_front(world, item):
		item = Item.NONE
		progress = 0


func state() -> Array:
	return [id, cell, dir, item, progress]
