class_name Minimap
extends Control
## Minikarta som i Warcraft 3: banan uppifrån med byggnader, monster och kamerans vy.
## Klick eller drag flyttar kameran dit.

signal jump(world_xz: Vector2)

const CELL := 5.0  ## pixlar per ruta

var _world: SimWorld
var _camera_quad: PackedVector2Array = PackedVector2Array()
var _dragging := false

const COLORS := {
	SimGrid.Cell.FENCE: Color(0.6, 0.38, 0.2),
	SimGrid.Cell.TOWER: Color(0.35, 0.55, 1.0),
	SimGrid.Cell.BELT: Color(0.3, 0.22, 0.15),
	SimGrid.Cell.MINER: Color(0.95, 0.75, 0.3),
	SimGrid.Cell.FACTORY: Color(0.9, 0.5, 0.3),
}


func setup(world: SimWorld) -> void:
	_world = world
	custom_minimum_size = Vector2(world.grid.width, world.grid.height) * CELL
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Minikarta – klicka för att flytta kameran"


## Kamerans synfält som fyra punkter på marken (i rutor).
func set_camera_quad(points: PackedVector2Array) -> void:
	_camera_quad = points


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var g := _world.grid
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.16, 0.1))
	var path := _world.flow.path_from(_world.spawn_cell)
	for c in path:
		draw_rect(Rect2(Vector2(c) * CELL, Vector2(CELL, CELL)), Color(0.36, 0.3, 0.23))
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var cell := g.get_cell(c)
			var col: Variant = COLORS.get(cell)
			if col == null:
				match g.get_resource(c):
					SimGrid.Ore.MINERAL: col = Color(0.4, 0.65, 0.8, 0.8)
					SimGrid.Ore.METAL: col = Color(0.75, 0.42, 0.22, 0.8)
			if col != null:
				draw_rect(Rect2(Vector2(c) * CELL, Vector2(CELL, CELL)), col)
	draw_circle((Vector2(_world.spawn_cell) + Vector2(0.5, 0.5)) * CELL, CELL * 0.9, Color(1, 0.3, 0.2))
	draw_circle((Vector2(_world.exit_cell) + Vector2(0.5, 0.5)) * CELL, CELL * 0.9, Color(0.3, 1, 0.45))
	for m in _world.monsters:
		draw_circle(Vector2(m.pos) / SimWorld.UNIT * CELL, 2.2, Color(1, 0.15, 0.1))
	if _camera_quad.size() == 4:
		var pts := PackedVector2Array()
		for p in _camera_quad:
			pts.append((p * CELL).clamp(Vector2.ZERO, size))
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 1, 1, 0.85), 1.5)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.GOLD, false, 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			jump.emit(event.position / CELL)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		jump.emit(event.position / CELL)
		accept_event()
