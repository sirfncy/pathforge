class_name SimSplitter
extends SimBuilding
## Splitter (like Satisfactory's): takes items from a belt on any side and hands them out
## in turn to its other three sides. An output that is missing or full is skipped, so the
## others get its share. Built on a belt (replacing it, also on a curve) or at the end of one.
## dir only matters for how it looks.

var item: int = Item.NONE   ## the item waiting to be handed out
var from_side: int = 0      ## side (index in DIRS) the waiting item came from
var next_out: int = 0       ## side that gets the next item first
var progress: int = 0
var waited: int = 0         ## ticks spent waiting for the output whose turn it is
var closed: int = 0         ## bit d set: no items leave by side DIRS[d] (the player shut it)
const MAX_WAIT := 45        ## then that output is skipped (it is jammed)       ## items cross the splitter at belt speed: 0 = entering, UNIT = leaving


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
		if side != from_side and not is_closed(side) and linked(world, side):
			return side
	return (from_side + 2) % 4


## Is there something on that side to hand items to? A belt only counts when it starts at
## the splitter (its back faces it); a belt running past or feeding in does not.
func linked(world: SimWorld, side: int) -> bool:
	var target: SimBuilding = world.building_at(cell + DIRS[side])
	if target == null:
		return false
	if target is SimBelt:
		return world.belt_starts_at(target, cell)
	return target is SimTower or target.front() != cell


func is_closed(side: int) -> bool:
	return closed & (1 << side) != 0


## The player's toggle: "front", "left" or "right" as seen along dir.
static func side_of(p_dir: int, which: String) -> int:
	match which:
		"left": return (p_dir + 3) % 4
		"right": return (p_dir + 1) % 4
	return p_dir


## Cells the splitter can hand items to (every side except where items usually come from).
func outputs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for turn in [0, 3, 1]:
		if not is_closed((dir + turn) % 4):  # a side the player shut is no output
			out.append(cell + DIRS[(dir + turn) % 4])
	return out


func tick(world: SimWorld) -> void:
	if item == Item.NONE:
		return
	if progress < SimWorld.UNIT:
		progress = mini(progress + SimBelt.SPEED, SimWorld.UNIT)
		return
	# Strict turns: the outputs that exist get one item each in order (two outputs:
	# every other item; three: every third). A jammed output is skipped at once, so
	# everything overflows to the outputs that still move.
	var start := next_out
	for i in 4:
		var side := (start + i) % 4
		if side == from_side or is_closed(side):
			continue
		if not linked(world, side):
			continue  # nothing there, a belt only running past, or something feeding in
		var target: SimBuilding = world.building_at(cell + DIRS[side])
		if target.accept(item, cell):
			item = Item.NONE
			next_out = (side + 1) % 4
			waited = 0
			return
		# Its turn, but it can't take the item. If its belt is still moving, wait for it so
		# the turns stay even; if it has stopped (full and jammed), overflow to the next one.
		var moving: bool = target is SimBelt and target.progress < SimWorld.UNIT
		if moving and waited < MAX_WAIT:
			waited += 1
			return
		waited = 0
		next_out = (side + 1) % 4


func state() -> Array:
	return [id, cell, dir, item, from_side, next_out, progress, waited, closed]
