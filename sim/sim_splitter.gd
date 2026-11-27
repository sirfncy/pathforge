class_name SimSplitter
extends SimBuilding
## Splitter (like Satisfactory's): takes items from the belt behind it and hands them out
## in turn to its three other sides – front, left and right. An output that is missing or
## full is skipped, so the others get its share. Built on a belt (replacing it) or at the
## end of one.

const OUTPUT_TURNS := [0, 3, 1]  ## added to dir: front, left, right (in that order)

var item: int = Item.NONE   ## the item waiting to be handed out
var next_out: int = 0       ## index into OUTPUT_TURNS of the output that goes first next


func back() -> Vector2i:
	return cell - DIRS[dir]


func accept(p_item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if item != Item.NONE or from_cell != back():
		return false  # one item at a time, and only from behind
	item = p_item
	return true


## Cells the splitter can hand items to.
func outputs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for turn in OUTPUT_TURNS:
		out.append(cell + DIRS[(dir + turn) % 4])
	return out


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	for i in OUTPUT_TURNS.size():
		var k := (next_out + i) % OUTPUT_TURNS.size()
		var target: SimBuilding = world.buildings.get(cell + DIRS[(dir + OUTPUT_TURNS[k]) % 4])
		if target != null and target.accept(item, cell):
			item = Item.NONE
			next_out = (k + 1) % OUTPUT_TURNS.size()
			return


func state() -> Array:
	return [id, cell, dir, item, next_out]
