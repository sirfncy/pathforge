class_name SimBuilding
extends RefCounted
## Bas för byggnader som deltar i produktionskedjan (band, gruva, fabrik, torn).
## Staket är bara en ruta i rutnätet och har inget objekt.
##
## Föremål flyttas mellan byggnader med accept(): en byggnad "erbjuder" ett föremål
## till rutan framför sig, och mottagaren svarar om den tar emot det.

enum Item { NONE = 0, MINERAL = 1, AMMO = 2, METAL = 3, SHELL = 4 }

## Riktningar i samma ordning som rotationsindex 0..3: öst, syd, väst, norr.
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var id: int
var cell: Vector2i
var dir: int = 0  ## 0..3, index i DIRS


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0) -> void:
	id = p_id
	cell = p_cell
	dir = posmod(p_dir, 4)


func front() -> Vector2i:
	return cell + DIRS[dir]


## Tar byggnaden emot föremålet från rutan from_cell? Returnerar true om den tog det.
func accept(_item: int, _from_cell: Vector2i) -> bool:
	return false


func tick(_world: SimWorld) -> void:
	pass


## Lämna ett föremål till byggnaden framför. Returnerar true om det gick.
func push_front(world: SimWorld, item: int) -> bool:
	var target: SimBuilding = world.buildings.get(front())
	return target != null and target.accept(item, cell)


## Tillstånd för checksumman.
func state() -> Array:
	return [id, cell, dir]
