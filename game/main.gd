extends Node3D
## Äger simuleringen, stegar den i fast tick-rate och skickar spelarens
## handlingar in som kommandon. Visningen läser sedan tillståndet.

const MAX_TICKS_PER_FRAME := 5  # skydd mot "spiral of death" vid lagg

var world: SimWorld
var _accum := 0.0
var _rig: CameraRig
var _grid_view: GridView
var _hover_cell: Variant = null


func _ready() -> void:
	world = SimWorld.new(40, 30)
	_setup_environment()

	_grid_view = GridView.new()
	add_child(_grid_view)
	_grid_view.setup(world)

	_rig = CameraRig.new()
	_rig.position = Vector3(world.grid.width / 2.0, 0, world.grid.height / 2.0)
	_rig.bounds_max = Vector2(world.grid.width, world.grid.height)
	add_child(_rig)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.6)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)


func _process(delta: float) -> void:
	_accum += delta
	var ticks := 0
	while _accum >= SimWorld.TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		world.step()
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	if ticks > 0:
		_grid_view.sync()

	var p = _rig.mouse_ground_point()
	_hover_cell = GridView.world_to_cell(p) if p != null else null
	_grid_view.set_hover(_hover_cell)


func _unhandled_input(event: InputEvent) -> void:
	if _hover_cell == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			world.queue_command({"type": "place_fence", "cell": _hover_cell})
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			world.queue_command({"type": "remove", "cell": _hover_cell})
