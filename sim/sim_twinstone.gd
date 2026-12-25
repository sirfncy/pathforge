class_name SimTwinstone
extends SimBuilding
## Twinstones come in pairs: what a belt, a mine or a splitter hands to one of them comes out at its
## twin, however far away that stands, and goes to whatever takes it there, towers too. A stone has
## one twin at the most, and takes nothing without one. Goods can go both ways at once.

const NOWHERE := Vector2i(-1, -1)
const SINK := 8     ## ticks for goods to sink into a stone, and to rise out of the other: more than the best mine brings
const MEMORY := 900 ## ticks after the last of them that it still counts as fed

var twin := NOWHERE         ## the cell of the other stone
var going: int = Item.NONE  ## what sinks into this one ...
var sunk: int = 0           ## ... for how many ticks
var from_side: int = 0      ## the side (index in DIRS) it came from
var coming: int = Item.NONE ## what rises out of this one
var risen: int = 0
var next_side: int = 0      ## which side gets the next of them first
var fed: int = 0            ## see MEMORY
var sent: Array[Vector2i] = [] ## (tick, goods) of what went through it lately (for the player to see; not part of the game state)


## It has no outlet: whatever stands beside it, on any side, may take from it or give to it.
func front() -> Vector2i:
	return cell


func accept(item: int, from_cell: Vector2i) -> bool:
	if construction > 0 or twin == NOWHERE or going != Item.NONE:
		return false
	going = item
	sunk = 0
	from_side = maxi(DIRS.find(from_cell - cell), 0)
	fed = MEMORY
	return true


func tick(world: SimWorld) -> void:
	if coming != Item.NONE:
		risen = mini(risen + 1, SINK)
		if risen >= SINK:
			_hand_out(world)
	if going == Item.NONE:
		fed = maxi(fed - 1, 0)
		return
	sunk = mini(sunk + 1, SINK)
	var other := world.buildings.get(twin) as SimTwinstone
	if sunk >= SINK and other != null and other.construction <= 0 and other.coming == Item.NONE:
		other.coming = going
		other.risen = 0
		sent.append(Vector2i(world.tick, going))
		while sent[0].x < world.tick - MEMORY:
			sent.pop_front()
		going = Item.NONE


## The sides take turns, as at a mine. A loaded tower is passed by, as at a splitter: it only uses
## up what nobody else takes.
func _hand_out(world: SimWorld) -> void:
	var loaded: SimTower = null
	for i in 4:
		var side := (next_side + i) % 4
		var target := world.building_at(cell + DIRS[side])
		if target == null or target.cell == twin or (target is SimBelt and not world.belt_starts_at(target, cell)):
			continue
		if target is SimTower and not target.needs(coming):
			loaded = target
		elif target.accept(coming, cell):
			coming = Item.NONE
			next_side = (side + 1) % 4
			return
	if loaded != null and loaded.accept(coming, cell):
		coming = Item.NONE


## The side by which what rises will most likely leave (for drawing it on its way).
func way_out(world: SimWorld) -> int:
	for i in 4:
		var side := (next_side + i) % 4
		var target := world.building_at(cell + DIRS[side])
		if target != null and target.cell != twin and not (target is SimMiner) \
				and (target is SimTower or target.front() != cell) and (not (target is SimBelt) or world.belt_starts_at(target, cell)):
			return side
	return next_side


## It has a new twin, or none: what was under way between the old pair is gone, so that nothing
## turns up where nobody can take it.
func join(other: Vector2i) -> void:
	twin = other
	going = Item.NONE
	coming = Item.NONE
	fed = 0
	sent.clear()


## Which goods it has sent to its twin lately, and how many a minute: {"goods": [...], "rate": ...}.
func traffic(now: int) -> Dictionary:
	var lately := sent.filter(func(s: Vector2i) -> bool: return s.x >= now - MEMORY)
	var goods := []
	for s: Vector2i in lately:
		if not goods.has(s.y):
			goods.append(s.y)
	goods.sort()
	if lately.size() < 2:
		return {"goods": goods, "rate": 0.0}
	var span := int(lately[-1].x - lately[0].x)
	if (now - lately[-1].x) * (lately.size() - 1) > span * 2 + SINK:  # there should have been more by now
		span = now - lately[0].x
	return {"goods": goods, "rate": 60.0 * SimWorld.TICK_RATE * (lately.size() - 1) / maxi(span, 1)}


## What its goods reach along belts, bridges and splitters (gives), or where they come from: the
## buildings at the ends of the lines.
func ends(world: SimWorld, gives: bool) -> Array[SimBuilding]:
	var ways := {}  # building -> those that get its goods, or those that it gets goods from
	for b: SimBuilding in world.buildings.values() + world.bridges.values():
		for to in takers(world, b):
			(ways.get_or_add(b if gives else to, []) as Array).append(to if gives else b)
	var found: Array[SimBuilding] = []
	var seen := {self: true}
	var todo: Array[SimBuilding] = [self]
	while not todo.is_empty():
		for next: SimBuilding in ways.get(todo.pop_front(), []):
			if seen.has(next):
				continue
			seen[next] = true
			if next is SimBelt or next is SimSplitter:
				todo.append(next)
			else:
				found.append(next)
	return found


## Those that a building hands its goods to, as they stand.
static func takers(world: SimWorld, b: SimBuilding) -> Array[SimBuilding]:
	var out: Array[SimBuilding] = []
	if b is SimBelt or b is SimFactory or b is SimStorehouse:
		var up: SimBelt = world.bridges.get(b.front())
		var onto: bool = b is SimBelt and up != null and (b.elevated or (up.dir == b.dir and not world.bridges.has(b.cell)))
		var to: SimBuilding = up if onto else world.building_at(b.front())
		if to != null:
			out.append(to)
	elif b is SimSplitter or b is SimMiner or b is SimTwinstone:
		for side in 4:
			var to := world.building_at(b.cell + DIRS[side])
			if to == null or (to is SimBelt and not world.belt_starts_at(to, b.cell)) or (b is SimSplitter and b.is_closed(side)):
				continue
			if to is SimTower:
				if not b is SimMiner:
					out.append(to)
			elif not to is SimMiner and to.front() != b.cell:
				out.append(to)
	return out


func state() -> Array:
	return [id, cell, twin, going, sunk, from_side, coming, risen, next_side, fed]
