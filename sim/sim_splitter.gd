class_name SimSplitter
extends SimBuilding
## Splitter (like Satisfactory's): takes items from a belt on any side and hands them out
## in turn to its other three sides. An output that is missing or full is skipped, so the
## others get its share. Built on a belt (replacing it, also on a curve) or at the end of one.
## dir only matters for how it looks.

var item: int = Item.NONE   ## the item waiting to be handed out
var from_side: int = 0      ## side (index in DIRS) the waiting item came from
var next_out: int = 0       ## side that gets the next item first
var progress: int = 0       ## items cross the splitter at belt speed: 0 = entering, UNIT = leaving


func back() -> Vector2i:
	return cell - DIRS[dir]


func accept(p_item: int, from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if item != Item.NONE:
		return false  # one item at a time
	var side := DIRS.find(from_cell - cell)
	if side < 0:
		return false
	item = p_item
	from_side = side
	progress = 0
	return true


## Side the waiting item will most likely leave by (for drawing it on its way).
func predicted_out(world: SimWorld) -> int:
	for i in 4:
		var side := (next_out + i) % 4
		if side != from_side and world.buildings.get(cell + DIRS[side]) != null:
			return side
	return (from_side + 2) % 4


## Cells the splitter can hand items to (every side except where items usually come from).
func outputs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for turn in [0, 3, 1]:
		out.append(cell + DIRS[(dir + turn) % 4])
	return out


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + SimBelt.SPEED, SimWorld.UNIT)
		return
	for i in 4:
		var side := (next_out + i) % 4
		if side == from_side:
			continue
		var target: SimBuilding = world.buildings.get(cell + DIRS[side])
		if target != null and target.accept(item, cell):
			item = Item.NONE
			next_out = (side + 1) % 4
			return


func state() -> Array:
	return [id, cell, dir, item, from_side, next_out, progress]
