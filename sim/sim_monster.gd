class_name SimMonster
extends RefCounted
## A monster. Walks cell center to cell center, straight or diagonally.
## Everything is integers (SimWorld.UNIT per cell) so the simulation is
## exactly the same on every machine.

const DIAGONAL_LEN := 1414  # UNIT · √2, rounded

var id: int
var from_cell: Vector2i  ## the cell the monster is leaving
var target: Vector2i     ## the cell the monster is heading to
var progress: int = 0    ## how far along the segment from_cell -> target, in units
var speed: int           ## units per tick
var wave: int = 0         ## which wave the monster came in (determines type/look)
var gate: int = 0         ## which of the world's gates it came out of
var healer := false       ## it heals those around it (see SimWaves.is_healer)
var young := false        ## it came out of one that split: smaller, and it does not split again
var mended: int = -1000   ## the tick at which a healer last healed it
var hp: int
var max_hp: int
var pos: Vector2i        ## current position, in units
var prev_pos: Vector2i   ## position last tick, for smooth rendering
var stun_ticks: int = 0  ## ticks left of a Stun Hammer's stun: it stands still
var slow_ticks: int = 0  ## ticks left of a Slow Tower's pulse ...
var slow_pct: int = 0    ## ... and how much slower it walks meanwhile
var soak_ticks: int = 0  ## ticks left in which it is drenched by a Tide Cannon ...
var soak_pct: int = 0    ## ... and how much more it is hurt meanwhile
var wash: int = 0        ## how far a Water Cannon's jet still carries it back, in units
var washed_at: int = 0   ## what it had left to walk when a jet last struck it (0 = none has)
var sent_back := false   ## it has been through the Portal: that works only once
var traits: Array = []   ## SimTraits.MONSTER keys, from its wave
var burn_ticks: int = 0  ## ticks left in which a burning hit stops its Regen
var revealed := false    ## Stealth: inside a Detect tower's range this tick
var boss := false        ## the boss of its wave (not the young it calls), with these tricks (SimTraits.TRICKS):
var roar_in: int = SimTraits.ROAR_EVERY  ## ticks before it roars
var broods: int = 0      ## how many times it has called its young
var wards: int = 0       ## how many shells it has had
var ward: int = 0        ## hits that the one it has now still takes, 0 = it has none ...
var ward_full: int = 0   ## ... and how many it took when it closed


## Can towers aim at it? A Stealth monster only inside a Detect tower's range.
func visible() -> bool:
	return revealed or not traits.has("stealth")


func _init(p_id: int, cell: Vector2i, p_speed: int, p_hp: int = 100) -> void:
	id = p_id
	hp = p_hp
	max_hp = p_hp
	from_cell = cell
	target = cell
	speed = p_speed
	pos = SimWorld.cell_center(cell)
	prev_pos = pos


func segment_length() -> int:
	var d := target - from_cell
	if d == Vector2i.ZERO:
		return 0
	return DIAGONAL_LEN if d.x != 0 and d.y != 0 else SimWorld.UNIT


func is_diagonal() -> bool:
	var d := target - from_cell
	return d.x != 0 and d.y != 0


func update_pos() -> void:
	var a := SimWorld.cell_center(from_cell)
	var len := segment_length()
	if len == 0:
		pos = a
		return
	var b := SimWorld.cell_center(target)
	pos = a + (b - a) * progress / len


## The cell the monster is in right now.
func cell() -> Vector2i:
	return Vector2i(pos.x / SimWorld.UNIT, pos.y / SimWorld.UNIT)  # pos is never negative


## Cells that may not be built on while the monster walks here.
## On a diagonal the two corner cells count too, otherwise it would cut a corner.
func blocked_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = [from_cell, target]
	if is_diagonal():
		out.append(Vector2i(target.x, from_cell.y))
		out.append(Vector2i(from_cell.x, target.y))
	return out
