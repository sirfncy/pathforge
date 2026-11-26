extends Node3D
## Äger simuleringen, stegar den i fast tick-rate och skickar spelarens
## handlingar in som kommandon. Visningen och gränssnittet läser sedan tillståndet.

const MAX_TICKS_PER_FRAME := 15  # skydd mot "spiral of death" vid lagg (räcker till 3× fart)
const SPEEDS := [1, 2, 3]
const DIR_NAMES := ["öst", "syd", "väst", "norr"]

var world: SimWorld
var _accum := 0.0
var _rig: CameraRig
var _grid_view: GridView
var _monster_view: MonsterView
var _combat_view: CombatView
var _item_view: ItemView
var _thumbs: Thumbnails
var _hud: GameHud
var _audio: GameAudio
var _hover_cell: Variant = null
var _overview := false

# Spelarens läge: "none", "build" eller "demolish".
var _mode := "none"
var _build_id := ""
var _build_dir: int = 0
var _selected: Variant = null
var _paused := false
var _speed_index := 0
var _dragging := false
var _drag_last: Variant = null   ## senaste ruta i ett drag
var _drag_start: Variant = null  ## rutan där draget började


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

	_item_view = ItemView.new()
	add_child(_item_view)
	_item_view.setup(world)
	_grid_view.set_build_kind(SimGrid.Cell.EMPTY)

	_audio = GameAudio.new()
	add_child(_audio)

	_thumbs = Thumbnails.new()
	add_child(_thumbs)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = GameHud.new()
	layer.add_child(_hud)
	_hud.setup(world, _thumbs)
	_connect_hud()
	_thumbs.generate(_grid_view)

	# Utvecklarhjälp: `godot --path . -- --demo-maze [--fast-waves] [--overview] [--monster-gallery]`
	var args := OS.get_cmdline_user_args()
	if "--demo-maze" in args:
		_build_demo()
	if "--overview" in args:
		_overview = true
	if "--fast-waves" in args:
		world.wave_gap_ticks = 150  # en ny våg var 5:e sekund
	if "--monster-gallery" in args:
		_build_gallery()
	if "--open-build" in args:
		_hud.open_build_menu(true)
	for arg in args:
		if arg.begins_with("--select="):  # t.ex. --select=13,23 visar byggnaden på den rutan
			var xy := arg.trim_prefix("--select=").split(",")
			_select(Vector2i(int(xy[0]), int(xy[1])))

	_rig = CameraRig.new()
	_rig.position = Vector3(world.grid.width / 2.0, 0, world.grid.height / 2.0)
	_rig.bounds_max = Vector2(world.grid.width, world.grid.height)
	add_child(_rig)
	if _overview:
		_rig.camera.size = 36.0
	_audio.play_music("build")


func _connect_hud() -> void:
	_hud.build_chosen.connect(_choose_build)
	_hud.demolish_toggled.connect(func(): _set_mode("none" if _mode == "demolish" else "demolish"))
	_hud.rotate_pressed.connect(func(): _rotate(1))
	_hud.cancel_pressed.connect(_cancel)
	_hud.pause_toggled.connect(_toggle_pause)
	_hud.speed_cycled.connect(func(): _cycle_speed(1))
	_hud.mute_toggled.connect(func(): _audio.toggle_mute())
	_hud.recipe_chosen.connect(func(cell: Vector2i, recipe: String):
		world.queue_command({"type": "set_recipe", "cell": cell, "recipe": recipe})
		_audio.play("click"))
	_hud.demolish_selected.connect(func():
		if _selected != null:
			_demolish(_selected)
			_select(null))
	_hud.restart_pressed.connect(func(): get_tree().reload_current_scene())
	_hud.quit_pressed.connect(func(): get_tree().quit())
	_hud.next_wave_pressed.connect(_call_next_wave)
	_hud.minimap_jump.connect(func(p: Vector2):
		_rig.position.x = clampf(p.x, _rig.bounds_min.x, _rig.bounds_max.x)
		_rig.position.z = clampf(p.y, _rig.bounds_min.y, _rig.bounds_max.y))


## Testlabyrint med två färdiga produktionskedjor (nod -> gruva -> band -> fabrik -> band -> torn).
func _build_demo() -> void:
	world.prep_ticks = 60  # kort byggtid
	world.free_towers = true  # demons torn byggs direkt, innan det finns mineraler
	for x in [11, 21, 33]:
		var gap_top: bool = x == 21
		for y in range(2, 28):
			if (gap_top and y > 4) or (not gap_top and y < 25):
				world.queue_command({"type": "place_fence", "cell": Vector2i(x, y)})
	var C := SimGrid.Cell
	for b in [
		[C.MINER, Vector2i(7, 22), 0], [C.BELT, Vector2i(8, 22), 0], [C.FACTORY, Vector2i(9, 22), 3],
		[C.BELT, Vector2i(9, 21), 3], [C.TOWER, Vector2i(9, 20), 0],
		[C.MINER, Vector2i(7, 6), 0], [C.BELT, Vector2i(8, 6), 1], [C.BELT, Vector2i(8, 7), 1],
		[C.FACTORY, Vector2i(8, 8), 1], [C.BELT, Vector2i(8, 9), 1], [C.TOWER, Vector2i(8, 10), 0],
		# Kanonkedja: metall + mineraler -> granatfabrik -> kanontorn.
		[C.MINER, Vector2i(13, 19), 1], [C.BELT, Vector2i(13, 20), 1], [C.BELT, Vector2i(13, 21), 1],
		[C.BELT, Vector2i(13, 22), 1], [C.FACTORY, Vector2i(13, 23), 2],
		[C.MINER, Vector2i(17, 25), 2], [C.BELT, Vector2i(16, 25), 2],
		[C.BELT, Vector2i(15, 25), 2], [C.BELT, Vector2i(14, 25), 3], [C.BELT, Vector2i(14, 24), 3],
		[C.BELT, Vector2i(14, 23), 2], [C.BELT, Vector2i(12, 23), 1],
	]:
		world.queue_command({"type": "build", "kind": b[0], "cell": b[1], "dir": b[2]})
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(12, 24), "tower": "cannon"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(13, 23), "recipe": "shell"})


## Utvecklarhjälp: alla tio monstertyper stillastående på rad, för att granska utseendet.
func _build_gallery() -> void:
	world.prep_ticks = 1 << 30  # inga vågor
	for i in world.waves.size():
		var m := SimMonster.new(100000 + i, Vector2i(14 + i * 2 - (i / 5) * 10, 13 + (i / 5) * 4), 0, 100)
		m.wave = i
		m.hp = 60  # syns HP-mätare
		world.monsters.append(m)


func _exit_tree() -> void:
	Models.clear_cache()


func _setup_environment() -> void:
	# Dystopiskt: mulet, kallt ljus, låg mättnad och ett tunt grått dis över banan.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.54, 0.6)
	env.ambient_light_energy = 0.22  # svagt fyllnadsljus så att skuggorna syns
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.8
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.43, 0.42)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.62
	env.adjustment_contrast = 1.12
	env.adjustment_brightness = 0.96
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Låg, kall sol ger långa, tydliga skuggor. Skuggkartan täcker bara det kameran ser.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.light_color = Color(0.85, 0.86, 0.9)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.92
	sun.shadow_blur = 0.6
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 75.0
	sun.directional_shadow_split_1 = 0.45
	sun.directional_shadow_split_2 = 0.6
	sun.directional_shadow_split_3 = 0.8
	sun.light_angular_distance = 0.5
	add_child(sun)


func _process(delta: float) -> void:
	var speed: int = SPEEDS[_speed_index]
	if not _paused and not _hud.is_menu_open():
		_accum += delta * speed
	var ticks := 0
	while _accum >= SimWorld.TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		world.step()
		_combat_view.play_events(world.events)
		_monster_view.note_events(world.events)
		_audio.play_events(world.events)
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	if ticks > 0:
		_grid_view.sync()
	var alpha := clampf(_accum / SimWorld.TICK_SECONDS, 0.0, 1.0)
	_monster_view.draw(alpha)
	_combat_view.draw(alpha)
	_item_view.draw(alpha)
	_grid_view.draw()
	_audio.set_music_state("wave" if world.waves_started() > 0 and not world.monsters.is_empty() else "build")

	var p = _rig.mouse_ground_point()
	_hover_cell = GridView.world_to_cell(p) if p != null and not _hud.is_mouse_over_ui() else null
	_grid_view.set_hover(_hover_cell)
	_grid_view.set_selected(_selected)
	_hud.minimap.set_camera_quad(_rig.ground_quad())
	_hud.refresh({
		"paused": _paused, "speed": speed, "muted": _audio.muted, "mode": _mode,
		"build_id": _build_id, "dir": _build_dir, "selected": _selected,
		"hover_text": _hover_info(),
	}, delta)


## Kort text om rutan under musen, när inget är valt.
func _hover_info() -> String:
	if _hover_cell == null or not world.grid.in_bounds(_hover_cell):
		return ""
	var c: Vector2i = _hover_cell
	var id := BuildCatalog.id_for(world, c)
	if id != "":
		return "%s – klicka för att se mer." % BuildCatalog.by_id(id).name
	match world.grid.get_resource(c):
		SimGrid.Ore.MINERAL: return "Mineralnod – bygg en gruva här."
		SimGrid.Ore.METAL: return "Metallnod – bygg en gruva här."
	return ""


# ------------------------------------------------------------------ lägen

func _set_mode(mode: String) -> void:
	_mode = mode
	if mode != "build":
		_build_id = ""
		_grid_view.set_build_kind(SimGrid.Cell.EMPTY)
	if mode == "demolish":
		_select(null)


func _choose_build(id: String) -> void:
	var e := BuildCatalog.by_id(id)
	if e.is_empty():
		return
	_mode = "build"
	_build_id = id
	_select(null)
	_grid_view.set_build_kind(e.kind, e.tower if e.tower != "" else "gun")
	_grid_view.set_build_dir(_build_dir)
	_hud.open_build_menu(true)
	_audio.play("click")


func _cancel() -> void:
	if _mode != "none":
		_set_mode("none")
	elif _selected != null:
		_select(null)
	else:
		_hud.open_build_menu(false)


func _select(c: Variant) -> void:
	_selected = c


func _rotate(step: int) -> void:
	_build_dir = posmod(_build_dir + step, 4)
	_grid_view.set_build_dir(_build_dir)


func _call_next_wave() -> void:
	if world.ticks_to_next_wave() >= 0:
		world.queue_command({"type": "next_wave_now"})


func _toggle_pause() -> void:
	_paused = not _paused
	_hud.show_toast("Pausat" if _paused else "Fortsätter", false)


func _cycle_speed(step: int) -> void:
	_speed_index = posmod(_speed_index + step, SPEEDS.size())
	_hud.show_toast("Hastighet %d×" % SPEEDS[_speed_index], false)


# ------------------------------------------------------------------ bygga

## Försök bygga på rutan. Förklarar varför det inte går, så att spelaren inte blir förvirrad.
func _try_build(c: Vector2i, dir: int, quiet := false) -> bool:
	var e := BuildCatalog.by_id(_build_id)
	if e.is_empty() or not world.grid.in_bounds(c):
		return false
	if world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	var reason := ""
	var on_node := world.grid.get_resource(c) != SimGrid.Ore.NONE
	if e.kind == SimGrid.Cell.MINER and not on_node:
		reason = "Gruvor måste stå på en nod."
	elif e.kind != SimGrid.Cell.MINER and on_node:
		reason = "Noder är bara till för gruvor."
	elif not world.can_afford(e.kind, e.tower):
		reason = "Inte tillräckligt med råvaror i fabrikerna."
	elif not world.can_build(c, e.kind):
		reason = "Det skulle stänga vägen för monstren."
	if reason != "":
		if not quiet:
			_hud.show_toast(reason)
			_audio.play("error")
		return false
	world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir, "tower": e.tower})
	_audio.play("build")
	return true


func _demolish(c: Vector2i) -> void:
	if world.grid.in_bounds(c) and world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
		world.queue_command({"type": "remove", "cell": c})
		_audio.play("demolish")


## Drag med musen: band och staket byggs längs vägen, band vänds efter dragriktningen.
func _drag_to(c: Vector2i) -> void:
	if _drag_last == null or c == _drag_last:
		return
	var from: Vector2i = _drag_last
	# Gå ruta för ruta (raka steg) så att inget hoppas över när musen rör sig snabbt.
	while from != c:
		var step := Vector2i(signi(c.x - from.x), 0) if c.x != from.x else Vector2i(0, signi(c.y - from.y))
		var nxt := from + step
		if _mode == "demolish":
			_demolish(nxt)
		else:
			var dir := SimBuilding.DIRS.find(step)
			if _build_id == "belt":
				# Vrid föregående band så att det pekar in i det nya.
				# Kommandot ignoreras om det inte står ett band där (t.ex. om bygget nekades).
				if world.grid.get_cell(from) == SimGrid.Cell.BELT or from == _drag_start:
					world.queue_command({"type": "rotate", "cell": from, "dir": dir})
				_build_dir = dir
				_grid_view.set_build_dir(dir)
			_try_build(nxt, dir, true)
		from = nxt
	_drag_last = c


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_left_click()
			else:
				_dragging = false
				_drag_last = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_cancel()
	elif event is InputEventMouseMotion and _dragging and _hover_cell != null:
		if _mode == "demolish" or _build_id in ["belt", "fence"]:
			_drag_to(_hover_cell)


func _on_left_click() -> void:
	if _hover_cell == null:
		return
	var c: Vector2i = _hover_cell
	match _mode:
		"build":
			if world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
				_select(c)  # klick på befintlig byggnad visar den
				_set_mode("none")
				return
			_try_build(c, _build_dir)
			_dragging = true
			_drag_last = c
			_drag_start = c
		"demolish":
			_demolish(c)
			_dragging = true
			_drag_last = c
		_:
			if world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
				_select(c)
				_audio.play("click")
			else:
				_select(null)


func _handle_key(event: InputEventKey) -> void:
	if world.result != SimWorld.Result.PLAYING and event.keycode == KEY_R:
		get_tree().reload_current_scene()
		return
	match event.keycode:
		KEY_ESCAPE:
			_cancel()
		KEY_B:
			_hud.open_build_menu(true)
		KEY_X:
			_set_mode("none" if _mode == "demolish" else "demolish")
		KEY_R:
			_rotate(-1 if event.shift_pressed else 1)
		KEY_DELETE, KEY_BACKSPACE:
			if _selected != null:
				_demolish(_selected)
				_select(null)
		KEY_SPACE, KEY_P:
			_toggle_pause()
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
			_cycle_speed(1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_cycle_speed(-1)
		KEY_M:
			_audio.toggle_mute()
		KEY_N:
			_call_next_wave()
		KEY_H, KEY_F1:
			_hud.toggle_help()
		KEY_F10:
			_hud.toggle_menu()
		_:
			var e := BuildCatalog.by_key(event.keycode)
			if not e.is_empty():
				_choose_build(e.id)
