class_name CameraRig
extends Node3D
## Ortografisk kamera, 45° rotation och ~57° lutning.
## WASD/piltangenter panorerar, mushjulet zoomar.

const YAW_DEG := 45.0
const PITCH_DEG := 57.5
const PAN_SPEED := 1.2  # andel av zoom-storleken per sekund
const ZOOM_MIN := 8.0
const ZOOM_MAX := 60.0
const ZOOM_STEP := 1.12

var camera: Camera3D
var bounds_min := Vector2.ZERO
var bounds_max := Vector2(40, 30)


func _ready() -> void:
	rotation_degrees = Vector3(-PITCH_DEG, YAW_DEG, 0)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 26.0
	camera.near = 0.1
	camera.far = 90.0
	# Nära kameran ger skuggkartan högre upplösning (skuggavståndet räknas från kameran).
	camera.position = Vector3(0, 0, 40)
	add_child(camera)
	camera.make_current()


const EDGE := 6  ## pixlar från fönsterkanten där kameran börjar glida

var _drag_from: Variant = null  ## mittenknappens startpunkt på marken


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	# Musen mot fönsterkanten flyttar kameran, som i Warcraft 3.
	var vp := get_viewport()
	var mp := vp.get_mouse_position()
	var vs := vp.get_visible_rect().size
	if DisplayServer.window_is_focused() and Rect2(Vector2.ZERO, vs).has_point(mp):
		if mp.x < EDGE: dir.x -= 1
		if mp.x > vs.x - EDGE: dir.x += 1
		if mp.y < EDGE: dir.y -= 1
		if mp.y > vs.y - EDGE: dir.y += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if dir == Vector2.ZERO:
		return
	var right := global_basis.x
	right.y = 0
	right = right.normalized()
	var fwd := -global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var move := (right * dir.x - fwd * dir.y).normalized() * camera.size * PAN_SPEED * delta
	position += move
	position.x = clampf(position.x, bounds_min.x, bounds_max.x)
	position.z = clampf(position.z, bounds_min.y, bounds_max.y)


func _unhandled_input(event: InputEvent) -> void:
	# Mittenknappen drar kartan.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_drag_from = mouse_ground_point() if event.pressed else null
		return
	if event is InputEventMouseMotion and _drag_from != null:
		var now = mouse_ground_point()
		if now != null:
			var d: Vector3 = _drag_from - now
			position.x = clampf(position.x + d.x, bounds_min.x, bounds_max.x)
			position.z = clampf(position.z + d.z, bounds_min.y, bounds_max.y)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = clampf(camera.size / ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = clampf(camera.size * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMagnifyGesture:  # trackpad-nyp på Mac
		camera.size = clampf(camera.size / event.factor, ZOOM_MIN, ZOOM_MAX)


## Var på marken (y=0) muspekaren pekar, eller null.
func mouse_ground_point() -> Variant:
	var mp := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mp)
	var normal := camera.project_ray_normal(mp)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, normal)


## Kamerans synfält: var fönstrets fyra hörn träffar marken (x, z).
func ground_quad() -> PackedVector2Array:
	var out := PackedVector2Array()
	var vs := get_viewport().get_visible_rect().size
	for corner in [Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]:
		var o := camera.project_ray_origin(corner)
		var n := camera.project_ray_normal(corner)
		var hit = Plane(Vector3.UP, 0.0).intersects_ray(o, n)
		if hit == null:
			return PackedVector2Array()
		out.append(Vector2(hit.x, hit.z))
	return out
