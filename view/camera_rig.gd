class_name CameraRig
extends Node3D
## Orthographic camera, 45° rotation and ~57° tilt.
## WASD/arrow keys pan, the mouse wheel zooms.

const YAW_DEG := 45.0
const PITCH_DEG := 57.5
const PAN_SPEED := 1.2  # fraction of the zoom size per second
const ZOOM_MIN := 8.0
const ZOOM_MAX := 60.0
const ZOOM_STEP := 1.12
const DISTANCE := 40.0
const TALLEST := 7.0  # the highest things on the map, seen from the camera

var camera: Camera3D
var bounds_min := Vector2.ZERO
var bounds_max := Vector2(40, 30)


func _ready() -> void:
	rotation_degrees = Vector3(-PITCH_DEG, YAW_DEG, 0)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 19.0
	camera.position = Vector3(0, 0, DISTANCE)
	add_child(camera)
	camera.make_current()
	fit_depth()


## Lets the camera see only the slice of depth where there is something. The sun's shadow map
## covers exactly what the camera can see, so a thin slice gives sharp shadows from one map.
func fit_depth() -> void:
	fit(camera)


## The same for any camera that looks the same way from as far.
static func fit(eye: Camera3D) -> void:
	var reach := eye.size * 0.5 / tan(deg_to_rad(PITCH_DEG))  # from the middle to the screen edge
	eye.near = maxf(DISTANCE - reach - TALLEST, 0.1)
	eye.far = DISTANCE + reach + 3.0


## Moves over to a place on the map, closer if it is far away, and stays there for good.
func glide_to(place: Vector3, zoom: float, seconds: float) -> void:
	set_process(false)
	set_process_unhandled_input(false)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "position", place, seconds)
	tw.tween_method(func(size: float) -> void:
		camera.size = size
		fit_depth(), camera.size, minf(camera.size, zoom), seconds)


var _on_its_way: Tween


## Moves over to a place on the map. The player's own hand on the camera ends it.
func visit(place: Vector3) -> void:
	_let_go()
	_on_its_way = create_tween()
	_on_its_way.tween_property(self, "position", place, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _let_go() -> void:
	if _on_its_way != null:
		_on_its_way.kill()


## The ground trembles, 0..1, most of all near a place on the map.
func tremble(strength: float, place: Vector3) -> void:
	strength *= 0.0035 * camera.size / (1.0 + position.distance_to(place) * 0.05)
	var t := Time.get_ticks_msec() * 0.001
	camera.h_offset = strength * (sin(t * 41.0) + 0.6 * sin(t * 67.0 + 1.0))
	camera.v_offset = strength * (sin(t * 47.0 + 2.0) + 0.6 * sin(t * 59.0))


const EDGE := 6  ## pixels from the window edge where the camera starts sliding
var still := false  ## it does not slide (while pictures are taken, the mouse lies in the corner)

var _drag_from: Variant = null  ## middle button's start point on the ground


func _process(delta: float) -> void:
	fit_depth()
	var dir := Vector2.ZERO
	# Moving the mouse to the window edge moves the camera, like in Warcraft 3.
	var vp := get_viewport()
	var mp := vp.get_mouse_position()
	var vs := vp.get_visible_rect().size
	if not still and DisplayServer.window_is_focused() and Rect2(Vector2.ZERO, vs).has_point(mp):
		if mp.x < EDGE: dir.x -= 1
		if mp.x > vs.x - EDGE: dir.x += 1
		if mp.y < EDGE: dir.y -= 1
		if mp.y > vs.y - EDGE: dir.y += 1
	var typing := get_viewport().gui_get_focus_owner() is LineEdit  # e.g. the chat box: keys are text
	if not typing:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if dir == Vector2.ZERO:
		return
	_let_go()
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
	# The middle button drags the map.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_drag_from = mouse_ground_point() if event.pressed else null
		_let_go()
		return
	if event is InputEventMouseMotion and _drag_from != null:
		var now = mouse_ground_point()
		if now != null:
			var d: Vector3 = _drag_from - now
			position.x = clampf(position.x + d.x, bounds_min.x, bounds_max.x)
			position.z = clampf(position.z + d.z, bounds_min.y, bounds_max.y)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var over := get_viewport().gui_get_hovered_control()
			if over != null and over.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				return  # scrolling a menu (e.g. the build menu): don't zoom the map
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = clampf(camera.size / ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = clampf(camera.size * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMagnifyGesture:  # trackpad pinch on Mac
		camera.size = clampf(camera.size / event.factor, ZOOM_MIN, ZOOM_MAX)


## Where on the ground (y=0) the mouse pointer points, or null.
func mouse_ground_point() -> Variant:
	var mp := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mp)
	var normal := camera.project_ray_normal(mp)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, normal)

