class_name SimUndo
extends RefCounted
## Takes back what the player last built, turned or demolished, one stroke of the mouse at a time.
## It remembers what stood on a tile before a command and what stood there after it. To take it back
## is never cheaper than to do it by hand: what is put back costs what was given for it, and takes
## as long to build. It is no part of the game's state: a loaded game has nothing to take back.

const KEEP := 50  ## strokes
const KINDS: Array[String] = ["build", "remove", "rotate"]

var strokes: Array[Array] = []


## What is given from now on belongs to a new stroke. (Before the first one nothing is remembered.)
func begin() -> void:
	if not strokes.is_empty() and strokes[-1].is_empty():
		return
	strokes.append([])
	if strokes.size() > KEEP:
		strokes.pop_front()


func is_empty() -> bool:
	return strokes.all(func(stroke: Array) -> bool: return stroke.is_empty())


## What stands on the tile. A large building is looked at where its own cell is.
static func look(w: SimWorld, c: Vector2i) -> Dictionary:
	if not w.grid.in_bounds(c):
		return {}
	var b := w.building_at(c)
	var at := b.cell if b != null else c
	var up: SimBelt = w.bridges.get(at)
	return {"cell": at, "kind": w.grid.get_cell(at), "b": b, "dir": b.dir if b != null else 0,
		"paid": b.paid if b is SimBelt else 0, "walled": b is SimBelt and b.walled, "type": b.type if b is SimTower else "",
		"twin": b.twin if b is SimTwinstone else SimTwinstone.NOWHERE, "up": up, "up_dir": up.dir if up != null else 0}


func note(w: SimWorld, before: Dictionary) -> void:
	if before.is_empty() or strokes.is_empty():
		return
	var after := look(w, before.cell)
	if after != before:
		strokes[-1].append([before, after])


## Takes the last stroke back. False if something of it could not be.
func take_back(w: SimWorld) -> bool:
	while not strokes.is_empty() and strokes[-1].is_empty():
		strokes.pop_back()
	if strokes.is_empty():
		return false
	var stroke: Array = strokes.pop_back()
	stroke.reverse()
	var all := true
	for change: Array in stroke:
		all = _revert(w, change[0], change[1]) and all
	return all


func _revert(w: SimWorld, was: Dictionary, became: Dictionary) -> bool:
	var c: Vector2i = was.cell
	var now := look(w, c)
	if now.b != became.b or now.up != became.up or now.kind != became.kind:
		return false  # something else has happened there since
	if now.b is SimTower and now.b != was.b and (now.b.item != "" or now.b.type != became.type):
		return false  # a tower that has been upgraded, or carries an item, is not taken away by mistake
	var ok := true
	if was.up != became.up:
		if became.up != null:
			w.take_down_bridge(c)
		if was.up != null:
			ok = w.put_back_bridge(was.up)
	elif was.up != null:
		was.up.dir = was.up_dir
	if was.b != became.b or (was.b == null and was.kind != became.kind):
		if became.b != null or became.kind == SimGrid.Cell.FENCE:
			w.take_down(c)
		if was.b != null:
			ok = w.put_back(was.b, was.kind) and ok
			if was.b is SimTwinstone:
				_rejoin(w, was.b, was.twin)
		elif was.kind == SimGrid.Cell.FENCE:
			w._carry_out({"type": "build", "kind": was.kind, "cell": c})
			ok = w.grid.get_cell(c) == SimGrid.Cell.FENCE and ok
	elif was.b != null:
		ok = _as_before(w, was, became) and ok
	return ok


## The same building, but it was turned, became faster or got a wall round it.
func _as_before(w: SimWorld, was: Dictionary, became: Dictionary) -> bool:
	var b: SimBuilding = was.b
	var ok := true
	if became.walled and not was.walled:
		w.open_hole(b)
	if was.paid != became.paid:
		ok = w.exchange_belt(b, was.paid)
	if was.dir != became.dir:
		if b is SimBelt and w.belt_faces_belt(b.cell, was.dir):
			return false
		b.dir = was.dir
	w._match_line_tiers(b.cell)
	return ok


func _rejoin(w: SimWorld, stone: SimTwinstone, twin: Vector2i) -> void:
	var other := w.buildings.get(twin) as SimTwinstone
	if other != null and other.twin == SimTwinstone.NOWHERE and w.buildings.get(stone.cell) == stone:
		w._pair(stone, other)
