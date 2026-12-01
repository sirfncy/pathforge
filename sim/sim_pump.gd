class_name SimPump
extends SimBuilding
## Water pump (Town Hall tier 4): built on the shore, next to water. It fills the pipes
## connected to it; every building next to a filled pipe (or the pump) works 50 % faster.
## See SimWorld._recompute_water.


## Two tiles: its cell (the pump house, on land) and the tile to its right (seen along dir),
## where the water wheel stands in the water.
static func footprint_at(c: Vector2i, d: int) -> Array[Vector2i]:
	return [c, c + DIRS[(d + 1) % 4]]


func footprint() -> Array[Vector2i]:
	return footprint_at(cell, dir)


## The one pipe outlet: the land side of the pump house, away from the wheel.
func outlet() -> Vector2i:
	return cell - DIRS[(dir + 1) % 4]
