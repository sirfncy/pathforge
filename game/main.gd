extends Node3D
## Äger simuleringen, stegar den i fast tick-rate och skickar spelarens
## handlingar in som kommandon. Visningen läser sedan tillståndet.

const MAX_TICKS_PER_FRAME := 5  # skydd mot "spiral of death" vid lagg

var world: SimWorld
var _accum := 0.0
var _rig: CameraRig
var _grid_view: GridView
var _monster_view: MonsterView
var _combat_view: CombatView
var _hud: Label
var _hover_cell: Variant = null
var _build_kind: int = SimGrid.Cell.TOWER


func _ready() -> void:
	world = SimWorld.new(40, 30)
	_setup_environment()

	_grid_view = GridView.new()
	add_child(_grid_view)
	_grid_view.setup(world)
	_grid_view.sync()

	_monster_view = MonsterView.new()
	add_child(_monster_view)
	_monster_view.setup(world)

	_combat_view = CombatView.new()
	add_child(_combat_view)
	_combat_view.setup(world)
	_grid_view.set_build_kind(_build_kind)

	var layer := CanvasLayer.new()
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 20)
	layer.add_child(_hud)
	add_child(layer)

	# Utvecklarhjälp: `godot --path . -- --demo-maze` bygger en testlabyrint.
	if "--demo-maze" in OS.get_cmdline_user_args():
		for x in [10, 20, 30]:
			var gap_top: bool = x == 20
			for y in range(2, 28):
				if (gap_top and y > 4) or (not gap_top and y < 25):
					world.queue_command({"type": "place_fence", "cell": Vector2i(x, y)})
		for c in [Vector2i(8, 18), Vector2i(8, 24), Vector2i(12, 26), Vector2i(19, 24),
				Vector2i(21, 27), Vector2i(29, 22), Vector2i(31, 26)]:
			world.queue_command({"type": "place_tower", "cell": c})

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
		_combat_view.play_events(world.events)
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	if ticks > 0:
		_grid_view.sync()
	var alpha := clampf(_accum / SimWorld.TICK_SECONDS, 0.0, 1.0)
	_monster_view.draw(alpha)
	_combat_view.draw(alpha)
	_hud.text = "Monster: %d/%d   Dödade: %d   Läckta: %d/%d   Väglängd: %.1f%s\nBygg: %s   (1 = torn, 2 = staket, högerklick = ta bort)" % [
		world.spawned, SimWorld.DEBUG_SPAWN_COUNT, world.killed, world.leaked, SimWorld.LEAK_LIMIT,
		world.flow.distance(world.spawn_cell) / 10.0, "   FÖRLUST" if world.game_over else "",
		"TORN" if _build_kind == SimGrid.Cell.TOWER else "STAKET"]

	var p = _rig.mouse_ground_point()
	_hover_cell = GridView.world_to_cell(p) if p != null else null
	_grid_view.set_hover(_hover_cell)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_build_kind = SimGrid.Cell.TOWER
		elif event.keycode == KEY_2:
			_build_kind = SimGrid.Cell.FENCE
		_grid_view.set_build_kind(_build_kind)
	if _hover_cell == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var kind := "place_tower" if _build_kind == SimGrid.Cell.TOWER else "place_fence"
			world.queue_command({"type": kind, "cell": _hover_cell})
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			world.queue_command({"type": "remove", "cell": _hover_cell})
