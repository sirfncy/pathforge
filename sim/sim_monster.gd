class_name SimMonster
extends RefCounted
## Ett monster. Går rutmitt till rutmitt, rakt eller diagonalt.
## Allt är heltal (SimWorld.UNIT per ruta) så att simuleringen blir
## exakt likadan på alla maskiner.

const DIAGONAL_LEN := 1414  # UNIT · √2, avrundat

var id: int
var from_cell: Vector2i  ## rutan monstret går ifrån
var target: Vector2i     ## rutan monstret är på väg mot
var progress: int = 0    ## hur långt in på sträckan from_cell -> target, i enheter
var speed: int           ## enheter per tick
var wave: int = 0         ## vilken våg monstret kom i (bestämmer typ/utseende)
var hp: int
var max_hp: int
var pos: Vector2i        ## nuvarande position, i enheter
var prev_pos: Vector2i   ## position förra ticken, för mjuk visning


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


## Rutan monstret står i just nu.
func cell() -> Vector2i:
	return Vector2i(pos.x / SimWorld.UNIT, pos.y / SimWorld.UNIT)  # pos är aldrig negativ


## Rutor som inte får byggas på medan monstret går här.
## Vid diagonal räknas även de två hörnrutorna, annars skulle det skära ett hörn.
func blocked_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = [from_cell, target]
	if is_diagonal():
		out.append(Vector2i(target.x, from_cell.y))
		out.append(Vector2i(from_cell.x, target.y))
	return out
