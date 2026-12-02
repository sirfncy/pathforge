class_name SimBuilding
extends RefCounted
## Base for buildings that take part in the production chain (belt, miner, factory, tower).
## Fences are just a grid cell and have no object.
##
## Items move between buildings via accept(): a building "offers" an item
## to the cell in front of it, and the receiver answers whether it takes it.

## ARROW is ammo for arrow towers, BOULDER for splash towers. (3 was metal, now removed.)
enum Item { NONE = 0, MINERAL = 1, ARROW = 2, BOULDER = 4, WOOD = 5, STONE = 6, FIRE_ARROW = 7, HEAVY_BOULDER = 8, AETHER = 10, AETHER_ARROW = 11, AETHER_BOULDER = 12, IRON = 13, IRON_BAR = 14, STEEL = 15, AETHER_BOLT = 16, AETHER_GLASS = 17, AETHER_ENERGY = 18 }

## How much work a watered building does this tick: 1, or 2 on every other tick (×1.5).
func work(world: SimWorld) -> int:
	return 2 if watered and world.tick % 2 == 0 else 1


## Directions in the same order as rotation index 0..3: east, south, west, north.
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var id: int
var cell: Vector2i
var dir: int = 0  ## 0..3, index into DIRS
var construction: int = 0        ## ticks of building work left; it does nothing until 0
var construction_total: int = 0  ## how long the work took in all (for the progress shown)
var watered := false  ## next to a pipe with water: works 50 % faster (set by SimWorld)


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	id = p_id
	cell = p_cell
	dir = posmod(p_dir, 4)


func front() -> Vector2i:
	return cell + DIRS[dir]


func back() -> Vector2i:
	return cell - DIRS[dir]


## Tiles the building covers (most cover one).
func footprint() -> Array[Vector2i]:
	return [cell]


## Does the building accept the item from cell from_cell? Returns true if it took it.
func accept(_item: int, _from_cell: Vector2i) -> bool:
	return false


func tick(_world: SimWorld) -> void:
	pass


## Hand an item to the building in front. Returns true if it succeeded.
func push_front(world: SimWorld, item: int) -> bool:
	var target: SimBuilding = world.building_at(front())
	return target != null and target.accept(item, cell)


## State for the checksum.
func state() -> Array:
	return [id, cell, dir]


## Whether something at this building's output is joined to it: any building, but a belt
## only when it leads straight away from the output – one merely running past the output
## gets nothing.
func leads_away(world: SimWorld, target: SimBuilding, src: Vector2i) -> bool:
	if target is SimBelt and not (target as SimBelt).elevated:
		return world.belt_starts_at(target, src)  # straight on, or a belt turning away at once
	return true
