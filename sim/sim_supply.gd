class_name SimSupply
extends RefCounted
## The way of the goods from what makes them to what uses them, for the player to see. Reads the world only.


## The line that a building is part of. {"ways": the belts, splitters and Twinstones, "ends": the buildings
## that it runs between, without itself}. For a belt both ways, for a tower what feeds it.
static func line(world: SimWorld, b: SimBuilding) -> Dictionary:
	var to := {}
	var from := {}
	for one: SimBuilding in world.buildings.values() + world.bridges.values():
		for next in SimTwinstone.takers(world, one):
			_link(to, from, one, next)
		if one is SimTwinstone and world.buildings.has(one.twin):
			_link(to, from, one, world.buildings[one.twin])
	var ways: Array[SimBuilding] = []
	var ends: Array[SimBuilding] = []
	if _carries(b):
		ways.append(b)
	for links: Dictionary in [to, from]:
		var seen := {b: true}
		var todo: Array[SimBuilding] = [b]
		while not todo.is_empty():
			for next: SimBuilding in links.get(todo.pop_back(), []):
				if seen.has(next):
					continue
				seen[next] = true
				if _carries(next):
					todo.append(next)
					if not ways.has(next):
						ways.append(next)
				elif not ends.has(next):
					ends.append(next)
	return {"ways": ways, "ends": ends}


static func _link(to: Dictionary, from: Dictionary, a: SimBuilding, b: SimBuilding) -> void:
	(to.get_or_add(a, []) as Array).append(b)
	(from.get_or_add(b, []) as Array).append(a)


static func _carries(b: SimBuilding) -> bool:
	return b is SimBelt or b is SimSplitter or b is SimTwinstone


## What the towers and factories that a belt leads to use of its goods: {"rate": items a minute when they all
## work without a pause, "short": does one of them get too little now?}
static func needed(world: SimWorld, belt: SimBelt) -> Dictionary:
	var goods := world.goods_of(belt)
	var rate := 0.0
	var short := false
	var seen := {belt: true}
	var todo: Array[SimBuilding] = [belt]
	while not todo.is_empty():
		var at: SimBuilding = todo.pop_back()
		var next := SimTwinstone.takers(world, at)
		if at is SimTwinstone and world.buildings.has(at.twin):
			next.append(world.buildings[at.twin])
		for b in next:
			if seen.has(b):
				continue
			seen[b] = true
			if _carries(b):
				todo.append(b)
				continue
			for item in _distinct(goods):
				var uses := use_of(b, item)
				rate += uses
				short = short or (uses > 0.0 and lacks(world, b, item))
	return {"rate": rate, "short": short}


static func _distinct(goods: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for item in goods:
		if not out.has(item):
			out.append(item)
	return out


## How much of it a building uses a minute at full work; 0 for those that only store it or take what they get.
static func use_of(b: SimBuilding, item: int) -> float:
	if b.construction > 0:
		return 0.0
	if b is SimTower:
		return b.ammo_per_minute() if item != SimBuilding.Item.NONE and item == b.picked_ammo() else 0.0
	if b is SimFactory and not b is SimWorkshop:
		var r: Dictionary = b.get_recipe()
		return b.batches_per_minute() * r.inputs.get(item, 0) if not r.is_empty() else 0.0
	return 0.0


## Does it get too little? Not a tower with rounds in store: splitters pass that one by.
static func lacks(world: SimWorld, b: SimBuilding, item: int) -> bool:
	if b is SimTower:
		return b.rounds() * 2 <= SimTower.AMMO_MAX and b.arriving.per_minute(world.tick) < b.ammo_per_minute() * 0.95
	return b.stock(item) < b.get_recipe().inputs[item]
