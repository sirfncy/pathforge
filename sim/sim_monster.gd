class_name SimMonster
extends RefCounted
## Ett monster. Position i fasta heltalsenheter (SimWorld.UNIT per ruta)
## så att simuleringen blir exakt likadan på alla maskiner.

var id: int
var pos: Vector2i       ## nuvarande position, i enheter
var prev_pos: Vector2i  ## position förra ticken, för mjuk visning
var target: Vector2i    ## rutan monstret är på väg mot
var speed: int          ## enheter per tick


func _init(p_id: int, cell: Vector2i, p_speed: int) -> void:
	id = p_id
	pos = SimWorld.cell_center(cell)
	prev_pos = pos
	target = cell
	speed = p_speed


## Rutan monstret står i just nu.
func cell() -> Vector2i:
	return Vector2i(pos.x / SimWorld.UNIT, pos.y / SimWorld.UNIT)  # pos är aldrig negativ
