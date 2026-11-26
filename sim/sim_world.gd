class_name SimWorld
extends RefCounted
## Hela spelsimuleringen. Stegas fram en tick i taget med step().
## Spelarens handlingar kommer in som kommandon (Dictionary) via queue_command()
## och verkställs i början av nästa tick. Det gör simuleringen deterministisk
## och förberedd för lockstep-multiplayer senare.

const TICK_RATE := 30  # ticks per sekund
const TICK_SECONDS := 1.0 / TICK_RATE

var tick: int = 0
var grid: SimGrid

var _pending: Array[Dictionary] = []


func _init(grid_width: int = 40, grid_height: int = 30) -> void:
	grid = SimGrid.new(grid_width, grid_height)


func queue_command(cmd: Dictionary) -> void:
	_pending.append(cmd)


func step() -> void:
	var cmds := _pending
	_pending = []
	for cmd in cmds:
		_apply(cmd)
	# Här kommer senare: vågor, pathing, band, recept, torn, skada.
	tick += 1


func _apply(cmd: Dictionary) -> void:
	match cmd.get("type", ""):
		"place_fence":
			var c: Vector2i = cmd.cell
			if grid.in_bounds(c) and grid.get_cell(c) == SimGrid.Cell.EMPTY:
				grid.set_cell(c, SimGrid.Cell.FENCE)
		"remove":
			var c: Vector2i = cmd.cell
			if grid.in_bounds(c):
				grid.set_cell(c, SimGrid.Cell.EMPTY)
		_:
			push_warning("Okänt kommando: %s" % cmd)


func checksum() -> int:
	return hash([tick, grid.checksum()])
